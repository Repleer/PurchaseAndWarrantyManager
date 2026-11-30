import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/firestore_errors.dart';
import '../../../data/firestore_paths.dart';
import '../../../data/firestore_write.dart';
import '../domain/claim.dart';
import 'claim_firestore_mapper.dart';
import 'claim_repository.dart';

/// Репозиторій гарантійних звернень у Cloud Firestore: `users/{uid}/claims`.
class FirestoreClaimRepository implements ClaimRepository {
  FirestoreClaimRepository(
    this._db, {
    this.initialData,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  /// Дані для одноразового перенесення в хмару (локальні JSON з ЛР5).
  final Future<List<Claim>> Function(String userId)? initialData;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection(FirestorePaths.users).doc(uid);

  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _user(uid).collection(FirestorePaths.claims);

  DocumentReference<Map<String, dynamic>> _meta(String uid, String doc) =>
      _user(uid).collection(FirestorePaths.meta).doc(doc);

  @override
  Future<List<Claim>> fetchAll({required String userId}) async {
    try {
      await _migrateIfNeeded(userId);
      final QuerySnapshot<Map<String, dynamic>> snapshot = await _collection(
        userId,
      ).orderBy('createdAt', descending: true).get();
      return List<Claim>.unmodifiable(
        snapshot.docs.map(ClaimFirestoreMapper.fromFirestore),
      );
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  /// Живий потік звернень: оновлення статусу видно без перезавантаження.
  Stream<List<Claim>> watchAll({required String userId}) =>
      _collection(userId)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map(
            (snapshot) => List<Claim>.unmodifiable(
              snapshot.docs.map(ClaimFirestoreMapper.fromFirestore),
            ),
          );

  @override
  Future<Claim> create({required String userId, required Claim claim}) async {
    try {
      await awaitFirestoreWrite(
        _collection(userId)
            .doc(claim.id)
            .set(ClaimFirestoreMapper.toFirestore(claim)),
      );
      return claim;
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  @override
  Future<Claim> update({required String userId, required Claim claim}) async {
    try {
      await awaitFirestoreWrite(
        _collection(userId)
            .doc(claim.id)
            .update(ClaimFirestoreMapper.toFirestore(claim)),
      );
      return claim;
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  @override
  Future<void> delete({required String userId, required String claimId}) async {
    try {
      await awaitFirestoreWrite(_collection(userId).doc(claimId).delete());
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  /// Видає номер формату `ГВ-2026-010` через транзакцію над лічильником.
  ///
  /// Транзакція гарантує унікальність навіть при поданні з кількох пристроїв.
  /// Транзакції не працюють офлайн, тому без мережі номер обчислюється з
  /// кешованих звернень (той самий підхід, що й у локальній версії ЛР5).
  @override
  Future<String> nextNumber({required String userId}) async {
    final int year = _clock().year;
    final DocumentReference<Map<String, dynamic>> counter = _meta(
      userId,
      FirestorePaths.countersDoc,
    );
    int next;
    try {
      next = await _db
          .runTransaction<int>((transaction) async {
            final DocumentSnapshot<Map<String, dynamic>> snapshot =
                await transaction.get(counter);
            final int stored =
                (snapshot.data()?['claimSeq'] as num?)?.toInt() ?? 0;
            final int fromClaims = await _maxFromClaims(userId);
            final int value = (stored > fromClaims ? stored : fromClaims) + 1;
            transaction.set(counter, {
              'claimSeq': value,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
            return value;
          })
          .timeout(firestoreAckTimeout);
    } catch (_) {
      next = await _maxFromClaims(userId) + 1;
    }
    return 'ГВ-$year-${next.toString().padLeft(3, '0')}';
  }

  Future<int> _maxFromClaims(String uid) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _collection(uid)
        .get();
    int max = 0;
    for (final doc in snapshot.docs) {
      final String number = doc.data()['number'] as String? ?? '';
      final int value = int.tryParse(number.split('-').last) ?? 0;
      if (value > max) max = value;
    }
    return max;
  }

  Future<void> _migrateIfNeeded(String uid) async {
    final loader = initialData;
    if (loader == null) return;
    final DocumentReference<Map<String, dynamic>> flagRef = _meta(
      uid,
      FirestorePaths.migrationDoc,
    );
    final DocumentSnapshot<Map<String, dynamic>> flag = await flagRef.get();
    if (flag.data()?[FirestorePaths.claims] == true) return;
    final QuerySnapshot<Map<String, dynamic>> existing = await _collection(uid)
        .limit(1)
        .get();
    final WriteBatch batch = _db.batch();
    if (existing.docs.isEmpty) {
      for (final Claim claim in await loader(uid)) {
        batch.set(
          _collection(uid).doc(claim.id),
          ClaimFirestoreMapper.toFirestore(claim),
        );
      }
    }
    batch.set(flagRef, {FirestorePaths.claims: true}, SetOptions(merge: true));
    await awaitFirestoreWrite(batch.commit());
  }
}
