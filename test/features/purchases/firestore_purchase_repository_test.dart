import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warranty_and_purchase_manager/core/data/data_failure.dart';
import 'package:warranty_and_purchase_manager/core/features/purchases/data/firestore_purchase_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/purchases/data/purchases_mock_data.dart';
import 'package:warranty_and_purchase_manager/core/features/purchases/domain/purchase.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  Purchase sample(String id) => Purchase(
    id: id,
    productName: 'Пилосос',
    store: 'Фокстрот',
    category: PurchaseCategory.appliances,
    purchaseDate: DateTime(2026, 3, 5),
    price: 7999.5,
    warrantyMonths: 24,
    receiptFileName: 'чек.pdf',
    receiptUrl: 'https://storage.test/users/u1/purchases/$id/чек.pdf',
  );

  test('CRUD зберігає документ у users/{uid}/purchases', () async {
    final repo = FirestorePurchaseRepository(db);
    await repo.create(userId: 'u1', purchase: sample('p1'));

    final doc = await db.doc('users/u1/purchases/p1').get();
    expect(doc.data()!['productName'], 'Пилосос');
    expect(doc.data()!['purchaseDate'], isA<Timestamp>());
    expect(
      (doc.data()!['warrantyUntil'] as Timestamp).toDate(),
      DateTime(2028, 3, 5),
    );

    final List<Purchase> all = await repo.fetchAll(userId: 'u1');
    expect(all.single, sample('p1'));

    await repo.update(
      userId: 'u1',
      purchase: sample('p1').copyWith(price: 100),
    );
    expect((await repo.fetchAll(userId: 'u1')).single.price, 100);

    await repo.delete(userId: 'u1', purchaseId: 'p1');
    expect(await repo.fetchAll(userId: 'u1'), isEmpty);
  });

  test('дані різних користувачів ізольовані', () async {
    final repo = FirestorePurchaseRepository(db);
    await repo.create(userId: 'u1', purchase: sample('p1'));
    expect(await repo.fetchAll(userId: 'u2'), isEmpty);
  });

  test('оновлення неіснуючого запису дає DataFailure', () async {
    final repo = FirestorePurchaseRepository(db);
    expect(
      () => repo.update(userId: 'u1', purchase: sample('missing')),
      throwsA(isA<DataFailure>()),
    );
  });

  test('локальні дані переносяться в хмару лише один раз', () async {
    int calls = 0;
    final repo = FirestorePurchaseRepository(
      db,
      initialData: (_) async {
        calls++;
        return PurchasesMockData.items;
      },
    );
    final first = await repo.fetchAll(userId: 'u1');
    expect(first.length, PurchasesMockData.items.length);

    for (final Purchase item in first) {
      await repo.delete(userId: 'u1', purchaseId: item.id);
    }
    expect(await repo.fetchAll(userId: 'u1'), isEmpty);
    expect(calls, 1);
  });
}
