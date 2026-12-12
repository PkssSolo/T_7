import 'dart:async';

import 'package:get/get.dart';
import 'package:newapp/core/network/network_service.dart';
import 'package:newapp/data/local/category_local_source.dart';
import 'package:newapp/data/remote/category_remote_source.dart';
import 'package:newapp/domain/models/category.dart';

class SyncReport {
  final int syncedCount;
  final int rolledBackCount;
  final int failedCount;
  final bool skippedOffline;
  final List<String> rollbackMessages;

  const SyncReport({
    this.syncedCount = 0,
    this.rolledBackCount = 0,
    this.failedCount = 0,
    this.skippedOffline = false,
    this.rollbackMessages = const <String>[],
  });

  bool get hasErrors => rolledBackCount > 0 || failedCount > 0;
}

class SyncService extends GetxService {
  final CategoryLocalSource _localSource;
  final CategoryRemoteSource _remoteSource;
  final NetworkService _networkService;

  final RxBool isSyncing = false.obs;
  final RxInt pendingCount = 0.obs;
  final RxInt syncRevision = 0.obs;
  final Rxn<DateTime> lastSyncedAt = Rxn<DateTime>();
  final RxString lastSyncMessage = ''.obs;
  final RxList<String> rollbackEvents = <String>[].obs;
  final RxnString lastRollbackNotice = RxnString();

  final Map<String, Category> _rollbackSnapshots = <String, Category>{};
  Worker? _onlineWorker;
  Future<SyncReport>? _activeSync;

  SyncService({
    required CategoryLocalSource localSource,
    required CategoryRemoteSource remoteSource,
    required NetworkService networkService,
  })  : _localSource = localSource,
        _remoteSource = remoteSource,
        _networkService = networkService;

  @override
  void onInit() {
    super.onInit();
    _onlineWorker = ever<bool>(_networkService.isOnline, (bool online) {
      if (online) {
        syncPending();
      }
    });
    refreshPendingCount();
  }

  /// Captures the pre-mutation baseline for rollback if a remote 4xx occurs.
  void saveRollbackSnapshot(Category previous) {
    if (previous.syncStatus == SyncStatus.pendingCreate) {
      return;
    }
    _rollbackSnapshots.putIfAbsent(previous.id, () => previous);
  }

  void clearRollbackSnapshot(String id) {
    _rollbackSnapshots.remove(id);
  }

  Category? getRollbackSnapshot(String id) => _rollbackSnapshots[id];

  Future<int> refreshPendingCount() async {
    final all = await _localSource.getAll();
    final count =
        all.where((c) => c.syncStatus != SyncStatus.synced).length;
    pendingCount.value = count;
    return count;
  }

  Future<SyncReport> syncPending({bool pullRemote = false}) {
    final existing = _activeSync;
    if (existing != null) {
      return existing;
    }
    final future = _executeSync(pullRemote: pullRemote);
    _activeSync = future;
    return future.whenComplete(() {
      if (identical(_activeSync, future)) {
        _activeSync = null;
      }
    });
  }

  Future<SyncReport> _executeSync({required bool pullRemote}) async {
    if (!_networkService.isOnline.value) {
      await refreshPendingCount();
      lastSyncMessage.value = 'Offline: queued locally';
      return const SyncReport(skippedOffline: true);
    }

    isSyncing.value = true;
    var syncedCount = 0;
    var rolledBackCount = 0;
    var failedCount = 0;
    final rollbackMessages = <String>[];

    try {
      final allLocal = await _localSource.getAll();
      final pending = allLocal
          .where((c) => c.syncStatus != SyncStatus.synced)
          .toList()
        ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));

      for (final item in pending) {
        try {
          switch (item.syncStatus) {
            case SyncStatus.pendingCreate:
              final created = await _remoteSource.create(item);
              await _localSource.upsert(
                created.copyWith(
                  id: item.id,
                  syncStatus: SyncStatus.synced,
                ),
              );
              await _localSource.markSynced(item.id);
              clearRollbackSnapshot(item.id);
              syncedCount++;
              break;

            case SyncStatus.pendingUpdate:
              final updated = await _remoteSource.update(item);
              await _localSource.upsert(
                updated.copyWith(
                  id: item.id,
                  syncStatus: SyncStatus.synced,
                ),
              );
              await _localSource.markSynced(item.id);
              clearRollbackSnapshot(item.id);
              syncedCount++;
              break;

            case SyncStatus.pendingDelete:
              await _remoteSource.delete(item.id);
              await _localSource.delete(item.id);
              clearRollbackSnapshot(item.id);
              syncedCount++;
              break;

            case SyncStatus.synced:
              break;
          }
        } on RemoteApiException catch (e) {
          if (e.isClientError) {
            final notice = await _rollbackOnClientError(item, e);
            rollbackMessages.add(notice);
            rollbackEvents.insert(0, notice);
            if (rollbackEvents.length > 20) {
              rollbackEvents.removeLast();
            }
            lastRollbackNotice.value = notice;
            rolledBackCount++;
          } else {
            failedCount++;
          }
        } catch (_) {
          failedCount++;
        }
      }

