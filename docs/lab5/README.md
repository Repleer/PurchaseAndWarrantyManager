# ЛР5 «Робота з локальними даними та керування станом» — покрокові промпти

Промпти для ШІ-агента, який виконає лабораторну в цьому проєкті, і документація до кожного кроку. Кожен файл у `steps/` має однакову структуру:

1. **Промпт для агента** — блок `text`, копіюєте цілком і надсилаєте агенту.
2. **Документація кроку** — що з'явиться в коді, як це працює, як перевірити, що забрати у звіт.

- **Дизайн:** [Figma](https://www.figma.com/design/bLdd1jHtNs2r6t6ZKMcdmQ/Purchase-menagment-system-interface) + скріншоти всіх екранів у [`design/`](design/). Таблиця «екран → node-id → PNG» — у [кроці 00](steps/00_context.md).
- **Звіт-заготовка:** [`Бутько_ПЗ-31_КПП_ЛР5.docx`](Бутько_ПЗ-31_КПП_ЛР5.docx) — жовті позначки `[Вставте …]` під скріншоти, сірі рамки під код.

## Як працювати

1. Надішліть агенту [крок 00](steps/00_context.md) — він вивчить проєкт, дизайн і правила. Якщо в агента підключено Figma MCP, він верстатиме екрани прямо з макета; якщо ні — за PNG з `design/`.
2. Далі по одному кроку: промпт → агент зробив → ви прочитали документацію кроку → перевірили застосунок → `git diff` → (за бажанням) коміт `lab5: step NN`.
3. Після кожного кроку агент пише `docs/lab5/agent_log/step_NN.md`, зокрема розділ «Відхилення від дизайну».
4. Скріншоти робіть **на тих кроках, де вони вказані** (особливо після кроку 06 — екрани до Provider).

## Кроки

| № | Крок | Екрани з макета | Завдання ЛР5 | Що з'являється |
|---|---|---|---|---|
| 00 | [Контекст, дизайн, правила](steps/00_context.md) | усі | — | Агент знає архітектуру і макет |
| 01 | [Моделі даних](steps/01_domain_models.md) | — | 1–2 (підготовка) | `Purchase`, `Claim` (вкладення, історія), форматери, моки з макета |
| 02 | [Покупки та гарантії](steps/02_purchases_list_screen.md) | 03 | 1.1, 2, **2.1** | Таблиця на сліверах, фільтри, сортування |
| 03 | [Деталі та форма покупки](steps/03_purchase_details_and_form.md) | 04, 05 | 1.2, **2.2** | Документи з превʼю/зумом, форма з обчислюваною датою |
| 04 | [Мої звернення, деталі звернення](steps/04_claims_list_and_details.md) | 06, 07 | 1.1, 1.2, 2 | `ListView.separated`, історія звернення |
| 05 | [Подання звернення](steps/05_claim_creation_flow.md) | 08a, 08b, 09, 10, 11 | 1.2 | Вибір покупки, форма, перевірка автентичності гарантії |
| 06 | [Головна, профіль, контрольна точка](steps/06_home_profile_checkpoint.md) | 01, 02 | 1, **5** | Переходи з Головної, `UserProfile`, дерево після завдання 1 |
| 07 | [Репозиторії](steps/07_repositories.md) | — | 3 (підготовка) | Інтерфейси + in-memory, сервіс перевірки гарантії, DI |
| 08 | [PurchasesController](steps/08_purchases_controller.md) | 01, 03–05 | **3.3, 3.4** | `ChangeNotifier`, Lifting State Up, CRUD |
| 09 | [ClaimsController](steps/09_claims_controller.md) | 06–11 | 3.3, 3.4 | Кілька контролерів, локальний провайдер форми, `Selector` |
| 10 | [Профіль і авторизація](steps/10_profile_and_auth_state.md) | 00, 02 | **3.1, 3.2** | `ProfileController`, кеш профілю |
| 11 | [SharedPreferences](steps/11_shared_preferences.md) | — | **4** | Email, фільтри, кеш профілю на пристрої |
| 12 | [JSON-файли (офлайн)](steps/12_file_storage.md) | 05 | **4** | `path_provider`, файлові репозиторії |
| 13 | [Фінальна перевірка](steps/13_final_check.md) | усі | 5 | `report_snippets.md`, `design_deviations.md`, чекліст |

## Архітектура, до якої ми приходимо

```
lib/core/
 ├─ data/                 load_status, data_failure, app_preferences, json_file_store
 └─ features/
     ├─ auth/             (ЛР4) AuthRepository → AuthController → екрани входу; AuthGate (_bindSession)
     ├─ purchases/
     │   ├─ domain/       Purchase, PurchaseQuery
     │   ├─ data/         PurchaseRepository ← InMemory… / LocalFile…, mock data
     │   ├─ application/  PurchasesController
     │   └─ presentation/ PurchasesScreen, PurchaseDetailsScreen, PurchaseFormScreen, widgets/
     ├─ claims/
     │   ├─ domain/       Claim, ClaimQuery, checkWarranty
     │   ├─ data/         ClaimRepository ← InMemory… / LocalFile…, WarrantyVerificationService
     │   ├─ application/  ClaimsController, WarrantyCheckController
     │   └─ presentation/ ClaimsScreen, ClaimDetailsScreen, ClaimPurchasePickerScreen,
     │                    ClaimFormScreen, WarrantyCheckDialog, widgets/
     ├─ profile/          UserProfile, ProfileCache ← SharedPreferences…, ProfileController
     └─ home/             HomeScreen (дані з PurchasesController)

UI ──context.read().дія()──► Controller ──► Repository (інтерфейс) ──► пам'ять / файл / prefs
UI ◄──Consumer / select──── Controller.notifyListeners()
```

**Чому Provider, а не BLoC:** у проєкті з ЛР4 вже є `AuthController extends ChangeNotifier` і `MultiProvider`; масштаб застосунку середній; Provider дає менше boilerplate при тій самій ідеї розділення UI / стану / даних.

## Свідомі відхилення від макета

| Де | Що | Чому |
|---|---|---|
| Таблиці покупок і звернень | Сортування кліком по заголовках колонок | ЛР5 вимагає сортування; окремого контролу в макеті немає |
| Деталі звернення | Кнопки «Змінити» і «Відкликати» | ЛР5: редагування й видалення всіх об'єктів |
| Форма покупки | Кнопка «Скасувати» | У макеті немає виходу без збереження |
| Деталі покупки | Банер без «Відкрито зі сповіщення», без рядка «ФВ-…» | Сповіщень поки немає; «ФВ-…» — анотація вимог у макеті |
| Камера / файли / зум | Імітація вибору файлів і камери; зум через `InteractiveViewer` | Сторонні плагіни на цьому етапі не обов'язкові (методичка) |
| Профіль | Блоки ЛР4 (Google, Crashlytics) під основними картками | Функціонал попередньої ЛР зберігаємо |

## Скріншоти для звіту (нумерація як у docx)

| Рис. | Що | Крок | Макет |
|---|---|---|---|
| 1 | Головна | 06 (або 08 — з даними контролера) | 01 |
| 2 | Покупки та гарантії | 02 | 03 |
| 3 | Покупки — фільтр і сортування | 02 | — |
| 4 | Мої звернення | 04 | 06 |
| 5 | Профіль користувача | 06 | 02 |
| 6 | Деталі покупки | 03 | 04 |
| 7 | Створення покупки (з валідацією) | 03 | 05 |
| 8 | Редагування покупки | 03 | 05 |
| 9 | Деталі звернення | 04 | 07 |
| 10 | Вибір покупки для звернення | 05 | 08b |
| 11 | Заявити про гарантійний випадок | 05 | 09 |
| 12 | Перевірка гарантії — успішна | 05 | 10 |
| 13 | Перевірка гарантії — невдала | 05 | 11 |
| 14 | Редагування звернення | 05 | — |
| 15 | Оновлення фото профілю | 06 | — |
| 16 | Вхід: завантаження / помилка | 10 | 00 |
| 17 | Профіль після збереження змін | 10 | 02 |
| 18 | Стан завантаження списку | 08 | — |
| 19 | Список, завантажений через контролер | 08 | — |
| 20 | Щойно створена покупка | 08 | — |
| 21 | Видалення покупки | 08 | — |
| 22 | Щойно надіслане звернення (тост + історія) | 09 | 07 |
| 23 | Email підставлено після перезапуску | 11 | 00 |
| 24 | Відновлені фільтр і сортування | 11 | — |
| 25 | `purchases.json` + дані після перезапуску | 12 | — |
| 26 | Структура пакетів після завдання 1 | 06 | — |
| 27 | Фінальна структура проєкту | 13 | — |

## Шпаргалка для захисту: контрольні питання → ваш код

| Питання | Де показати |
|---|---|
| 1–6 Типи сховищ, SharedPreferences | Крок 11 (налаштування, кеш) vs крок 12 (файли) — і чому не навпаки |
| 7–10 Ефемерний vs app state | Фільтри на кроці 02 (`setState`) → крок 08 (контролер); результат перевірки гарантії і вкладення форми — ефемерні |
| 11 Lifting State Up | `PurchaseQuery` переїхав з `PurchasesScreen` у `PurchasesController` |
| 12–15 ChangeNotifier, Provider, Consumer | `PurchasesController`, `MultiProvider` у `main.dart`, `Consumer` навколо таблиці |
| 13 Де розміщувати ChangeNotifierProvider | Глобальні контролери в `main.dart` vs `WarrantyCheckController` усередині форми (крок 09) |
| 16–21 BLoC | «Подія» = метод контролера, «стан» = поля + `notifyListeners`; `AuthGate` ≈ `BlocListener` |
| 22–23 Provider vs BLoC vs setState | Таблиця «read / watch / select / Consumer» у кроці 08 |
| 24–25 Repository, DI | Крок 07 + підміна реалізації кількома рядками на кроці 12 |
| 26–29 Авторизація зі станом | `AuthController._run`, `AuthStatus`, `AuthGate` (крок 10) |
| 30–33 ListView / GridView / Slivers | Крок 02 (`CustomScrollView`, `SliverPersistentHeader`, `SliverList`, `SliverFillRemaining`), кроки 04–05 (`ListView.separated`, `ListView.builder`) |
