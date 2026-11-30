import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/data_failure.dart';
import '../../../data/load_status.dart';
import '../../analytics/data/analytics_service.dart';
import '../../auth/data/auth_failure.dart';
import '../../auth/data/auth_repository.dart';
import '../../storage/data/file_picker_service.dart';
import '../../storage/data/file_storage_repository.dart';
import '../../storage/domain/picked_file.dart';
import '../../storage/domain/stored_file.dart';
import '../data/profile_cache.dart';
import '../data/user_profile_repository.dart';
import '../data/user_profile_mapper.dart';
import '../domain/user_profile.dart';

/// Стан профілю з миттєвим показом кешу та оновленням із Firebase.
class ProfileController extends ChangeNotifier {
  ProfileController(
    this._repository,
    this._cache, {
    UserProfile? Function()? currentProfileReader,
    this.analytics,
    this.profileRepository,
    this.storage,
    this.picker,
  }) : _reader =
           currentProfileReader ??
           (() {
             final user = _repository.currentUser;
             return user == null ? null : fromFirebaseUser(user);
           });

  final AuthRepository _repository;
  final ProfileCache _cache;
  final UserProfile? Function() _reader;
  final AnalyticsService? analytics;

  /// ЛР6: документ `users/{uid}` у Firestore.
  final UserProfileRepository? profileRepository;

  /// ЛР6: Firebase Storage для фото профілю.
  final FileStorageRepository? storage;
  final FilePickerService? picker;
  String? _uid;
  int _generation = 0;
  bool _disposed = false;

  LoadStatus status = LoadStatus.initial;
  UserProfile? profile;
  bool isOffline = false;
  bool isSaving = false;
  String? errorMessage;
  String? successMessage;

  /// Прогрес завантаження фото (0..1) або null, якщо завантаження немає.
  double? uploadProgress;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _isCurrent(String uid, int generation) =>
      !_disposed && _uid == uid && _generation == generation;

  /// Прив'язує профіль до сесії або очищує стан після виходу.
  void bindUser(String? uid) {
    if (_disposed) return;
    if (uid == null) {
      reset();
      return;
    }
    if (_uid == uid) return;
    _uid = uid;
    _generation++;
    profile = null;
    isOffline = false;
    isSaving = false;
    errorMessage = null;
    successMessage = null;
    load();
  }

  void reset() {
    if (_disposed) return;
    _uid = null;
    _generation++;
    status = LoadStatus.initial;
    profile = null;
    isOffline = false;
    isSaving = false;
    errorMessage = null;
    successMessage = null;
    _notify();
  }

  /// Спершу віддає кеш, після цього актуальну версію Firebase.
  Future<void> load() async {
    final String? uid = _uid;
    if (_disposed || uid == null) return;
    final int generation = ++_generation;
    status = LoadStatus.loading;
    errorMessage = null;
    _notify();

    try {
      final UserProfile? cached = await _cache.read(uid);
      if (!_isCurrent(uid, generation)) return;
      if (cached != null) {
        profile = cached;
        isOffline = true;
        status = LoadStatus.ready;
        _notify();
      }
    } catch (_) {
      if (!_isCurrent(uid, generation)) return;
      // Кеш не повинен блокувати читання профілю з Firebase.
    }

    try {
      final UserProfile? fresh = _reader();
      if (!_isCurrent(uid, generation)) return;
      if (fresh == null || fresh.uid != uid) {
        if (profile == null) {
          status = LoadStatus.failure;
          errorMessage = 'Не вдалося завантажити профіль. Спробуйте ще раз.';
          _notify();
        }
        return;
      }
      profile = fresh;
      isOffline = false;
      status = LoadStatus.ready;
      errorMessage = null;
      _notify();
      _syncRemote(fresh);
      await _cache.write(fresh);
      if (!_isCurrent(uid, generation)) return;
    } on AuthFailure catch (error) {
      if (!_isCurrent(uid, generation)) return;
      status = profile == null ? LoadStatus.failure : LoadStatus.ready;
      errorMessage = error.message;
      _notify();
    } catch (_) {
      if (!_isCurrent(uid, generation)) return;
      status = profile == null ? LoadStatus.failure : LoadStatus.ready;
      errorMessage = 'Не вдалося завантажити профіль. Спробуйте ще раз.';
      _notify();
    }
  }

