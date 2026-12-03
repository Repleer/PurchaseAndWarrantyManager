import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:warranty_and_purchase_manager/core/data/data_failure.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/data/supabase_file_storage_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/domain/picked_file.dart';

void main() {
  group('SupabaseFileStorageRepository', () {
    test('reports missing Supabase configuration on upload', () async {
      final repository = SupabaseFileStorageRepository(
        supabaseUrl: '',
        supabaseAnonKey: '',
      );

      await expectLater(
        repository.upload(
          userId: 'user-1',
          folder: 'claims/claim-1',
          file: PickedFile(name: 'photo.jpg', bytes: Uint8List(1)),
        ),
        throwsA(
          isA<DataFailure>().having(
            (failure) => failure.message,
            'message',
            contains('SUPABASE_URL'),
          ),
        ),
      );
    });

    test('rejects invalid object folders before requesting Supabase', () async {
      final repository = SupabaseFileStorageRepository(
        supabaseUrl: '',
        supabaseAnonKey: '',
      );

      await expectLater(
        repository.upload(
          userId: 'user-1',
          folder: '../other-user',
          file: PickedFile(name: 'photo.jpg', bytes: Uint8List(1)),
        ),
        throwsA(
          isA<DataFailure>().having(
            (failure) => failure.message,
            'message',
            contains('шлях'),
          ),
        ),
      );
    });

    test(
      'does not delete URLs outside the configured Supabase bucket',
      () async {
        final repository = SupabaseFileStorageRepository(
          supabaseUrl: 'https://project.supabase.co',
          supabaseAnonKey: 'public-key',
        );

        await expectLater(
          repository.deleteByUrl('https://example.com/receipt.pdf'),
          completes,
        );
      },
    );
  });
}
