import 'package:firebase_core/firebase_core.dart';

import 'data_failure.dart';

/// Перетворює [FirebaseException] (Firestore / Storage) на [DataFailure]
/// з українським повідомленням, щоб UI не залежав від Firebase SDK.
DataFailure firebaseDataFailure(FirebaseException error) =>
    DataFailure(switch (error.code) {
      'permission-denied' ||
      'unauthorized' => 'Недостатньо прав для доступу до даних.',
      'not-found' || 'object-not-found' => 'Запис не знайдено',
      'unavailable' => 'Сервер недоступний. Зміни буде синхронізовано пізніше.',
      'unauthenticated' => 'Сеанс завершився. Увійдіть знову.',
      'canceled' => 'Операцію скасовано.',
      'quota-exceeded' => 'Перевищено квоту сховища.',
      'retry-limit-exceeded' => 'Не вдалося завантажити файл: немає зʼєднання.',
      _ => 'Помилка хмарного сервісу (${error.code}).',
    });
