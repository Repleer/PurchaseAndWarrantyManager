import 'package:flutter/foundation.dart';

import '../../../data/data_failure.dart';
import '../data/file_picker_service.dart';
import '../data/file_storage_repository.dart';
import '../domain/picked_file.dart';
import '../domain/stored_file.dart';

/// Стан завантаження одного «слота» (чек, гарантія, вкладення, аватар).
///
/// Ієрархія станів повторює ідею BLoC (Idle → InProgress → Success/Failure),
/// але керується через [ChangeNotifier], обраний у ЛР5.
sealed class UploadState {
  const UploadState();
}

final class UploadIdle extends UploadState {
  const UploadIdle();
}

final class UploadInProgress extends UploadState {
  const UploadInProgress({required this.fileName, required this.progress});

  final String fileName;

  /// Від 0 до 1.
  final double progress;
}

final class UploadSuccess extends UploadState {
  const UploadSuccess(this.file);

  final StoredFile file;
}

final class UploadFailure extends UploadState {
  const UploadFailure(this.message);

  final String message;
}

/// Менеджер стану завантаження файлів у хмарне сховище.
///
/// UI викликає [pickAndUpload], а контролер: відкриває вибір файлу →
/// завантажує його через [FileStorageRepository] → повідомляє прогрес →
/// повертає [StoredFile] з посиланням. Кілька слотів працюють незалежно.
class FileUploadController extends ChangeNotifier {
  FileUploadController(this._storage, this._picker);

  final FileStorageRepository _storage;
  final FilePickerService _picker;
  final Map<String, UploadState> _states = {};
  bool _disposed = false;

  UploadState stateOf(String slot) => _states[slot] ?? const UploadIdle();

  bool get isBusy => _states.values.any((state) => state is UploadInProgress);

  void _set(String slot, UploadState state) {
    if (_disposed) return;
    _states[slot] = state;
    notifyListeners();
  }

  /// Обирає файл і завантажує його. null — скасовано або помилка.
  Future<StoredFile?> pickAndUpload({
    required String slot,
    required String userId,
    required String folder,
    required PickKind kind,
  }) async {
    if (stateOf(slot) is UploadInProgress) return null;
    final PickedFile? file;
    try {
      file = await _picker.pick(kind);
    } on DataFailure catch (error) {
      _set(slot, UploadFailure(error.message));
      return null;
    } catch (_) {
      _set(slot, const UploadFailure('Не вдалося відкрити файл.'));
      return null;
    }
    if (file == null) return null;
    return upload(slot: slot, userId: userId, folder: folder, file: file);
  }

  /// Завантажує вже обраний файл.
  Future<StoredFile?> upload({
    required String slot,
    required String userId,
    required String folder,
    required PickedFile file,
  }) async {
    _set(slot, UploadInProgress(fileName: file.name, progress: 0));
    try {
      final StoredFile stored = await _storage.upload(
        userId: userId,
        folder: folder,
        file: file,
        onProgress: (value) =>
            _set(slot, UploadInProgress(fileName: file.name, progress: value)),
      );
      _set(slot, UploadSuccess(stored));
      return stored;
    } on DataFailure catch (error) {
      _set(slot, UploadFailure(error.message));
    } catch (_) {
      _set(
        slot,
        const UploadFailure('Не вдалося завантажити файл. Спробуйте ще раз.'),
      );
    }
    return null;
  }

  Future<StoredFile?> cameraAndUpload({
    required String slot,
    required String userId,
    required String folder,
    required PickKind kind,
  }) async {
    if (stateOf(slot) is UploadInProgress) return null;
    final PickedFile? file;
    try {
      file = await _picker.pickFromCamera(kind);
    } on DataFailure catch (error) {
      _set(slot, UploadFailure(error.message));
      return null;
    } catch (_) {
      _set(slot, const UploadFailure('Камера недоступна або доступ заборонено.'));
      return null;
    }
    if (file == null) return null;
    return upload(slot: slot, userId: userId, folder: folder, file: file);
  }

  /// Видаляє файл, який більше не потрібен (заміна, скасування форми).
  Future<void> discard(String url) async {
    try {
      await _storage.deleteByUrl(url);
    } catch (_) {
      // Прибирання «сиріт» не повинно ламати сценарій користувача.
    }
  }

  void resetSlot(String slot) {
    if (_states.remove(slot) != null && !_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
