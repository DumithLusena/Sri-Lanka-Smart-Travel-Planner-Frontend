import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/network/connectivity_service.dart';
import 'core/storage/image_cache_service.dart';
import 'core/theme/app_theme.dart';
import 'data/local/local_database.dart';
import 'data/models/destination.dart';
import 'data/models/expense.dart';
import 'data/models/itinerary.dart';
import 'data/models/trip.dart';
import 'data/remote/remote_apis.dart';
import 'data/sync/sync_service.dart';
import 'widgets/budget_summary_card.dart';
import 'widgets/category_selector.dart';
import 'widgets/custom_bottom_navigation.dart';
import 'widgets/destination_card.dart';
import 'widgets/destination_image.dart';
import 'widgets/empty_state.dart';
import 'widgets/error_state.dart';
import 'widgets/featured_destination_card.dart';
import 'widgets/itinerary_timeline.dart';
import 'widgets/loading_state.dart';
import 'widgets/offline_indicator.dart';
import 'widgets/search_bar.dart';
import 'widgets/section_header.dart';
import 'widgets/spending_chart.dart';
import 'widgets/trip_card.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const WidgetPreviewApp());
}

class WidgetPreviewApp extends StatelessWidget {
  const WidgetPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Widget Gallery',
      theme: AppTheme.light(),
      home: const _PreviewSetup(),
    );
  }
}

class _PreviewSetup extends StatefulWidget {
  const _PreviewSetup();

  @override
  State<_PreviewSetup> createState() => _PreviewSetupState();
}

class _PreviewSetupState extends State<_PreviewSetup> {
  late final Future<void> _ready = _initialize();

  LocalDatabase? _local;
  ConnectivityService? _connectivity;
  SyncService? _sync;
  ImageCacheService? _images;

  Future<void> _initialize() async {
    final local = await LocalDatabase.open();
    final api = ApiClient(
      baseUrl: AppConfig.defaultApiBaseUrl,
      tokenProvider: () async => null,
    );
    final connectivity = ConnectivityService(baseUrl: () => api.baseUrl);
    api.onReachability = connectivity.report;
    final sync = SyncService(
      local: local,
      api: SyncApi(api),
      connectivity: connectivity,
    );

    _local = local;
    _connectivity = connectivity;
    _sync = sync;
    _images = ImageCacheService(dao: local.images);
  }

  @override
  void dispose() {
    _sync?.dispose();
    _connectivity?.dispose();
    _local?.db.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _ready,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Preview setup failed:\n${snapshot.error}'),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return MultiProvider(
          providers: [
            Provider<ImageCacheService>.value(value: _images!),
            ChangeNotifierProvider<ConnectivityService>.value(
                value: _connectivity!),
            ChangeNotifierProvider<SyncService>.value(value: _sync!),
          ],
          child: const WidgetGalleryScreen(),
        );
      },
    );
  }
}

class WidgetGalleryScreen extends StatefulWidget {
  const WidgetGalleryScreen({super.key});

  @override
  State<WidgetGalleryScreen> createState() => _WidgetGalleryScreenState();
}

class _WidgetGalleryScreenState extends State<WidgetGalleryScreen> {
  int _selectedNav = 0;
  String? _selectedCategory;
  bool _saved = false;

  static final DateTime _today = DateTime.now();

  late final DestinationCategory _category = const DestinationCategory(
    id: 1,
    name: 'Nature',
    slug: 'nature',
    icon: 'nature',
    destinationCount: 12,
  );

  late final Destination _destination = Destination(
    id: 1,
    name: 'Ella',
    slug: 'ella',
    province: 'Uva',
    district: 'Badulla',
    shortDescription: 'Scenic hills, tea estates and beautiful views.',
    description: 'A sample destination used for the widget preview.',
    highlights: const [
      'Nine Arches Bridge',
      'Little Adam’s Peak',
      'Tea estates'
    ],
    bestTimeToVisit: 'January to April',
    recommendedDurationDays: 2,
    avgDailyCostLkr: 8500,
    latitude: 6.8667,
    longitude: 81.0466,
    rating: 4.8,
    isFeatured: true,
    popularityScore: 95,
    category: _category,
  );

  late final Trip _trip = Trip(
    id: 'preview-trip',
    title: 'Ella Weekend Escape',
    description: 'A sample trip for previewing the trip card.',
    startLocation: 'Colombo',
    startDate: _today.add(const Duration(days: 10)),
    endDate: _today.add(const Duration(days: 12)),
    travellers: 2,
    budget: 50000,
    currency: 'LKR',
    destinationIds: const [1],
  );

  late final BudgetSummary _summary = BudgetSummary(
    budget: 50000,
    currency: 'LKR',
    totalSpent: 32500,
    byCategory: const {
      ExpenseCategory.accommodation: 12000,
      ExpenseCategory.food: 8500,
      ExpenseCategory.transport: 7000,
      ExpenseCategory.activities: 4000,
      ExpenseCategory.other: 1000,
    },
    byDate: {
      _today.subtract(const Duration(days: 2)): 8500,
      _today.subtract(const Duration(days: 1)): 12000,
      _today: 12000,
    },
    tripDays: 3,
    elapsedDays: 2,
  );

