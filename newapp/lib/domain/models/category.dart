enum SyncStatus {
  synced,
  pendingCreate,
  pendingUpdate,
  pendingDelete,
}

SyncStatus syncStatusFromRaw(dynamic raw) {
  if (raw is SyncStatus) {
    return raw;
  }
  if (raw is int && raw >= 0 && raw < SyncStatus.values.length) {
    return SyncStatus.values[raw];
  }
  if (raw is String) {
    final normalized = raw.trim().toLowerCase();
    switch (normalized) {
      case 'synced':
      case 'syncstatus.synced':
        return SyncStatus.synced;
      case 'pendingcreate':
      case 'pending_create':
      case 'syncstatus.pendingcreate':
        return SyncStatus.pendingCreate;
      case 'pendingupdate':
      case 'pending_update':
      case 'syncstatus.pendingupdate':
        return SyncStatus.pendingUpdate;
      case 'pendingdelete':
      case 'pending_delete':
      case 'syncstatus.pendingdelete':
        return SyncStatus.pendingDelete;
    }
  }
  return SyncStatus.synced;
}

String syncStatusToString(SyncStatus status) {
  switch (status) {
    case SyncStatus.synced:
      return 'synced';
    case SyncStatus.pendingCreate:
      return 'pendingCreate';
    case SyncStatus.pendingUpdate:
      return 'pendingUpdate';
    case SyncStatus.pendingDelete:
      return 'pendingDelete';
  }
}

class Category {
  final String id;
  final String name;
  final DateTime updatedAt;
  final SyncStatus syncStatus;

  const Category({
    required this.id,
    required this.name,
    required this.updatedAt,
    required this.syncStatus,
  });

  Category copyWith({
    String? id,
    String? name,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'syncStatus': syncStatusToString(syncStatus),
    };
  }

  Map<String, dynamic> toRemoteJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory Category.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'] ?? json['_id'] ?? '';
    final rawName = json['name'] ?? '';
    final rawUpdatedAt = json['updatedAt'] ?? json['updated_at'];
    final rawSyncStatus = json['syncStatus'] ?? json['sync_status'];

    DateTime parsedDate;
    if (rawUpdatedAt is DateTime) {
      parsedDate = rawUpdatedAt;
    } else if (rawUpdatedAt is int) {
      parsedDate = DateTime.fromMillisecondsSinceEpoch(rawUpdatedAt, isUtc: true);
    } else if (rawUpdatedAt is String && rawUpdatedAt.isNotEmpty) {
      parsedDate = DateTime.tryParse(rawUpdatedAt) ?? DateTime.now().toUtc();
    } else {
      parsedDate = DateTime.now().toUtc();
    }

    return Category(
      id: rawId.toString(),
      name: rawName.toString(),
      updatedAt: parsedDate.toUtc(),
      syncStatus: syncStatusFromRaw(rawSyncStatus),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Category &&
        other.id == id &&
        other.name == name &&
        other.updatedAt == updatedAt &&
        other.syncStatus == syncStatus;
  }

  @override
  int get hashCode => Object.hash(id, name, updatedAt, syncStatus);

  @override
  String toString() {
    return 'Category(id: $id, name: $name, updatedAt: $updatedAt, syncStatus: ${syncStatusToString(syncStatus)})';
  }
}
