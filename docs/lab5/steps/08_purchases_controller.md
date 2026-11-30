# Крок 08. Керування станом покупок через Provider (`PurchasesController`)

> Завдання ЛР5: **п. 3.3** (завантаження спискових даних) і **п. 3.4** (створення, редагування, видалення) для покупок.
> Результат: екрани покупок і головна працюють через `ChangeNotifier`; фільтри «піднято» з екрана в контролер; CRUD реально змінює дані.

---

## Промпт для агента

```text
Крок 08. Створи PurchasesController і переведи на нього екрани покупок і головний екран.
Верстку з кроків 02–03 і 06 не змінюй — лише джерело даних і обробники.

1) lib/core/data/load_status.dart: enum LoadStatus { initial, loading, ready, failure }.

2) features/purchases/application/purchases_controller.dart
   class PurchasesController extends ChangeNotifier;
   конструктор (PurchaseRepository repo, {DateTime Function()? clock}).
   Стан: String? _userId; LoadStatus status; List<Purchase> _items;
     PurchaseQuery draftQuery, appliedQuery (як у кроці 02 — «чернетка → Фільтрувати»);
     bool isSaving; String? errorMessage.
   Геттери: items, visibleItems (applyPurchaseQuery(_items, appliedQuery, clock())),
     isLoading, Purchase? byId(String id), expiringSoon (expiringSoon, за daysLeft, до 3 шт.
     — для Головної), recent (за purchaseDate desc, до 3 шт. — «Останні чеки»).
   Методи:
     bindUser(String? userId) — null → reset(); інакше, якщо змінився, — load().
     load() — loading → fetchAll → ready / failure + errorMessage (notify на кожному кроці).
     updateDraft(PurchaseQuery Function(PurchaseQuery) change), applyFilters(),
       resetFilters(), toggleSort(PurchaseSortField) — сортування застосовується одразу.
     Future<bool> add(Purchase), update(Purchase) — isSaving=true → репозиторій →
       НОВИЙ список → isSaving=false → notify → true/false.
     Future<bool> remove(String id) — оптимістично: прибрати й notify; при DataFailure
       повернути на те саме місце, errorMessage, notify, false.
     clearError(). Захист від notifyListeners() після dispose.

3) main.dart: ChangeNotifierProvider<PurchasesController>(
     create: (ctx) => PurchasesController(ctx.read<PurchaseRepository>())).
   AuthGate: коли uid змінився — приватний метод _bindSession(uid) викликає
   context.read<PurchasesController>().bindUser(uid). Вихід → bindUser(null).

4) PurchasesScreen → StatelessWidget (поле пошуку з TextEditingController винеси в
   маленький StatefulWidget у картці фільтрів):
   - фільтри читають draftQuery через context.select, змінюють через updateDraft;
     «Фільтрувати» → applyFilters(); клік по колонці → toggleSort;
   - Consumer<PurchasesController> — ЛИШЕ навколо сліверів таблиці, не всього екрана;
   - стани: loading → SliverFillRemaining з CircularProgressIndicator; failure →
     FeedbackBanner з errorMessage і кнопкою «Спробувати ще раз» (load()); порожньо →
     порожній стан з кроку 02;
   - «Створити запис» → форма → якщо Purchase → (див. п. 6); видалення з рядка →
     AlertDialog → controller.remove → SnackBar «Покупку видалено» / помилка.

5) PurchaseDetailsScreen: покупка = context.select<PurchasesController, Purchase?>(
   (c) => c.byId(id)). «Видалити» → діалог → remove → pop + SnackBar. Якщо після
   видалення покупки вже немає — екран не падає (pop).

6) PurchaseFormScreen сама зберігає дані: «Зберегти» → validate →
   context.read<PurchasesController>().add/update → кнопка показує індикатор і блокується
   (context.select isSaving) → pop лише при успіху; помилка → FeedbackBanner у формі.
   Екран-викликач показує SnackBar «Покупку додано» / «Зміни збережено».

7) HomeScreen: «Гарантії, що закінчуються незабаром» — controller.expiringSoon;
   «Останні чеки» — controller.recent; переходи — за purchase.id. Віджети карток адаптуй
   під Purchase. HomeMockData видали, якщо більше ніде не використовується.

8) Тести purchases_controller_test.dart (InMemory з latency zero, фіксований clock):
   load → ready; failWhen → failure; add/update/remove; rollback remove; applyFilters
   змінює visibleItems, а updateDraft без apply — ні; toggleSort; bindUser(null) очищає.

flutter analyze, flutter test, docs/lab5/agent_log/step_08.md.
```

