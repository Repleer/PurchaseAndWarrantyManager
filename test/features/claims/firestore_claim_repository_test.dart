import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warranty_and_purchase_manager/core/features/claims/data/claims_mock_data.dart';
import 'package:warranty_and_purchase_manager/core/features/claims/data/firestore_claim_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/claims/domain/claim.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  Claim sample(String id, String number) => Claim(
    id: id,
    number: number,
    purchaseId: 'p1',
    defectDate: DateTime(2026, 10, 1),
    serialNumber: 'SN-1',
    description: 'Не вмикається',
    status: ClaimStatus.underReview,
    createdAt: DateTime(2026, 10, 2, 12),
    updatedAt: DateTime(2026, 10, 2, 12),
    warrantyVerified: true,
    attachments: const [
      ClaimAttachment(
        fileName: 'дефект.jpg',
        kind: AttachmentKind.image,
        sizeBytes: 1024,
        url: 'https://storage.test/users/u1/claims/c1/дефект.jpg',
      ),
    ],
    history: [
      ClaimHistoryEntry(
        title: 'Створено',
        at: DateTime(2026, 10, 2, 12),
        note: 'Звернення успішно надіслано.',
        done: true,
      ),
    ],
  );

  test('звернення з вкладеннями та історією зберігається без втрат', () async {
    final repo = FirestoreClaimRepository(db);
    await repo.create(userId: 'u1', claim: sample('c1', 'ГВ-2026-001'));
    final Claim loaded = (await repo.fetchAll(userId: 'u1')).single;
    expect(loaded, sample('c1', 'ГВ-2026-001'));
  });

  test('номер видається транзакцією і зростає', () async {
    final repo = FirestoreClaimRepository(
      db,
      clock: () => DateTime(2026, 11, 29),
    );
    expect(await repo.nextNumber(userId: 'u1'), 'ГВ-2026-001');
    expect(await repo.nextNumber(userId: 'u1'), 'ГВ-2026-002');
    final counter = await db.doc('users/u1/meta/counters').get();
    expect(counter.data()!['claimSeq'], 2);
  });

  test('номер продовжує нумерацію перенесених звернень', () async {
    final repo = FirestoreClaimRepository(
      db,
      initialData: (_) async => ClaimsMockData.items,
      clock: () => DateTime(2026, 11, 29),
    );
    await repo.fetchAll(userId: 'u1');
    expect(await repo.nextNumber(userId: 'u1'), 'ГВ-2026-011');
  });
}
