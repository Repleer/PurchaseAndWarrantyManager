# Крок 07 — доступ до даних через абстрактні репозиторії

## Створені файли
- `lib/core/data/data_failure.dart` — помилка з українським повідомленням.
- `lib/core/features/purchases/data/purchase_repository.dart`, `in_memory_purchase_repository.dart` — контракт CRUD покупок та реалізація в пам'яті.
- `lib/core/features/claims/data/claim_repository.dart`, `in_memory_claim_repository.dart` — контракт CRUD звернень, `nextNumber` та реалізація в пам'яті.
- `lib/core/features/claims/data/warranty_verification_service.dart` — контракт перевірки гарантії та асинхронна мок-реалізація.
- `test/features/purchases/purchase_repository_test.dart`, `test/features/claims/claim_repository_test.dart`, `warranty_verification_service_test.dart` — тести CRUD, ізоляції, помилок, нумерації та перевірки.

## Змінені файли
- `lib/main.dart` — три інстанси зареєстровано в `MultiProvider` як `PurchaseRepository`, `ClaimRepository` і `WarrantyVerificationService`.

## Ключові рішення
- Під час першого звернення кожен `userId` отримує окрему копію відповідних мок-списків. `fetchAll` повертає незмінний **знімок**, який не змінюється після CRUD.
- Кожна операція чекає налаштовану затримку (400 мс для репозиторіїв і 800 мс для сервісу). `failWhen` перевіряється після затримки та кидає однаковий `DataFailure`; відсутній id під час update/delete має повідомлення «Запис не знайдено».
- `nextNumber` резервує послідовні номери окремо для кожного користувача, враховуючи найбільший номер у записах; повторний виклик не повертає той самий номер.
- `MockWarrantyVerificationService` використовує інʼєкцію `clock` для детермінованих тестів і делегує правила чистій `checkWarranty`.
- У тестах затримки встановлено в `Duration.zero`. Firebase Auth / Analytics / Crashlytics не змінено.

## Відхилення від дизайну
- Немає: UI та навігація цього кроку не змінювалися. Нові провайдери ще не використовуються на екранах до наступних кроків.

## Як перевірити вручну
1. `flutter analyze` — без зауважень; `flutter test` — усі тести проходять.
2. Відкрити `lib/main.dart`: нові реалізації передаються через `Provider<...>.value` саме під абстрактними типами.
3. Тести репозиторіїв показують створення/оновлення/видалення, різні `userId`, незмінність знімків, помилки та збільшення номера; тест сервісу порівнює результат із `checkWarranty` за фіксованим часом.
