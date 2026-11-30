import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart' hide PickedFile;
import 'dart:typed_data';

import '../../../data/data_failure.dart';
import '../domain/picked_file.dart';

/// Вибір файлу з пристрою (галерея / файлова система).
abstract interface class FilePickerService {
  /// Повертає null, якщо користувач скасував вибір.
  Future<PickedFile?> pick(PickKind kind);
  Future<PickedFile?> pickFromCamera(PickKind kind);
}

/// Реалізація на пакеті `file_picker` (Android, iOS, macOS, Windows, Web).
class PlatformFilePickerService implements FilePickerService {
  const PlatformFilePickerService();

  @override
  Future<PickedFile?> pick(PickKind kind) async {
    final PlatformFile? file = await FilePicker.pickFile(
      dialogTitle: 'Оберіть файл',
      type: FileType.custom,
      allowedExtensions: kind.extensions,
    );
    if (file == null) return null;
    final PickedFile picked = PickedFile(
      name: file.name,
      bytes: await file.readAsBytes(),
    );
    if (!kind.extensions.contains(picked.extension)) {
      throw DataFailure(
        'Непідтримуваний формат. Дозволено: '
        '${kind.extensions.map((e) => e.toUpperCase()).join(', ')}.',
      );
    }
    if (picked.sizeBytes > kind.maxBytes) {
      throw DataFailure(
        'Файл завеликий (максимум ${kind.maxBytes ~/ (1024 * 1024)} МБ).',
      );
    }
    return picked;
  }

  @override
  Future<PickedFile?> pickFromCamera(PickKind kind) async {
    final XFile? photo = await ImagePicker().pickImage(
      source: ImageSource.camera,
      imageQuality: 92,
    );
    if (photo == null) return null;
    final Uint8List bytes = await photo.readAsBytes();
    final PickedFile picked = PickedFile(name: photo.name, bytes: bytes);
    if (!kind.extensions.contains(picked.extension)) {
      throw DataFailure(
        'Непідтримуваний формат. Дозволено: '
        '${kind.extensions.map((e) => e.toUpperCase()).join(', ')}.',
      );
    }
    if (picked.sizeBytes > kind.maxBytes) {
      throw DataFailure(
        'Файл завеликий (максимум ${kind.maxBytes ~/ (1024 * 1024)} МБ).',
      );
    }
    return picked;
  }
}
