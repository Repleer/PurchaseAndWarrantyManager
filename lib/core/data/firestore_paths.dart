/// Єдине місце, де описано структуру колекцій Cloud Firestore (ЛР6).
///
/// ```
/// users/{uid}                         профіль користувача
/// users/{uid}/purchases/{purchaseId}  покупки та гарантії
/// users/{uid}/claims/{claimId}        гарантійні звернення
/// users/{uid}/notifications/{id}      нагадування про гарантії
/// users/{uid}/meta/{docId}            службові дані (лічильник, міграція)
/// categories/{categoryId}             загальний довідник категорій
/// ```
abstract final class FirestorePaths {
  static const String users = 'users';
  static const String purchases = 'purchases';
  static const String claims = 'claims';
  static const String notifications = 'notifications';
  static const String meta = 'meta';
  static const String categories = 'categories';

  /// Документ лічильника номерів звернень.
  static const String countersDoc = 'counters';

  /// Документ із прапорцями одноразового перенесення локальних даних.
  static const String migrationDoc = 'migration';
}
