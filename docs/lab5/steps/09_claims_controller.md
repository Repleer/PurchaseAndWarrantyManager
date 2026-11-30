# Крок 09. Керування станом звернень (`ClaimsController`) і перевірка гарантії через стан

> Завдання ЛР5: п. 3.3 і 3.4 для другого об'єкта даних.
> Результат: звернення завантажуються, створюються, редагуються і відкликаються через Provider; діалог перевірки гарантії показує стан «перевіряємо…»; деталі звернення реактивно показують пов'язану покупку.

---

## Промпт для агента

```text
Крок 09. Створи ClaimsController за шаблоном PurchasesController (крок 08) і переведи
на нього екрани звернень. Верстку кроків 04–05 не змінюй.

1) features/claims/application/claims_controller.dart (ChangeNotifier;
   ClaimRepository, WarrantyVerificationService, clock):
   стан: userId, LoadStatus status, _items, draftQuery/appliedQuery (ClaimQuery),
     isSaving, errorMessage.
   геттери: visibleItems(Map<String, Purchase> purchasesById), totalCount, byId,
     forPurchase(String purchaseId) (за createdAt desc), latestForPurchase.
   методи: bindUser, load, updateDraft, applyFilters, toggleDateSort,
     Future<Claim?> submit(Claim draft) — бере number з repo.nextNumber, create,
       повертає збережений Claim (або null + errorMessage);
     Future<bool> update(Claim) — додає в history «Звернення оновлено» (now);
     Future<bool> withdraw(String id) — оптимістичне видалення з відкатом;
     Future<void> removeForPurchase(String purchaseId).

2) Стан перевірки гарантії — окремий маленький контролер для форми:
   features/claims/application/warranty_check_controller.dart (ChangeNotifier):
     WarrantyCheckStatus { idle, checking, done }, WarrantyCheckResult? result,
     Future<void> run(Purchase, String serial) через WarrantyVerificationService,
     reset(). Створюється на рівні ClaimFormScreen через
     ChangeNotifierProvider(create: ...) — тобто живе стільки, скільки форма.
   WarrantyCheckDialog: Consumer<WarrantyCheckController> — checking → індикатор
   і текст «Перевіряємо гарантію…»; done → результат як у макетах.
   Діалог відкривай так, щоб він бачив провайдер форми
   (ChangeNotifierProvider.value(value: controller, child: dialog)).

3) main.dart: ChangeNotifierProvider<ClaimsController>; AuthGate._bindSession(uid) —
   також claims.bindUser(uid).

4) ClaimsScreen → StatelessWidget над контролером: стани loading / failure / empty як на
   кроці 08; Consumer — лише навколо ListView.separated; «Показано N із M звернень» —
   через context.select. Назва товару і магазин у рядку — через
   context.select<PurchasesController, Purchase?>((c) => c.byId(claim.purchaseId)).

5) ClaimDetailsScreen: claim через context.select(byId); картка покупки — select на
   PurchasesController. «Відкликати» → діалог → withdraw → pushReplacementNamed(claims)
   + SnackBar «Звернення відкликано».

6) ClaimFormScreen: список покупок для селектора і екран «Вибір покупки» — з
   PurchasesController (лише з чинною гарантією для вибору). «Надіслати звернення» →
   ClaimsController.submit → при успіху pushReplacementNamed(claimDetails,
   arguments: ClaimDetailsArgs(id, justCreated: true)) → тост «Звернення успішно надіслано».
   Редагування → update → pop + SnackBar «Зміни збережено».

7) PurchaseDetailsScreen: смуга «Звернення по цьому товару» — через Selector<ClaimsController,
   Claim?>((_, c) => c.latestForPurchase(id)) (один об'єкт — порівняння через == коректне).
   Видалення покупки: якщо є звернення — у діалозі «Буде також видалено N звернень»;
   після підтвердження purchases.remove(id) і claims.removeForPurchase(id).

8) Тести claims_controller_test.dart і warranty_check_controller_test.dart:
   load, submit (номер зростає), update додає запис історії, withdraw + rollback,
   removeForPurchase, фільтри; перевірка: idle → checking → done.

flutter analyze, flutter test, docs/lab5/agent_log/step_09.md.
```

---

## Документація кроку

### Що нового порівняно з кроком 08
Шаблон контролера той самий — Provider-підхід масштабується «копіюванням патерну». Нові ідеї:

1. **Контролер з коротким життям.** `WarrantyCheckController` створюється `ChangeNotifierProvider` **всередині форми** і знищується разом із нею. Стан перевірки потрібен лише цій формі — немає сенсу тримати його глобально. Контраст: `PurchasesController` живе в `main.dart` весь сеанс. Це наочна відповідь на питання «де розміщувати ChangeNotifierProvider у дереві» (контрольне питання 13).
2. **Діалог і провайдер.** `showDialog` будує діалог в окремій гілці дерева (над формою), тому він **не бачить** провайдера форми. Рішення — передати той самий контролер через `ChangeNotifierProvider.value`. Типова пастка, яку варто знати на захисті.
3. **Кілька провайдерів в одному віджеті.** Рядок звернення бере звернення з `ClaimsController`, а назву товару — з `PurchasesController` через `context.select`. Перейменували покупку — рядок звернення оновився сам.
4. **`select` і списки.** `select` порівнює через `==`; новий `List` завжди `!=` старому. Тому для смуги «Звернення по цьому товару» вибираємо **один** `Claim` (`latestForPurchase`), а не список — інакше віджет перебудовувався б при кожному `notifyListeners`.
5. **Координація контролерів.** Видалення покупки не лишає «сирітських» звернень: UI-дія викликає обидва контролери. Контролери один від одного не залежать.
6. **Перехід після створення.** Після `submit` відкриваємо деталі нового звернення з `justCreated: true` — саме так у макеті (`07_claim_details.png`) з'являється тост «Звернення успішно надіслано».

### Як перевірити
- «Мої звернення» → індикатор → таблиця; «Показано 5 із 5».
- Нове звернення → «Перевірити гарантію» → ~0,8 с «Перевіряємо гарантію…» → результат.
- «Надіслати» → деталі нового звернення з тостом; у списку «Показано 6 із 6»; на деталях покупки — смуга з новим номером.
- «Змінити» → змініть опис → в історії з'явився «Звернення оновлено».
- «Відкликати» → звернення зникло всюди.
- Видаліть покупку зі зверненнями → попередження з кількістю → обидва зникли.

### Що піде у звіт
- **Розділ 3.3–3.4** — `ClaimsController.submit`, `WarrantyCheckController` + `ChangeNotifierProvider` у формі, `Selector` для смуги звернення.
- **Рис. 22** — щойно надіслане звернення (тост + історія).
