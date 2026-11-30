import 'package:flutter_test/flutter_test.dart';
import 'package:warranty_and_purchase_manager/core/data/data_failure.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/application/file_upload_controller.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/domain/picked_file.dart';

import '../../helpers/fake_storage.dart';

void main() {
  test('успішне завантаження проходить InProgress → Success', () async {
    final storage = FakeFileStorageRepository();
    final controller = FileUploadController(
      storage,
      FakeFilePickerService(fakePickedFile('чек.pdf')),
    );
    final List<UploadState> states = [];
    controller.addListener(() => states.add(controller.stateOf('receipt')));

    final stored = await controller.pickAndUpload(
      slot: 'receipt',
      userId: 'u1',
      folder: 'purchases/p1',
      kind: PickKind.document,
    );

    expect(stored!.url, 'https://storage.test/users/u1/purchases/p1/чек.pdf');
    expect(stored.contentType, 'application/pdf');
    expect(states.first, isA<UploadInProgress>());
    expect(states.last, isA<UploadSuccess>());
    expect(controller.isBusy, isFalse);
  });

  test('скасований вибір файлу не змінює стан', () async {
    final controller = FileUploadController(
      FakeFileStorageRepository(),
      FakeFilePickerService(),
    );
    final stored = await controller.pickAndUpload(
      slot: 's',
      userId: 'u1',
      folder: 'profile',
      kind: PickKind.image,
    );
    expect(stored, isNull);
    expect(controller.stateOf('s'), isA<UploadIdle>());
  });

  test('помилка сховища переводить слот у UploadFailure', () async {
    final storage = FakeFileStorageRepository()
      ..uploadError = const DataFailure(
        'Недостатньо прав для доступу до даних.',
      );
    final controller = FileUploadController(
      storage,
      FakeFilePickerService(fakePickedFile('a.jpg')),
    );
    await controller.pickAndUpload(
      slot: 's',
      userId: 'u1',
      folder: 'claims/c1',
      kind: PickKind.media,
    );
    final state = controller.stateOf('s');
    expect(state, isA<UploadFailure>());
    expect(
      (state as UploadFailure).message,
      'Недостатньо прав для доступу до даних.',
    );
  });

  test('discard видаляє файл зі сховища', () async {
    final storage = FakeFileStorageRepository();
    final controller = FileUploadController(storage, FakeFilePickerService());
    await controller.discard('https://storage.test/x');
    expect(storage.deleted, ['https://storage.test/x']);
  });

  test('MIME-типи для Storage Rules', () {
    expect(fakePickedFile('A.JPG').contentType, 'image/jpeg');
    expect(fakePickedFile('v.mov').contentType, 'video/quicktime');
    expect(fakePickedFile('v.mp4').isVideo, isTrue);
  });
}
