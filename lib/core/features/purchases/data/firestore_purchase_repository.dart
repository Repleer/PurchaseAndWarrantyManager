import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/firestore_errors.dart';
import '../../../data/firestore_paths.dart';
import '../../../data/firestore_write.dart';
import '../domain/purchase.dart';
import 'purchase_firestore_mapper.dart';
import 'purchase_repository.dart';

/// Репозиторій покупок у Cloud Firestore: `users/{uid}/purchases`.
///
/// Офлайн-режим забезпечує вбудований кеш Firestore: читання без мережі
/// повертають кешовані документи, а записи ставляться в чергу.
class FirestorePurchaseRepository implements PurchaseRepository {
  FirestorePurchaseRepository(this._db, {this.initialData});

  final FirebaseFirestore _db;

  /// Дані для одноразового перенесення в хмару (локальні JSON з ЛР5).
  final Future<List<Purchase>> Function(String userId)? initialData;

  CollectionReference<Map<String, dynamic>> _collection(String uid) => _db
      .collection(FirestorePaths.users)
      .doc(uid)
      .collection(FirestorePaths.purchases);

  DocumentReference<Map<String, dynamic>> _migration(String uid) => _db
      .collection(FirestorePaths.users)
      .doc(uid)
      .collection(FirestorePaths.meta)
      .doc(FirestorePaths.migrationDoc);

  @override
  Future<List<Purchase>> fetchAll({required String userId}) async {
    try {
      await _migrateIfNeeded(userId);
      final QuerySnapshot<Map<String, dynamic>> snapshot = await _collection(
        userId,
      ).orderBy('purchaseDate', descending: true).get();
      return List<Purchase>.unmodifiable(
        snapshot.docs.map(PurchaseFirestoreMapper.fromFirestore),
      );
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  /// Живий потік покупок — альтернатива [fetchAll] для реактивного UI.
  Stream<List<Purchase>> watchAll({required String userId}) =>
      _collection(userId)
          .orderBy('purchaseDate', descending: true)
          .snapshots()
          .map(
            (snapshot) => List<Purchase>.unmodifiable(
              snapshot.docs.map(PurchaseFirestoreMapper.fromFirestore),
            ),
          );

  @override
  Future<Purchase> create({
    required String userId,
    required Purchase purchase,
  }) async {
    try {
      final Map<String, dynamic> data = {
        ...PurchaseFirestoreMapper.toFirestore(purchase),
        'createdAt': FieldValue.serverTimestamp(),
      };
      await awaitFirestoreWrite(_collection(userId).doc(purchase.id).set(data));
      return purchase;
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  @override
  Future<Purchase> update({
    required String userId,
    required Purchase purchase,
  }) async {
    try {
      // update() падає з not-found, якщо документа немає — як і локальна версія.
      await awaitFirestoreWrite(
        _collection(userId)
            .doc(purchase.id)
            .update(PurchaseFirestoreMapper.toFirestore(purchase)),
      );
      return purchase;
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  @override
  Future<void> delete({
    required String userId,
    required String purchaseId,
  }) async {
    try {
      await awaitFirestoreWrite(_collection(userId).doc(purchaseId).delete());
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  /// Один раз переносить локальні покупки в хмару для нового акаунта.
  Future<void> _migrateIfNeeded(String uid) async {
    final loader = initialData;
    if (loader == null) return;
    final DocumentSnapshot<Map<String, dynamic>> flag = await _migration(uid)
        .get();
    if (flag.data()?[FirestorePaths.purchases] == true) return;
    final QuerySnapshot<Map<String, dynamic>> existing = await _collection(uid)
        .limit(1)
        .get();
    final WriteBatch batch = _db.batch();
    if (existing.docs.isEmpty) {
      for (final Purchase purchase in await loader(uid)) {
        batch.set(_collection(uid).doc(purchase.id), {
          ...PurchaseFirestoreMapper.toFirestore(purchase),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    }
    batch.set(_migration(uid), {
      FirestorePaths.purchases: true,
    }, SetOptions(merge: true));
    await awaitFirestoreWrite(batch.commit());
  }
}
