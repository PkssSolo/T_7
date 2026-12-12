import 'package:hive/hive.dart';
import 'package:newapp/data/local/category_local_source.dart';
import 'package:newapp/domain/models/category.dart';

class HiveCategoryLocalSource implements CategoryLocalSource {
  final Box<dynamic> _box;

  HiveCategoryLocalSource(this._box);

  @override
  Future<List<Category>> getAll() async {
    final categories = <Category>[];
    for (final value in _box.values) {
      if (value is Map) {
        categories.add(
          Category.fromJson(Map<String, dynamic>.from(value)),
        );
      }
    }
    categories.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return categories;
  }

  @override
  Future<Category?> getById(String id) async {
    final raw = _box.get(id);
    if (raw is Map) {
      return Category.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  @override
  Future<void> upsert(Category c) async {
    await _box.put(c.id, c.toJson());
  }

  @override
  Future<void> delete(String id) async {
    await _box.delete(id);
  }

  @override
  Future<void> markSynced(String id) async {
    final existing = await getById(id);
    if (existing == null) return;
    await upsert(existing.copyWith(syncStatus: SyncStatus.synced));
  }
}
