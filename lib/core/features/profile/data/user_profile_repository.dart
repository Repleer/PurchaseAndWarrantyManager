import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/firestore_errors.dart';
import '../../../data/firestore_paths.dart';
import '../../../data/firestore_write.dart';
import '../domain/user_profile.dart';

/// Контракт збереження профілю користувача у віддаленій БД.
abstract interface class UserProfileRepository {
  Future<UserProfile?> fetch(String uid);

  /// Створює або оновлює документ профілю (merge).
  Future<void> upsert(UserProfile profile);
}

/// Профіль у документі `users/{uid}`.
///
/// Firebase Auth лишається джерелом істини для email і провайдерів входу, а
/// документ Firestore дублює відображувані дані (ім'я, фото, дата реєстрації,
/// провайдери), як це описано в об'єктах даних ЛР2.
class FirestoreUserProfileRepository implements UserProfileRepository {
  FirestoreUserProfileRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection(FirestorePaths.users).doc(uid);

  @override
  Future<UserProfile?> fetch(String uid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> snapshot = await _doc(uid)
          .get();
      final Map<String, dynamic>? data = snapshot.data();
      if (data == null) return null;
      return UserProfile(
        uid: uid,
        email: data['email'] as String? ?? '',
        displayName: data['displayName'] as String?,
        photoUrl: data['photoUrl'] as String?,
        createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
        providers: (data['providers'] as List? ?? const []).cast<String>(),
      );
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  @override
  Future<void> upsert(UserProfile profile) async {
    try {
      await awaitFirestoreWrite(
        _doc(profile.uid).set({
          'email': profile.email,
          'displayName': profile.displayName,
          'photoUrl': profile.photoUrl,
          'createdAt': profile.createdAt == null
              ? null
              : Timestamp.fromDate(profile.createdAt!),
          'providers': profile.providers,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)),
      );
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }
}
