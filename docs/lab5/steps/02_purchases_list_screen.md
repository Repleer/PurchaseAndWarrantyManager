# Крок 02. Екран «Покупки та гарантії» — таблиця на слiверах

> Завдання ЛР5: п. 1.1 (вкладка головного екрана), п. 2 і **п. 2.1** (екран зі списком на Slivers), фільтрування та сортування hardcoded-даних.
> Дизайн: `39:1991` → `docs/lab5/design/03_purchases.png`.
> Результат: замість заглушки — екран, як у макеті: шапка, картка фільтрів, таблиця з закріпленим заголовком. Стан фільтрів поки **локальний** (`setState`).

---

## Промпт для агента

```text
Крок 02. Заміни PlaceholderScreen для AppRoutes.purchases на PurchasesScreen за дизайном
«Покупки та гарантії» (Figma node 39:1991, PNG docs/lab5/design/03_purchases.png).
Дані — PurchasesMockData.items (крок 01). Без репозиторіїв і Provider.

1) Чиста логіка фільтрації: features/purchases/domain/purchase_query.dart
   enum PurchaseSortField { date, price, warranty }  (колонки ДАТА, ВАРТІСТЬ, ГАРАНТІЯ)
   immutable class PurchaseQuery { search ('' — «Назва товару»), category (PurchaseCategory?
     — «Усі категорії»), status (WarrantyStatus? — «Усі статуси»), sortField
     (за замовчуванням date), ascending (false) } + copyWith з можливістю скинути
     category/status у null (наприклад, прапорці clearCategory/clearStatus).
   List<Purchase> applyPurchaseQuery(List<Purchase> items, PurchaseQuery q, DateTime now):
     пошук без урахування регістру по productName і store; фільтр за категорією та статусом
     гарантії; сортування; повертає НОВИЙ список.
   Тест test/features/purchases/purchase_query_test.dart — пошук, кожен фільтр, кожне сортування.

2) features/purchases/presentation/purchases_screen.dart — StatefulWidget,
   AppShell.main(selectedIndex: 1, child: CustomScrollView(slivers: [...])), відступи як у макеті:
   a) SliverToBoxAdapter — шапка: «Покупки та гарантії» (pageTitle), підзаголовок
      «Шукайте, переглядайте та редагуйте записи про покупки й гарантійні документи.»,
      праворуч AppButton з іконкою «+» «Створити запис» (поки SnackBar «Форма — крок 03»).
   b) SliverToBoxAdapter — картка фільтрів (віджет PurchaseFiltersCard):
      «Назва товару» (поле з іконкою пошуку, hint «Пошук за назвою»), «Категорія»
      (випадаючий список «Усі категорії» + значення), «Статус гарантії» («Усі статуси» +
      значення), кнопка з іконкою фільтра «Фільтрувати».
      Поведінка: зміни в полях — це ЧЕРНЕТКА; застосовуються кнопкою «Фільтрувати»
      або Enter у полі пошуку.
   c) Таблиця як одна «картка» зі сліверів:
      DecoratedSliver(decoration: рамка і радіус як у AppCard,
        sliver: SliverMainAxisGroup(slivers: [
          SliverPersistentHeader(pinned: true, delegate: _TableHeaderDelegate(...)) —
            рядок заголовків ТОВАР / ПРОДАВЕЦЬ · КАТЕГОРІЯ · ДАТА · ВАРТІСТЬ · ГАРАНТІЯ · ДІЇ
            (фон сірий, як у макеті). ДАТА, ВАРТІСТЬ, ГАРАНТІЯ — клікабельні: клік вмикає
            сортування за цією колонкою, повторний клік змінює напрям; біля активної
            колонки — маленька стрілка ↑/↓ (це єдине відхилення від макета — опиши його);
          SliverList.separated(... PurchaseTableRow, separator — Divider 1px AppColors.border)
        ]))
      PurchaseTableRow (presentation/widgets): назва (жирна) + магазин під нею;
      категорія; дата (formatDate); ціна (formatPrice); бейдж гарантії «до 18.10.2026»
      (StatusBadge: expiringSoon — warning/помаранчевий, active — success/зелений,
      expired — новий тон StatusTone.error; додай його у StatusBadge, не ламаючи наявні
      виклики); дії: TextButton «Переглянути», TextButton «Змінити», квадратна червона
      іконка-кнопка видалення (фон AppColors.errorBackground). Поки всі дії — SnackBar
      «Буде реалізовано на кроці 03».
      Ширини колонок — через спільні flex-значення (константи), щоб заголовок і рядки
      збігалися.
   d) Порожній результат — SliverFillRemaining(hasScrollBody: false): «Нічого не знайдено»
      + TextButton «Скинути фільтри».
   Стан: PurchaseQuery _draft і _applied у State; список рахується в build() через
   applyPurchaseQuery(PurchasesMockData.items, _applied, DateTime.now()).

3) app_router.dart: AppRoutes.purchases → const PurchasesScreen().

Не чіпай HomeScreen і «Мої звернення». flutter analyze, flutter test,
docs/lab5/agent_log/step_02.md (розділ «Відхилення від дизайну» — сортування за колонками).
```

