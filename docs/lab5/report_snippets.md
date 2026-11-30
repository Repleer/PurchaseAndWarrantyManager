# Фрагменти коду для звіту ЛР5

Рядки наведені для поточної версії файлів **після кроку 13** (нумерація `nl -ba`). Перед копіюванням у звіт не змінюйте ці файли або перевірте номери ще раз.

| Розділ звіту | Що вставити | Файл | Рядки |
|---|---|---|---|
| 2.1 | `PurchasesScreen.build`: `CustomScrollView`, шапка/фільтри, `Consumer` навколо сліверів, `DecoratedSliver`, закріплена шапка, `SliverList.separated` | `lib/core/features/purchases/presentation/purchases_screen.dart` | 94–239 |
| 2.1 | Чиста `applyPurchaseQuery`: пошук, категорія, статус і три поля сортування | `lib/core/features/purchases/domain/purchase_query.dart` | 41–66 |
| 2.2 | `PurchaseDetailsScreen.build`: пошук за ID, банер, звернення, дані та документи | `lib/core/features/purchases/presentation/purchase_details_screen.dart` | 98–270 |
| 2.2 | `PurchaseFormScreen`: валідація, побудова покупки та дві картки | `lib/core/features/purchases/presentation/purchase_form_screen.dart` | 122–188 |
| 2.2 | `AppRouter.onGenerateRoute`: типізовані аргументи створення/редагування і маршрути деталей | `lib/core/routes/app_router.dart` | 22–83 |
| 3.0 | Дерево залежностей `MultiProvider` під абстракціями | `lib/main.dart` | 78–116 |
| 3.0 | `_bindSession(uid)` і перемикання маршруту після події авторизації | `lib/core/features/auth/presentation/auth_gate.dart` | 26–52 |
| 3.1 | `AuthController.signIn`: виклик репозиторію, збереження email після успіху й Analytics | `lib/core/features/auth/application/auth_controller.dart` | 44–57 |
| 3.1 | `AuthController._run`: loading / success / AuthFailure, безпечне сповіщення та `dispose` | `lib/core/features/auth/application/auth_controller.dart` | 113–141 |
| 3.1 | `LoginScreen`: дія через `read`, помилка й стан кнопки через `select` | `lib/core/features/auth/presentation/login_screen.dart` | 42–63, 85–142 |
| 3.2 | `ProfileController.load`: кеш → онлайн-профіль | `lib/core/features/profile/application/profile_controller.dart` | 79–130 |
| 3.2 | `ProfileController.updatePhoto`: Firebase Auth, кеш, Analytics, повідомлення | `lib/core/features/profile/application/profile_controller.dart` | 133–186 |
| 3.2 | `Consumer<ProfileController>` тільки навколо лівої картки | `lib/core/features/profile/presentation/profile_screen.dart` | 118–177 |
| 3.3 | Контракт репозиторію для DI | `lib/core/features/purchases/data/purchase_repository.dart` | 4–12 |
| 3.3 | `PurchasesController.bindUser` і `load` зі станами та обробкою помилок | `lib/core/features/purchases/application/purchases_controller.dart` | 75–134 |
| 3.3 | `Consumer<PurchasesController>` тільки навколо станів/сліверів таблиці | `lib/core/features/purchases/presentation/purchases_screen.dart` | 135–234 |
| 3.4 | `PurchasesController.add/update/remove`: новий список та оптимістичний відкат | `lib/core/features/purchases/application/purchases_controller.dart` | 219–319 |
| 3.4 | Підтвердження видалення покупки та пов'язаних звернень із таблиці | `lib/core/features/purchases/presentation/purchases_screen.dart` | 31–91 |
| 3.4 | Форма покупки викликає `controller.add/update` і блокує кнопку при `isSaving` | `lib/core/features/purchases/presentation/purchase_form_screen.dart` | 122–156, 317–344 |
| 3.4 | `ClaimsController.submit`: `nextNumber`, `create`, стан збереження | `lib/core/features/claims/application/claims_controller.dart` | 219–252 |
| 3.4 | `WarrantyCheckController`: `idle / checking / done`, `run/reset`, захист після `dispose` | `lib/core/features/claims/application/warranty_check_controller.dart` | 5–55 |
| 3.4 | Локальний `ChangeNotifierProvider` на рівні форми звернення | `lib/core/features/claims/presentation/claim_form_screen.dart` | 17–31 |
| 4.1 | `AppPreferences`: приватні ключі, JSON-фільтри, email, кеш профілю й `clearUser` | `lib/core/data/app_preferences.dart` | 6–99 |
| 4.1 | `SharedPreferencesProfileCache`: безпечний JSON round-trip | `lib/core/features/profile/data/shared_preferences_profile_cache.dart` | 8–33 |
| 4.1 | Відновлення/збереження фільтрів покупок за UID | `lib/core/features/purchases/application/purchases_controller.dart` | 171–217 |
| 4.1 | Статус і напрям дати звернень у налаштуваннях | `lib/core/features/claims/application/claims_controller.dart` | 166–216 |
| 4.2 | `JsonFileStore.writeList`: `JsonEncoder.withIndent`, `.tmp` → `rename` | `lib/core/data/json_file_store.dart` | 65–81 |
| 4.2 | Файловий `LocalFilePurchaseRepository`: початкові моки й персистентний CRUD | `lib/core/features/purchases/data/local_file_purchase_repository.dart` | 10–122 |
| 4.2 | Підміна реалізацій сховища в DI без зміни контролерів | `lib/main.dart` | 64–76, 78–107 |
