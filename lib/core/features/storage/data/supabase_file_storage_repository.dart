import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;

import '../../../data/data_failure.dart';
import '../domain/picked_file.dart';
import '../domain/stored_file.dart';
import 'file_storage_repository.dart';

/// FileStorageRepository implementation backed by Supabase Storage.
///
/// The public bucket keeps existing image/document URLs usable by the UI.
/// Upload and delete policies must restrict writes to the Firebase-auth user
/// whose uid appears in the `users/{uid}/...` object path.
class SupabaseFileStorageRepository implements FileStorageRepository {
  SupabaseFileStorageRepository({
    String? supabaseUrl,
    String? supabaseAnonKey,
    String? bucket,
    DateTime Function()? clock,
    SupabaseClient? client,
  }) : _supabaseUrl =
           supabaseUrl ?? const String.fromEnvironment('SUPABASE_URL'),
       _supabaseAnonKey =
           supabaseAnonKey ?? const String.fromEnvironment('SUPABASE_ANON_KEY'),
       _bucket = bucket ?? 'warranty-files',
       _clock = clock ?? DateTime.now,
       _providedClient = client;

  static const int _maxBytes = 50 * 1024 * 1024;
  final String _supabaseUrl;
  final String _supabaseAnonKey;
  final String _bucket;
  final DateTime Function() _clock;
  final SupabaseClient? _providedClient;
  SupabaseClient? _createdClient;

  SupabaseClient get _client {
    final SupabaseClient? provided = _providedClient;
    if (provided != null) return provided;
    final SupabaseClient? existing = _createdClient;
    if (existing != null) return existing;

    if (_supabaseUrl.isEmpty || _supabaseAnonKey.isEmpty) {
      throw const DataFailure(
        'Supabase не налаштовано. Запустіть застосунок із '
        'SUPABASE_URL і SUPABASE_ANON_KEY.',
      );
    }

    return _createdClient = SupabaseClient(
      _supabaseUrl,
      _supabaseAnonKey,
      accessToken: _firebaseAccessToken,
    );
  }

  Future<String?> _firebaseAccessToken() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return user.getIdToken();
  }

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
    if (userId.isEmpty ||
        userId.contains('/') ||
        userId == '.' ||
        userId == '..') {
      throw const DataFailure('Некоректний ідентифікатор користувача.');
    }

    final String safeFolder = _safeFolder(folder);
    final String path =
        'users/$userId/$safeFolder/${_clock().millisecondsSinceEpoch}_${_safeName(file.name)}';
    onProgress?.call(0);

    try {
      final bucket = _client.storage.from(_bucket);
      await bucket.uploadBinary(
        path,
        file.bytes,
        fileOptions: FileOptions(
          contentType: file.contentType,
          upsert: false,
          metadata: {'originalName': file.name},
        ),
      );
      final String url = bucket.getPublicUrl(path);
      onProgress?.call(1);
      return StoredFile(
        url: url,
        storagePath: path,
        fileName: file.name,
        sizeBytes: file.sizeBytes,
        contentType: file.contentType,
      );
    } on StorageException catch (error) {
      throw DataFailure('Помилка Supabase Storage: ${error.message}');
    } on DataFailure {
      rethrow;
    } catch (error) {
      throw DataFailure('Не вдалося завантажити файл у Supabase: $error');
    }
  }

  @override
  Future<void> deleteByUrl(String url) async {
    final String? path = _pathFromPublicUrl(url);
    if (path == null) return;
    try {
      await _client.storage.from(_bucket).remove([path]);
    } on StorageException catch (error) {
      throw DataFailure(
        'Не вдалося видалити файл із Supabase: ${error.message}',
      );
    } catch (error) {
      throw DataFailure('Не вдалося видалити файл із Supabase: $error');
    }
  }

  String? _pathFromPublicUrl(String rawUrl) {
    final Uri? uri = Uri.tryParse(rawUrl);
    final Uri? base = Uri.tryParse(_supabaseUrl);
    if (uri == null || base == null || uri.host != base.host) return null;

    final List<String> segments = uri.pathSegments;
    final int marker = segments.indexOf('public');
    if (marker < 0 ||
        marker + 2 >= segments.length ||
        segments[marker + 1] != _bucket) {
      return null;
    }
    return segments.skip(marker + 2).join('/');
  }

  static String _safeFolder(String folder) {
    final List<String> segments = folder.split('/');
    if (segments.any(
      (segment) =>
          segment.isEmpty ||
          segment == '.' ||
          segment == '..' ||
          segment.contains('\\'),
    )) {
      throw const DataFailure('Некоректний шлях до файлу.');
    }
    return segments.map(_safeName).join('/');
  }

  static String _safeName(String name) {
    final String cleaned = name
        .trim()
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'[^\w.\-а-яА-ЯіІїЇєЄґҐ]'), '');
    return cleaned.isEmpty ? 'file' : cleaned;
  }
}
