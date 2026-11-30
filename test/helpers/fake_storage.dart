import 'dart:typed_data';

import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/data/file_picker_service.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/data/file_storage_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/domain/picked_file.dart';
import 'package:warranty_and_purchase_manager/core/theme/theme_controller.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/domain/stored_file.dart';

/// Сховище в пам'яті замість Firebase Storage.
class FakeFileStorageRepository implements FileStorageRepository {
  final Map<String, StoredFile> files = {};
  final List<String> deleted = [];
  Object? uploadError;

  @override
  Future<StoredFile> upload({
    required String userId,
    required String folder,
    required PickedFile file,
    void Function(double progress)? onProgress,
  }) async {
    final Object? error = uploadError;
    if (error != null) throw error;
    onProgress?.call(0.5);
    onProgress?.call(1);
    final String path = 'users/$userId/$folder/${file.name}';
    final StoredFile stored = StoredFile(
      url: 'https://storage.test/$path',
      storagePath: path,
      fileName: file.name,
      sizeBytes: file.sizeBytes,
      contentType: file.contentType,
    );
    files[stored.url] = stored;
    return stored;
  }

  @override
  Future<void> deleteByUrl(String url) async {
    deleted.add(url);
    files.remove(url);
  }
}

/// Вибір файлу без нативного діалогу: повертає підготовлений файл.
class FakeFilePickerService implements FilePickerService {
  FakeFilePickerService([this.next]);

  PickedFile? next;

  @override
  Future<PickedFile?> pick(PickKind kind) async => next;
  @override
  Future<PickedFile?> pickFromCamera(PickKind kind) async => next;
}

PickedFile fakePickedFile(String name, {int size = 16}) =>
    PickedFile(name: name, bytes: Uint8List(size));

/// Провайдери Storage для widget-тестів, які відкривають форми.
List<SingleChildWidget> fakeStorageProviders({
  FileStorageRepository? storage,
  FilePickerService? picker,
}) => [
  Provider<FileStorageRepository>.value(
    value: storage ?? FakeFileStorageRepository(),
  ),
  Provider<FilePickerService>.value(value: picker ?? FakeFilePickerService()),
  ChangeNotifierProvider<ThemeController>(
    create: (_) => ThemeController(null),
  ),
];
