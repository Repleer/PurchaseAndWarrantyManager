import 'dart:async';

import 'package:firebase_storage/firebase_storage.dart';

import '../../../data/data_failure.dart';
import '../../../data/firestore_errors.dart';
import '../domain/picked_file.dart';
import '../domain/stored_file.dart';

/// Контракт хмарного файлового сховища.
abstract interface class FileStorageRepository {
  /// Завантажує [file] у `users/{userId}/{folder}/` і повертає посилання.
  Future<StoredFile> upload({
    required String userId,
    required String folder,
    required PickedFile file,
    void Function(double progress)? onProgress,
  });

  /// Видаляє файл за посиланням, отриманим з [upload].
  Future<void> deleteByUrl(String url);
}

/// Реалізація на Firebase Storage.
///
/// Структура bucket:
/// ```
/// users/{uid}/profile/{file}                    фото профілю
/// users/{uid}/purchases/{purchaseId}/{file}     чеки й гарантійні талони
/// users/{uid}/claims/{claimId}/{file}           фото / відео дефекту
/// ```
/// Файли ніколи не кладуться в корінь bucket: перший сегмент шляху — uid
/// власника, на цьому побудовано Storage Rules.
class FirebaseFileStorageRepository implements FileStorageRepository {
  FirebaseFileStorageRepository(this._storage, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final FirebaseStorage _storage;
  final DateTime Function() _clock;

  static const int _maxBytes = 50 * 1024 * 1024;

  @override
  Future<StoredFile> upload({
    required String userId,
    required String folder,
    required PickedFile file,
    void Function(double progress)? onProgress,
  }) async {
    if (file.sizeBytes == 0) throw const DataFailure('Файл порожній.');
    if (file.sizeBytes > _maxBytes) {
      throw const DataFailure('Файл завеликий (максимум 50 МБ).');
    }
    final String path =
        'users/$userId/$folder/${_clock().millisecondsSinceEpoch}_${_safeName(file.name)}';
    final Reference ref = _storage.ref(path);
    final UploadTask task = ref.putData(
      file.bytes,
      SettableMetadata(
        contentType: file.contentType,
        customMetadata: {'originalName': file.name},
      ),
    );
    final StreamSubscription<TaskSnapshot> progress = task.snapshotEvents
        .listen((snapshot) {
          final int total = snapshot.totalBytes;
          if (total > 0) onProgress?.call(snapshot.bytesTransferred / total);
        }, onError: (Object _) {});
    try {
      await task;
      final String url = await ref.getDownloadURL();
      return StoredFile(
        url: url,
        storagePath: path,
        fileName: file.name,
        sizeBytes: file.sizeBytes,
        contentType: file.contentType,
      );
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    } finally {
      await progress.cancel();
    }
  }

  @override
  Future<void> deleteByUrl(String url) async {
    try {
      await _storage.refFromURL(url).delete();
    } on FirebaseException catch (error) {
      if (error.code == 'object-not-found') return;
      throw firebaseDataFailure(error);
    } on ArgumentError {
      // Посилання не з Firebase Storage (напр. демо-дані) — нічого видаляти.
    }
  }

  /// Лишає в назві лише безпечні символи, щоб шлях був передбачуваним.
  static String _safeName(String name) {
    final String cleaned = name
        .trim()
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'[^\w.\-а-яА-ЯіІїЇєЄґҐ]'), '');
    return cleaned.isEmpty ? 'file' : cleaned;
  }
}