---

## Документація кроку

### Цикл даних
```
 ┌──────────── UI (PurchaseFormScreen) ───────────┐
 │ context.read<PurchasesController>().add(p)     │  ← дія
 └─────────────────────┬──────────────────────────┘
                       ▼
           PurchasesController (ChangeNotifier)
             isSaving = true; notifyListeners()
             await repository.create(...)
             _items = [..._items, p]; isSaving = false; notifyListeners()
                       │
                       ▼
 Consumer / context.select → перебудовуються таблиця, деталі, Головна
```
Той самий цикл, що в методичці для BLoC (UI → Event → BLoC → State → UI): «подія» — виклик методу, «новий стан» — поля контролера + `notifyListeners()`.

### Lifting State Up
На кроці 02 `PurchaseQuery` жив у `State` екрана. Тепер — у контролері:
- фільтри **зберігаються** при переході в деталі й назад;
- **Головна і таблиця** беруть дані з одного джерела: додали покупку — вона одразу і в таблиці, і в «Останніх чеках»;
- на кроці 11 збережені фільтри легко записати в SharedPreferences.

### `read` vs `watch` vs `select` vs `Consumer`
| API | Коли | Перебудова |
|---|---|---|
| `context.read<T>()` | в обробниках (`onPressed`) | ні |
| `context.watch<T>()` | у `build`, потрібен увесь об'єкт | при **будь-якому** `notifyListeners()` |
| `context.select<T, R>(...)` | у `build`, потрібна одна властивість | лише коли **ця** властивість змінилась (`==`) |
| `Consumer<T>(builder: ...)` | обгорнути частину дерева | лише вміст `builder` |

`Consumer` стоїть **навколо сліверів таблиці**: зміна даних не перебудовує шапку і картку фільтрів (контрольні питання 14–15). Деталі покупки використовують `select(byId)`: після редагування в списку новий об'єкт → `==` повертає `false` → деталі перебудовуються. Тому на кроці 01 моделі зроблені immutable з `==`.

### Оптимістичне видалення
Рядок зникає **одразу**, запит іде у фоні; при помилці — повертається на місце з повідомленням.

### Прив'язка до користувача
`AuthGate` реагує на зміну `uid` → `bindUser(uid)`: увійшов — дані цього користувача; вийшов — `reset()`, щоб наступний не побачив чужих покупок.

### Як перевірити
- «Покупки та гарантії» → індикатор ~0,4 с → таблиця.
- Створіть покупку → вона в таблиці і (якщо гарантія спливає) на Головній.
- Змініть ціну → деталі оновились; у таблиці теж.
- Видаліть → зникла всюди.
- Фільтр → деталі → назад: фільтр на місці.
- Тимчасово `failWhen: () => true` у `main.dart` → банер помилки + «Спробувати ще раз».

### Що піде у звіт
- **Розділ 3.3** — `PurchasesController` (стан, `load`, `bindUser`), `Consumer` навколо таблиці.
- **Розділ 3.4** — `add/update/remove`, виклик із форми та деталей.
- **Рис. 18** — завантаження; **Рис. 19** — завантажений список; **Рис. 20** — щойно створена покупка; **Рис. 21** — видалення.
