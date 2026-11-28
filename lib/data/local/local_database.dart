import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'daos.dart';

class LocalDatabase {
  LocalDatabase._(this.db)
      : settings = SettingsDao(db),
        destinations = DestinationDao(db),
        saved = SavedDao(db),
        trips = TripDao(db),
        itineraries = ItineraryDao(db),
        activities = ActivityDao(db),
        expenses = ExpenseDao(db),
        queue = SyncQueueDao(db),
        conflicts = ConflictDao(db),
        images = ImageCacheDao(db);

  static const int schemaVersion = 1;
  static const String fileName = 'sl_travel_planner.db';

  final Database db;
  final SettingsDao settings;
  final DestinationDao destinations;
  final SavedDao saved;
  final TripDao trips;
  final ItineraryDao itineraries;
  final ActivityDao activities;
  final ExpenseDao expenses;
  final SyncQueueDao queue;
  final ConflictDao conflicts;
  final ImageCacheDao images;

  static Future<LocalDatabase> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), fileName);
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onCreate: (db, version) => _createSchema(db),
        onUpgrade: (db, oldVersion, newVersion) async {
          // Future migrations
        },
      ),
    );
    final local = LocalDatabase._(db);
    await local.queue.resetInFlight();
    return local;
  }

  static Future<void> _createSchema(Database db) async {
    final batch = db.batch();
    batch.execute('CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT)');
    batch.execute('CREATE TABLE categories (id INTEGER PRIMARY KEY, sort INTEGER NOT NULL DEFAULT 0, json TEXT NOT NULL)');
    batch.execute('''
      CREATE TABLE destinations (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        category_slug TEXT NOT NULL,
        is_featured INTEGER NOT NULL DEFAULT 0,
        popularity INTEGER NOT NULL DEFAULT 0,
        rating REAL NOT NULL DEFAULT 0,
        json TEXT NOT NULL,
        cached_at TEXT NOT NULL
      )''');
    batch.execute('CREATE INDEX idx_destinations_category ON destinations (category_slug)');
    batch.execute('CREATE TABLE saved_destinations (destination_id INTEGER PRIMARY KEY, saved_at TEXT NOT NULL)');
    batch.execute('''
      CREATE TABLE trips (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT,
        start_location TEXT,
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL,
        travellers INTEGER NOT NULL DEFAULT 1,
        budget REAL NOT NULL DEFAULT 0,
        currency TEXT NOT NULL DEFAULT 'LKR',
        destination_ids TEXT NOT NULL DEFAULT '[]',
        version INTEGER NOT NULL DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )''');
    batch.execute('''
      CREATE TABLE itineraries (
        id TEXT PRIMARY KEY,
        trip_id TEXT NOT NULL,
        title TEXT NOT NULL,
        summary TEXT,
        source TEXT NOT NULL DEFAULT 'manual',
        ai_model TEXT,
        disclaimer TEXT,
        version INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT
      )''');
    batch.execute('CREATE INDEX idx_itineraries_trip ON itineraries (trip_id)');
    batch.execute('''
      CREATE TABLE activities (
        id TEXT PRIMARY KEY,
        itinerary_id TEXT NOT NULL,
        day_number INTEGER NOT NULL,
        position INTEGER NOT NULL DEFAULT 0,
        title TEXT NOT NULL,
        description TEXT,
        start_time TEXT,
        end_time TEXT,
        location_name TEXT,
        destination_id INTEGER,
        estimated_cost REAL NOT NULL DEFAULT 0,
        activity_type TEXT NOT NULL DEFAULT 'activity',
        is_completed INTEGER NOT NULL DEFAULT 0,
        version INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('CREATE INDEX idx_activities_order ON activities (itinerary_id, day_number, position)');
    batch.execute('''
      CREATE TABLE expenses (
        id TEXT PRIMARY KEY,
        trip_id TEXT NOT NULL,
        category TEXT NOT NULL,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        expense_date TEXT NOT NULL,
        notes TEXT,
        version INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('CREATE INDEX idx_expenses_trip ON expenses (trip_id, expense_date)');
    batch.execute('''
      CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        op_id TEXT NOT NULL UNIQUE,
        entity TEXT NOT NULL,
        action TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        parent_id TEXT,
        base_version INTEGER,
        payload TEXT,
        created_at TEXT NOT NULL,
        attempts INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        next_attempt_at TEXT,
        status TEXT NOT NULL DEFAULT 'pending'
      )''');
    batch.execute('CREATE INDEX idx_sync_queue_entity ON sync_queue (entity, entity_id)');
    batch.execute('''
      CREATE TABLE sync_conflicts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        parent_id TEXT,
        reason TEXT NOT NULL,
        title TEXT,
        local_data TEXT,
        server_data TEXT,
        created_at TEXT NOT NULL
      )''');
    batch.execute('CREATE TABLE image_cache (url TEXT PRIMARY KEY, bytes BLOB NOT NULL, fetched_at TEXT NOT NULL)');
    await batch.commit(noResult: true);
  }

  Future<void> clearUserData() async {
    await db.transaction((txn) async {
      for (final table in ['trips', 'itineraries', 'activities', 'expenses', 'saved_destinations', 'sync_queue', 'sync_conflicts']) {
        await txn.delete(table);
      }
    });
  }

  Future<void> close() => db.close();
}
