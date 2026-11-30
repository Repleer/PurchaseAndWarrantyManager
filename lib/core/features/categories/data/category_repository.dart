import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/firestore_paths.dart';
import '../domain/product_category.dart';

/// Контракт довідника категорій.
abstract interface class CategoryRepository {
  Future<List<ProductCategory>> fetchAll();
}

/// Довідник у колекції `categories` (лише читання для користувачів).
///
/// Якщо колекція порожня або недоступна, повертається локальний довідник
/// [ProductCategory.defaults], тож застосунок працює і без мережі.
class FirestoreCategoryRepository implements CategoryRepository {
  FirestoreCategoryRepository(this._db);

  final FirebaseFirestore _db;

  @override
  Future<List<ProductCategory>> fetchAll() async {
    try {
      final QuerySnapshot<Map<String, dynamic>> snapshot = await _db
          .collection(FirestorePaths.categories)
          .orderBy('name')
          .get();
      if (snapshot.docs.isEmpty) return ProductCategory.defaults;
      return [
        for (final doc in snapshot.docs)
          ProductCategory(
            id: doc.id,
            name: doc.data()['name'] as String? ?? doc.id,
            iconName: doc.data()['iconName'] as String? ?? 'category',
          ),
      ];
    } on FirebaseException {
      return ProductCategory.defaults;
    }
  }
}
