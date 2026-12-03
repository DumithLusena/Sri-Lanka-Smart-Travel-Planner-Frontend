import '../../core/network/api_exception.dart';
import '../models/destination.dart';
import '../models/sync_models.dart';
import '../remote/remote_apis.dart';
import 'offline_first.dart';

class DestinationRepository extends OfflineFirstRepository {
  DestinationRepository({required this.api, required super.local, required super.sync, required super.connectivity});

  final DestinationApi api;

  Future<List<Destination>> cached() => local.destinations.all();
  Future<List<DestinationCategory>> cachedCategories() => local.destinations.categories();
  Future<DateTime?> lastUpdated() => local.destinations.lastCachedAt();

  Future<bool> refresh() async {
    if (!connectivity.isOnline && !await connectivity.probe()) return false;
    try {
      final results = await Future.wait([api.all(), api.categories()]);
      await local.destinations.replaceAll(results[0] as List<Destination>);
      await local.destinations.replaceCategories(results[1] as List<DestinationCategory>);
      return true;
    } on ApiException catch (e) {
      if (e.isNetworkError) return false;
      rethrow;
    }
  }

  Future<Destination?> byId(int id) async {
    final cachedItem = await local.destinations.byId(id);
    if (cachedItem != null) return cachedItem;
    if (!connectivity.isOnline) return null;
    final fresh = await api.get(id);
    await local.destinations.upsert(fresh);
    return fresh;
  }

  Future<List<int>> savedIds() => local.saved.idsNewestFirst();

  Future<void> setSaved(int destinationId, bool saved) async {
    if (saved) {
      await local.saved.add(destinationId);
    } else {
      await local.saved.remove(destinationId);
    }
    await sendOrQueue<void>(
      op: operation(
        entity: SyncEntity.savedDestination,
        action: saved ? SyncAction.create : SyncAction.delete,
        entityId: '$destinationId',
      ),
      remote: () => saved ? api.save(destinationId) : api.unsave(destinationId),
      revert: () => saved ? local.saved.remove(destinationId) : local.saved.add(destinationId),
    );
  }
}
