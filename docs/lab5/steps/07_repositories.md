# Крок 07. Шар даних: абстрактні репозиторії, in-memory реалізації, сервіс перевірки гарантії

> Завдання ЛР5: підготовка до п. 3.3–3.4 (завантаження списків і CRUD). Патерн Repository — контрольне питання 24.
> Результат: інтерфейси `PurchaseRepository`, `ClaimRepository`, `WarrantyVerificationService`, реалізації в пам'яті з імітацією затримки, реєстрація в `main.dart`. UI ще не змінюється.

---

## Промпт для агента

```text
Крок 07. Створи шар доступу до даних. UI не змінюй.

1) lib/core/data/data_failure.dart: class DataFailure implements Exception
   { final String message; } — повідомлення українською для UI.

2) features/purchases/data/purchase_repository.dart
   abstract interface class PurchaseRepository {
     Future<List<Purchase>> fetchAll({required String userId});
     Future<Purchase> create({required String userId, required Purchase purchase});
     Future<Purchase> update({required String userId, required Purchase purchase});
     Future<void> delete({required String userId, required String purchaseId});
   }
   features/purchases/data/in_memory_purchase_repository.dart:
   - Map<String, List<Purchase>> _byUser; для нового userId — копія PurchasesMockData.items.
   - Кожен метод чекає Duration latency (параметр конструктора, за замовчуванням 400 мс).
   - bool Function()? failWhen — якщо повертає true, метод кидає
     DataFailure('Не вдалося завантажити дані. Спробуйте ще раз.').
   - update/delete неіснуючого id → DataFailure('Запис не знайдено').
   - Повертає List.unmodifiable.

3) features/claims/data/claim_repository.dart — той самий набір методів для Claim +
   Future<String> nextNumber({required String userId}) (наступний 'ГВ-2026-0xx').
   in_memory_claim_repository.dart (стартові дані — ClaimsMockData.items).

4) features/claims/data/warranty_verification_service.dart:
   abstract interface class WarrantyVerificationService {
     Future<WarrantyCheckResult> verify({required Purchase purchase,
         required String serialNumber});
   }
   MockWarrantyVerificationService — затримка (за замовчуванням 800 мс) + виклик чистої
   функції checkWarranty(..., now: clock()) з кроку 05. Коментар: «у реальному застосунку
   тут був би запит до реєстру виробника».

5) main.dart: створи інстанси й додай у MultiProvider ПІД АБСТРАКЦІЯМИ:
     Provider<PurchaseRepository>.value(...), Provider<ClaimRepository>.value(...),
     Provider<WarrantyVerificationService>.value(...).

6) Тести (latency: Duration.zero): fetchAll повертає моки; create/update/delete змінюють
   наступний fetchAll; дані різних userId ізольовані; failWhen → DataFailure;
   nextNumber зростає; MockWarrantyVerificationService повертає той самий результат,
   що checkWarranty.

flutter analyze, flutter test, docs/lab5/agent_log/step_07.md.
```

---

## Документація кроку

### Навіщо репозиторій
```
UI  →  Controller (ChangeNotifier)  →  PurchaseRepository (інтерфейс)
                                            ├─ InMemoryPurchaseRepository   (крок 07)
                                            └─ LocalFilePurchaseRepository  (крок 12)
```
Контролер знає лише **інтерфейс**. На кроці 12 реалізація в пам'яті зміниться на збереження у файл — **одним рядком у `main.dart`**, без змін у контролерах і екранах. Це головна перевага інтерфейсу репозиторію (контрольне питання 24), як у методичці `AuthRepository` має `MockAuthRepository` і реальну реалізацію.

### Як працює in-memory реалізація
- `Map<userId, List<Purchase>>` — у кожного користувача Firebase свій набір даних.
- `await Future.delayed(latency)` — штучна «мережа», щоб у UI був видимий стан завантаження (його треба показати у звіті).
- `failWhen` — «перемикач помилки»: стан помилки в UI можна показати без вимкнення інтернету.
- `List.unmodifiable` — список не змінять в обхід методів репозиторію.

### Сервіс перевірки гарантії
`WarrantyVerificationService` — теж інтерфейс. Мок викликає чисту функцію `checkWarranty` з кроку 05 із затримкою 0,8 с. На кроці 09 діалог перевірки покаже індикатор, поки «йде запит», — так, як це виглядатиме з реальним API.

### Dependency Injection через Provider
```dart
Provider<PurchaseRepository>.value(value: purchaseRepository)
```
Звичайний `Provider` (не `ChangeNotifierProvider`), бо репозиторій нічого не сповіщає — це сервіс. Аналог `RepositoryProvider` з BLoC (контрольне питання 25). Тип — **абстракція**, тож при заміні реалізації нічого більше не змінюється.

### Як перевірити
```bash
flutter test test/features
```
Застосунок виглядає так само, як після кроку 06 — це нормально.

### Що піде у звіт
- **Розділ 3.3** — код інтерфейсу `PurchaseRepository`.