      if (pullRemote && failedCount == 0) {
        try {
          await _pullAndMergeRemote();
        } on RemoteApiException catch (e) {
          if (!e.isClientError) {
            failedCount++;
          }
        } catch (_) {
          failedCount++;
        }
      }

      await refreshPendingCount();
      if (failedCount == 0) {
        lastSyncedAt.value = DateTime.now();
      }
      lastSyncMessage.value = _buildSummaryMessage(
        syncedCount: syncedCount,
        rolledBackCount: rolledBackCount,
        failedCount: failedCount,
      );
      syncRevision.value++;

      return SyncReport(
        syncedCount: syncedCount,
        rolledBackCount: rolledBackCount,
        failedCount: failedCount,
        rollbackMessages: rollbackMessages,
      );
    } finally {
      isSyncing.value = false;
    }
  }

  Future<String> _rollbackOnClientError(
    Category item,
    RemoteApiException error,
  ) async {
    final code = error.statusCode ?? 400;

    switch (item.syncStatus) {
      case SyncStatus.pendingCreate:
        await _localSource.delete(item.id);
        clearRollbackSnapshot(item.id);
        return 'Create rejected (HTTP $code): removed "${item.name}".';

      case SyncStatus.pendingUpdate:
        if (error.isNotFound) {
          await _localSource.delete(item.id);
          clearRollbackSnapshot(item.id);
          return 'Update rejected (HTTP 404): removed missing "${item.name}".';
        }
        final snapshot = _rollbackSnapshots.remove(item.id);
        if (snapshot != null) {
          await _localSource.upsert(
            snapshot.copyWith(syncStatus: SyncStatus.synced),
          );
          return 'Update rejected (HTTP $code): restored "${snapshot.name}".';
        }
        try {
          final remote = await _remoteSource.fetchById(item.id);
          if (remote != null) {
            await _localSource.upsert(
              remote.copyWith(syncStatus: SyncStatus.synced),
            );
            return 'Update rejected (HTTP $code): restored "${remote.name}" from server.';
          }
          await _localSource.delete(item.id);
          return 'Update rejected (HTTP $code): removed "${item.name}".';
        } catch (_) {
          await _localSource.markSynced(item.id);
          return 'Update rejected (HTTP $code): could not restore previous version.';
        }

      case SyncStatus.pendingDelete:
        if (error.isNotFound) {
          await _localSource.delete(item.id);
          clearRollbackSnapshot(item.id);
          return 'Delete reconciled (HTTP 404): removed "${item.name}" locally.';
        }
        final snapshot = _rollbackSnapshots.remove(item.id);
        if (snapshot != null) {
          await _localSource.upsert(
            snapshot.copyWith(syncStatus: SyncStatus.synced),
          );
          return 'Delete rejected (HTTP $code): restored "${snapshot.name}".';
        }
        try {
          final remote = await _remoteSource.fetchById(item.id);
          if (remote != null) {
            await _localSource.upsert(
              remote.copyWith(syncStatus: SyncStatus.synced),
            );
            return 'Delete rejected (HTTP $code): restored "${remote.name}" from server.';
          }
        } catch (_) {}
        await _localSource.upsert(item.copyWith(syncStatus: SyncStatus.synced));
        return 'Delete rejected (HTTP $code): restored "${item.name}".';

      case SyncStatus.synced:
        return '';
    }
  }

  Future<void> _pullAndMergeRemote() async {
    final remoteItems = await _remoteSource.fetchAll();
    final localItems = await _localSource.getAll();
    final localById = <String, Category>{
      for (final c in localItems) c.id: c,
    };
    final remoteIds = <String>{};

    for (final remote in remoteItems) {
      remoteIds.add(remote.id);
      final local = localById[remote.id];
      if (local != null && local.syncStatus != SyncStatus.synced) {
        // Keep un-synced local mutations until pushed.
        continue;
      }
      await _localSource.upsert(
        remote.copyWith(syncStatus: SyncStatus.synced),
      );
    }

    for (final local in localItems) {
      if (local.syncStatus == SyncStatus.synced &&
          !remoteIds.contains(local.id)) {
        await _localSource.delete(local.id);
      }
    }
  }

  String _buildSummaryMessage({
    required int syncedCount,
    required int rolledBackCount,
    required int failedCount,
  }) {
    if (syncedCount == 0 && rolledBackCount == 0 && failedCount == 0) {
      return 'All categories synced';
    }
    final parts = <String>[];
    if (syncedCount > 0) parts.add('$syncedCount synced');
    if (rolledBackCount > 0) parts.add('$rolledBackCount rolled back');
    if (failedCount > 0) parts.add('$failedCount deferred');
    return parts.join(', ');
  }

  @override
  void onClose() {
    _onlineWorker?.dispose();
    super.onClose();
  }
}