  late final List<ItineraryActivity> _activities = [
    ItineraryActivity(
      id: 'activity-1',
      itineraryId: 'preview-itinerary',
      dayNumber: 1,
      position: 0,
      title: 'Visit Nine Arches Bridge',
      description: 'Enjoy the iconic railway bridge and surrounding scenery.',
      startTime: '08:00',
      endTime: '10:00',
      locationName: 'Demodara, Ella',
      estimatedCost: 1500,
      activityType: ActivityType.sightseeing,
    ),
    ItineraryActivity(
      id: 'activity-2',
      itineraryId: 'preview-itinerary',
      dayNumber: 1,
      position: 1,
      title: 'Lunch at a local cafe',
      description: 'Try some local Sri Lankan food.',
      startTime: '12:00',
      endTime: '13:00',
      locationName: 'Ella town',
      estimatedCost: 2500,
      activityType: ActivityType.food,
      isCompleted: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final categories = [
      _category,
      const DestinationCategory(
        id: 2,
        name: 'Culture',
        slug: 'culture',
        icon: 'temple',
        destinationCount: 8,
      ),
      const DestinationCategory(
        id: 3,
        name: 'Adventure',
        slug: 'adventure',
        icon: 'hiking',
        destinationCount: 6,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Widget Gallery (Preview)'),
        actions: [
          IconButton(
            tooltip: 'Refresh preview',
            onPressed: () => setState(() {}),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _heading(
              '01 · BudgetSummaryCard', 'widgets/budget_summary_card.dart'),
          BudgetSummaryCard(
            summary: _summary,
            onEditBudget: () => _snack('Edit budget tapped'),
          ),
          const SizedBox(height: 28),
          _heading('02 · CategorySelector', 'widgets/category_selector.dart'),
          CategorySelector(
            categories: categories,
            selectedSlug: _selectedCategory,
            onSelected: (value) => setState(() => _selectedCategory = value),
          ),
          const SizedBox(height: 28),
          _heading('03 · CustomBottomNavigation',
              'widgets/custom_bottom_navigation.dart'),
          CustomBottomNavigation(
            currentIndex: _selectedNav,
            onTap: (index) => setState(() => _selectedNav = index),
          ),
          const SizedBox(height: 28),
          _heading('04 · DestinationCard', 'widgets/destination_card.dart'),
          SizedBox(
            height: 300,
            child: DestinationCard(
              destination: _destination,
              isSaved: _saved,
              onTap: () => _snack('Destination card tapped'),
              onToggleSaved: () => setState(() => _saved = !_saved),
            ),
          ),
          const SizedBox(height: 28),
          _heading('05 · DestinationImage', 'widgets/destination_image.dart'),
          SizedBox(
            height: 170,
            width: double.infinity,
            child: DestinationImage(
              destination: _destination,
              showFallbackLabel: true,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          const SizedBox(height: 28),
          _heading('06 · EmptyState', 'widgets/empty_state.dart'),
          EmptyState(
            icon: Icons.luggage_outlined,
            title: 'No trips yet',
            message: 'Your next adventure will appear here.',
            actionLabel: 'Create trip',
            onAction: () => _snack('Create trip tapped'),
          ),
          const SizedBox(height: 28),
          _heading('07 · ErrorState', 'widgets/error_state.dart'),
          ErrorState(
            title: 'Could not load trips',
            message: 'Please check your connection and try again.',
            onRetry: () => _snack('Retry tapped'),
          ),
          const SizedBox(height: 28),
          _heading('08 · FeaturedDestinationCard',
              'widgets/featured_destination_card.dart'),
          SizedBox(
            height: 260,
            child: FeaturedDestinationCard(
              destination: _destination,
              isSaved: _saved,
              onTap: () => _snack('Featured destination tapped'),
              onToggleSaved: () => setState(() => _saved = !_saved),
            ),
          ),
          const SizedBox(height: 28),
          _heading('09 · ItineraryTimeline', 'widgets/itinerary_timeline.dart'),
          ItineraryTimeline(
            activities: _activities,
            currency: 'LKR',
            onTap: (activity) => _snack(activity.title),
            onToggleCompleted: (activity) =>
                _snack('Toggle: ${activity.title}'),
          ),
          const SizedBox(height: 28),
          _heading('10 · LoadingState', 'widgets/loading_state.dart'),
          const SizedBox(
            height: 130,
            child: LoadingState(message: 'Loading your destinations…'),
          ),
          const SizedBox(height: 28),
          _heading('11 · OfflineIndicator', 'widgets/offline_indicator.dart'),
          const OfflineIndicator(),
          const SizedBox(height: 28),
          _heading('12 · AppSearchBar', 'widgets/search_bar.dart'),
          AppSearchBar(
            initialValue: 'Ella',
            onChanged: (value) {},
            onSubmitted: (value) => _snack('Search: $value'),
          ),
          const SizedBox(height: 28),
          _heading('13 · SectionHeader', 'widgets/section_header.dart'),
          SectionHeader(
            title: 'Popular destinations',
            subtitle: 'Places worth exploring',
            actionLabel: 'See all',
            onAction: () => _snack('See all tapped'),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(height: 28),
          _heading('14 · Spending charts', 'widgets/spending_chart.dart'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SpendingDonut(summary: _summary),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DailySpendBars(summary: _summary),
            ),
          ),
          const SizedBox(height: 28),
          _heading('15 · TripCard', 'widgets/trip_card.dart'),
          TripCard(
            trip: _trip,
            destinations: [_destination],
            spent: 32500,
            onTap: () => _snack('Trip card tapped'),
            hasPendingChanges: true,
          ),
        ],
      ),
    );
  }

  Widget _heading(String title, String file) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            file,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
