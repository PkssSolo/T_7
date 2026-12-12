import 'package:get/get.dart';
import 'package:newapp/core/network/network_service.dart';
import 'package:newapp/core/sync/sync_service.dart';
import 'package:newapp/data/local/category_local_source.dart';
import 'package:newapp/domain/models/category.dart';
import 'package:uuid/uuid.dart';

enum CategoryFilter {
  all,
  synced,
  pending,
  pendingDelete,
}

class CategoryController extends GetxController {
  final CategoryLocalSource _localSource;
  final SyncService _syncService;
  final NetworkService _networkService;
  final Uuid _uuid;

  final RxList<Category> allCategories = <Category>[].obs;
  final RxBool isLoading = false.obs;
  final RxString searchQuery = ''.obs;
  final Rx<CategoryFilter> activeFilter = CategoryFilter.all.obs;
  final RxnString feedbackMessage = RxnString();

  Worker? _syncRevisionWorker;
  Worker? _rollbackWorker;

  CategoryController({
    required CategoryLocalSource localSource,
    required SyncService syncService,
    required NetworkService networkService,
    Uuid? uuid,
  })  : _localSource = localSource,
        _syncService = syncService,
        _networkService = networkService,
        _uuid = uuid ?? const Uuid();

  @override
  void onInit() {
    super.onInit();
    _syncRevisionWorker = ever<int>(_syncService.syncRevision, (_) {
      loadCategories();
    });
    _rollbackWorker = ever<String?>(_syncService.lastRollbackNotice, (notice) {
      if (notice != null && notice.isNotEmpty) {
        feedbackMessage.value = notice;
      }
    });
    loadCategories();
  }

  List<Category> get visibleCategories {
    final query = searchQuery.value.trim().toLowerCase();
    final filter = activeFilter.value;

    return allCategories.where((Category item) {
      final matchesFilter = _matchesFilter(item, filter);
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return item.name.toLowerCase().contains(query);
    }).toList();
  }

  bool _matchesFilter(Category item, CategoryFilter filter) {
    switch (filter) {
      case CategoryFilter.all:
        return true;
      case CategoryFilter.synced:
        return item.syncStatus == SyncStatus.synced;
      case CategoryFilter.pending:
        return item.syncStatus != SyncStatus.synced;
      case CategoryFilter.pendingDelete:
        return item.syncStatus == SyncStatus.pendingDelete;
    }
  }

  int get totalCount => allCategories.length;

  int get syncedCount =>
      allCategories.where((c) => c.syncStatus == SyncStatus.synced).length;

  int get pendingCreateCount => allCategories
      .where((c) => c.syncStatus == SyncStatus.pendingCreate)
      .length;

  int get pendingUpdateCount => allCategories
      .where((c) => c.syncStatus == SyncStatus.pendingUpdate)
      .length;

  int get pendingDeleteCount => allCategories
      .where((c) => c.syncStatus == SyncStatus.pendingDelete)
      .length;

  int get totalPendingCount =>
      pendingCreateCount + pendingUpdateCount + pendingDeleteCount;

  Future<void> loadCategories() async {
    isLoading.value = true;
    try {
      final items = await _localSource.getAll();
      allCategories.assignAll(items);
      await _syncService.refreshPendingCount();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> createCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    final newCategory = Category(
      id: _uuid.v4(),
      name: trimmed,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pendingCreate,
    );

    await _localSource.upsert(newCategory);
    await loadCategories();
    _triggerSyncIfOnline();
  }

  Future<void> updateCategory(Category existing, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed == existing.name) return;

    _syncService.saveRollbackSnapshot(existing);

    final nextStatus = existing.syncStatus == SyncStatus.pendingCreate
        ? SyncStatus.pendingCreate
        : SyncStatus.pendingUpdate;

    final updated = existing.copyWith(
      name: trimmed,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: nextStatus,
    );

    await _localSource.upsert(updated);
    await loadCategories();
    _triggerSyncIfOnline();
  }

  /// Soft delete: queues [SyncStatus.pendingDelete] so remote delete syncs
  /// when online (with rollback on 4xx). Never-synced drafts are removed
  /// immediately since the server has no copy.
  Future<void> softDeleteCategory(Category category) async {
    if (category.syncStatus == SyncStatus.pendingCreate) {
      await _localSource.delete(category.id);
      _syncService.clearRollbackSnapshot(category.id);
      await loadCategories();
      return;
    }

    _syncService.saveRollbackSnapshot(category);
    final marked = category.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pendingDelete,
    );
    await _localSource.upsert(marked);
    await loadCategories();
    _triggerSyncIfOnline();
  }

  /// Hard delete: immediately purges the local record without queuing a sync.
  Future<void> hardDeleteCategory(Category category) async {
    await _localSource.delete(category.id);
    _syncService.clearRollbackSnapshot(category.id);
    await loadCategories();
  }

  /// Restores an item marked [SyncStatus.pendingDelete] before it syncs.
  Future<void> restorePendingDelete(Category category) async {
    if (category.syncStatus != SyncStatus.pendingDelete) return;

    final snapshot = _syncService.getRollbackSnapshot(category.id);
    _syncService.clearRollbackSnapshot(category.id);

    final restored = (snapshot ?? category).copyWith(
      syncStatus: SyncStatus.synced,
      updatedAt: DateTime.now().toUtc(),
    );
    await _localSource.upsert(restored);
    await loadCategories();
  }

  Future<SyncReport> syncNow({bool pullRemote = false}) async {
    final report = await _syncService.syncPending(pullRemote: pullRemote);
    await loadCategories();
    return report;
  }

  void setFilter(CategoryFilter filter) {
    activeFilter.value = filter;
  }

  void setSearchQuery(String value) {
    searchQuery.value = value;
  }

  void clearFeedback() {
    feedbackMessage.value = null;
  }

  void _triggerSyncIfOnline() {
    if (_networkService.isOnline.value) {
      _syncService.syncPending();
    }
  }

  @override
  void onClose() {
    _syncRevisionWorker?.dispose();
    _rollbackWorker?.dispose();
    super.onClose();
  }
}
