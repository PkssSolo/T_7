import 'package:newapp/domain/models/category.dart';

abstract class CategoryLocalSource {
  Future<List<Category>> getAll();
  Future<Category?> getById(String id);
  Future<void> upsert(Category c);
  Future<void> delete(String id);
  Future<void> markSynced(String id);
}
