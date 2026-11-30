import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/data_failure.dart';
import '../domain/purchase.dart';

/// Перетворення [Purchase] ⇄ документ `users/{uid}/purchases/{id}`.
///
/// Доменна модель не залежить від Firestore: дати зберігаються як
/// [Timestamp], а обчислювана дата завершення гарантії записується окремим
/// полем, щоб її можна було використовувати в запитах і правилах.
abstract final class PurchaseFirestoreMapper {
  static Map<String, dynamic> toFirestore(Purchase purchase) => {
    'productName': purchase.productName,
    'store': purchase.store,
    'category': purchase.category.name,
    'purchaseDate': Timestamp.fromDate(purchase.purchaseDate),
    'price': purchase.price,
    'warrantyMonths': purchase.warrantyMonths,
    'warrantyUntil': Timestamp.fromDate(purchase.warrantyUntil),
    'notes': purchase.notes,
    'serialNumber': purchase.serialNumber,
    'receiptFileName': purchase.receiptFileName,
    'receiptUrl': purchase.receiptUrl,
    'warrantyFileName': purchase.warrantyFileName,
    'warrantyUrl': purchase.warrantyUrl,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  static Purchase fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic>? data = doc.data();
    if (data == null) throw const DataFailure('Запис не знайдено');
    try {
      return Purchase(
        id: doc.id,
        productName: data['productName'] as String,
        store: data['store'] as String,
        category: _category(data['category'] as String?),
        purchaseDate: (data['purchaseDate'] as Timestamp).toDate(),
        price: (data['price'] as num).toDouble(),
        warrantyMonths: (data['warrantyMonths'] as num).toInt(),
        notes: data['notes'] as String?,
        serialNumber: data['serialNumber'] as String?,
        receiptFileName: data['receiptFileName'] as String?,
        receiptUrl: data['receiptUrl'] as String?,
        warrantyFileName: data['warrantyFileName'] as String?,
        warrantyUrl: data['warrantyUrl'] as String?,
      );
    } catch (_) {
      throw const DataFailure('Хмарні дані покупки пошкоджено');
    }
  }

  static PurchaseCategory _category(String? name) {
    for (final PurchaseCategory value in PurchaseCategory.values) {
      if (value.name == name) return value;
    }
    return PurchaseCategory.other;
  }
}