  /// Оновлює HTTPS-фото через AuthRepository та відразу кешує профіль.
  Future<bool> updatePhoto(String httpsUrl) async {
    final String? uid = _uid;
    if (_disposed || uid == null) {
      if (!_disposed) {
        errorMessage = 'Немає активного користувача.';
        _notify();
      }
      return false;
    }
    final int generation = _generation;
    isSaving = true;
    errorMessage = null;
    successMessage = null;
    _notify();
    try {
      await _repository.updatePhotoUrl(httpsUrl);
      if (!_isCurrent(uid, generation)) return false;
      final UserProfile? updated = (_reader() ?? profile)?.copyWith(
        photoUrl: httpsUrl,
      );
      if (updated == null || updated.uid != uid) {
        errorMessage = 'Не вдалося оновити профіль.';
        isSaving = false;
        _notify();
        return false;
      }
      profile = updated;
      isOffline = false;
      _syncRemote(updated);
      await _cache.write(updated);
      if (!_isCurrent(uid, generation)) return false;
      final AnalyticsService? analyticsService = analytics;
      if (analyticsService != null) {
        try {
          await analyticsService.logProfilePhotoUpdated();
        } catch (_) {
          // Помилка телеметрії не скасовує успішне оновлення фото.
        }
        if (!_isCurrent(uid, generation)) return false;
      }
      isSaving = false;
      successMessage = 'Зміни профілю збережено.';
      _notify();
      return true;
    } on AuthFailure catch (error) {
      if (!_isCurrent(uid, generation)) return false;
      errorMessage = error.message;
    } catch (_) {
      if (!_isCurrent(uid, generation)) return false;
      errorMessage = 'Не вдалося оновити фото. Спробуйте ще раз.';
    }
    isSaving = false;
    _notify();
    return false;
  }

  /// ФВ-2: обирає JPG/PNG на пристрої, завантажує у Firebase Storage
  /// (`users/{uid}/profile/`) і зберігає отримане посилання як фото профілю.
  Future<bool> uploadPhotoFromDevice() async {
    final String? uid = _uid;
    final FileStorageRepository? files = storage;
    final FilePickerService? filePicker = picker;
    if (_disposed || uid == null || files == null || filePicker == null) {
      return false;
    }
    final int generation = _generation;
    errorMessage = null;
    successMessage = null;
    final PickedFile? file;
    try {
      file = await filePicker.pick(PickKind.image);
    } on DataFailure catch (error) {
      errorMessage = error.message;
      _notify();
      return false;
    }
    if (file == null || !_isCurrent(uid, generation)) return false;
    final String? previousUrl = profile?.photoUrl;
    isSaving = true;
    uploadProgress = 0;
    _notify();
    final StoredFile stored;
    try {
      stored = await files.upload(
        userId: uid,
        folder: 'profile',
        file: file,
        onProgress: (value) {
          if (!_isCurrent(uid, generation)) return;
          uploadProgress = value;
          _notify();
        },
      );
    } on DataFailure catch (error) {
      if (!_isCurrent(uid, generation)) return false;
      isSaving = false;
      uploadProgress = null;
      errorMessage = error.message;
      _notify();
      return false;
    }
    if (!_isCurrent(uid, generation)) return false;
    uploadProgress = null;
    final bool saved = await updatePhoto(stored.url);
    if (saved && previousUrl != null && previousUrl != stored.url) {
      // Старий аватар зі Storage більше не потрібен; сторонні URL ігноруються.
      unawaited(files.deleteByUrl(previousUrl).catchError((Object _) {}));
    } else if (!saved) {
      unawaited(files.deleteByUrl(stored.url).catchError((Object _) {}));
    }
    return saved;
  }

  /// Дублює профіль у Firestore; збій мережі не впливає на UI.
  void _syncRemote(UserProfile value) {
    final UserProfileRepository? repository = profileRepository;
    if (repository == null) return;
    unawaited(repository.upsert(value).catchError((Object _) {}));
  }

  void clearFeedback() {
    if (_disposed) return;
    errorMessage = null;
    successMessage = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
