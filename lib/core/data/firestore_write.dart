import 'dart:async';

/// Час очікування підтвердження запису від сервера.
const Duration firestoreAckTimeout = Duration(seconds: 6);

/// Чекає на підтвердження запису Firestore, але не блокує UI в офлайні.
///
/// Firestore одразу кладе зміну в локальний кеш і повертає Future лише після
/// підтвердження сервером. Без мережі цей Future не завершується, тому після
/// [timeout] вважаємо запис поставленим у чергу: SDK синхронізує його сам,
/// щойно з'явиться зʼєднання. Помилки сервера (наприклад, порушення Rules)
/// до спливання тайм-ауту прокидаються далі як звичайні винятки.
Future<void> awaitFirestoreWrite(
  Future<void> write, {
  Duration timeout = firestoreAckTimeout,
}) async {
  try {
    await write.timeout(timeout);
  } on TimeoutException {
    // Офлайн: зміна вже є в локальному кеші й чекає на синхронізацію.
    unawaited(write.catchError((Object _) {}));
  }
}