---

## Документація кроку

### Як побудовано екран
```
CustomScrollView
 ├─ SliverToBoxAdapter        ← заголовок + «Створити запис»
 ├─ SliverToBoxAdapter        ← картка фільтрів (Назва / Категорія / Статус / Фільтрувати)
 ├─ DecoratedSliver           ← рамка «картки» навколо таблиці
 │   └─ SliverMainAxisGroup
 │       ├─ SliverPersistentHeader(pinned: true)  ← заголовок таблиці «прилипає» до верху
 │       └─ SliverList.separated                   ← рядки, створюються ліниво
 └─ (або SliverFillRemaining  ← «Нічого не знайдено»)
```
- **Чому слівери.** Макет — це шапка + фільтри + таблиця, що прокручуються разом. `ListView` всередині `SingleChildScrollView` втратив би ліниву побудову; `CustomScrollView` об'єднує всі частини в один скрол (контрольне питання 32).
- **`SliverPersistentHeader(pinned: true)`** — заголовки колонок лишаються видимими, коли прокручуєте довгий список. Звичайним `ListView` цього не зробити.
- **`SliverMainAxisGroup` + `DecoratedSliver`** — групують заголовок і рядки в одну «картку» з рамкою, як у макеті, при цьому рядки лишаються лінивими.
- **`SliverList.separated`** — аналог `ListView.separated`: роздільник між рядками, не після останнього.
- **`SliverFillRemaining`** — порожній стан на решту екрана.

### Як працюють фільтри
- У макеті є кнопка **«Фільтрувати»** — тому фільтри працюють як «чернетка → застосувати»: `_draft` змінюється при виборі значень, `_applied` — лише після натискання кнопки (або Enter у пошуку). `build()` рахує `applyPurchaseQuery(дані, _applied, now)`.
- **Сортування.** Окремого контролу в макеті немає, тому сортування зроблено кліком по заголовках колонок ДАТА / ВАРТІСТЬ / ГАРАНТІЯ — стандартна поведінка таблиць, що не змінює вигляд екрана. Це задокументоване відхилення.
- Стан фільтрів зараз **ефемерний** (живе в `State` екрана). На кроці 08 його буде **піднято** в контролер (*Lifting State Up*), а на кроці 11 — збережено в SharedPreferences. Тому логіка винесена в чисту функцію `applyPurchaseQuery`, яку контролер перевикористає без змін.

### Як перевірити
- Меню → «Покупки та гарантії»: таблиця, як на `03_purchases.png`.
- «sony» + «Фільтрувати» → 1 рядок; «Статус гарантії: Скоро завершується» → лише помаранчеві бейджі.
- Клік по «ВАРТІСТЬ» → від найдешевшого, ще раз → від найдорожчого.
- Прокрутіть вниз — заголовок таблиці лишається вгорі.
- Комбінація без результатів → «Нічого не знайдено» → «Скинути фільтри».

### Що піде у звіт
- **Рис. 2** — «Покупки та гарантії». **Рис. 3** — з фільтром і сортуванням.
- **Розділ 2.1** — код `build` з `CustomScrollView` (слівери) + `applyPurchaseQuery`.
