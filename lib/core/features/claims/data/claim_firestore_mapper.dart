import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/data_failure.dart';
import '../domain/claim.dart';

/// Перетворення [Claim] ⇄ документ `users/{uid}/claims/{id}`.
///
/// Вкладення (`attachments`) та історія статусів (`history`) зберігаються
/// масивами мап усередині документа: вони завжди читаються разом зі
/// зверненням і змінюються атомарно з ним.
abstract final class ClaimFirestoreMapper {
  static Map<String, dynamic> toFirestore(Claim claim) => {
    'number': claim.number,
    'purchaseId': claim.purchaseId,
    'defectDate': Timestamp.fromDate(claim.defectDate),
    'serialNumber': claim.serialNumber,
    'description': claim.description,
    'status': claim.status.name,
    'createdAt': Timestamp.fromDate(claim.createdAt),
    'updatedAt': Timestamp.fromDate(claim.updatedAt),
    'warrantyVerified': claim.warrantyVerified,
    'attachments': [
      for (final ClaimAttachment item in claim.attachments)
        {
          'fileName': item.fileName,
          'kind': item.kind.name,
          'sizeBytes': item.sizeBytes,
          'url': item.url,
        },
    ],
    'history': [
      for (final ClaimHistoryEntry item in claim.history)
        {
          'title': item.title,
          'at': Timestamp.fromDate(item.at),
          'note': item.note,
          'done': item.done,
        },
    ],
  };

  static Claim fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic>? data = doc.data();
    if (data == null) throw const DataFailure('Запис не знайдено');
    try {
      return Claim(
        id: doc.id,
        number: data['number'] as String,
        purchaseId: data['purchaseId'] as String,
        defectDate: (data['defectDate'] as Timestamp).toDate(),
        serialNumber: data['serialNumber'] as String,
        description: data['description'] as String,
        status: ClaimStatus.values.byName(data['status'] as String),
        createdAt: (data['createdAt'] as Timestamp).toDate(),
        updatedAt: (data['updatedAt'] as Timestamp).toDate(),
        warrantyVerified: data['warrantyVerified'] as bool? ?? false,
        attachments: [
          for (final Object? raw in data['attachments'] as List? ?? const [])
            ClaimAttachment.fromJson(Map<String, dynamic>.from(raw! as Map)),
        ],
        history: [
          for (final Object? raw in data['history'] as List? ?? const [])
            _history(Map<String, dynamic>.from(raw! as Map)),
        ],
      );
    } catch (_) {
      throw const DataFailure('Хмарні дані звернення пошкоджено');
    }
  }

  static ClaimHistoryEntry _history(Map<String, dynamic> map) =>
      ClaimHistoryEntry(
        title: map['title'] as String,
        at: (map['at'] as Timestamp).toDate(),
        note: map['note'] as String,
        done: map['done'] as bool,
      );
}
