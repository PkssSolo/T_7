import 'package:drift/drift.dart';
import 'package:newapp/data/local/app_database.dart';
import 'package:newapp/data/local/category_local_source.dart';
import 'package:newapp/domain/models/category.dart';

class DriftCategoryLocalSource implements CategoryLocalSource {
  final AppDatabase _db;

  DriftCategoryLocalSource(this._db);

  @override
  Future<List<Category>> getAll() async {
    final rows = await (_db.select(_db.categories)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAtMillis)]))
        .get();
    return rows.map(_toDomain).toList();
  }

  @override
  Future<Category?> getById(String id) async {
    final row = await (_db.select(_db.categories)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<void> upsert(Category c) async {
    await _db.into(_db.categories).insertOnConflictUpdate(
          CategoriesCompanion.insert(
            id: c.id,
            name: c.name,
            updatedAtMillis: c.updatedAt.toUtc().millisecondsSinceEpoch,
            syncStatus: c.syncStatus,
          ),
        );
  }

  @override
  Future<void> delete(String id) async {
    await (_db.delete(_db.categories)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<void> markSynced(String id) async {
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      const CategoriesCompanion(
        syncStatus: Value(SyncStatus.synced),
      ),
    );
  }

  Category _toDomain(CategoryRow row) {
    return Category(
      id: row.id,
      name: row.name,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        row.updatedAtMillis,
        isUtc: true,
      ),
      syncStatus: row.syncStatus,
    );
  }
}
