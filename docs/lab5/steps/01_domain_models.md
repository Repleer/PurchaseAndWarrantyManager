# Крок 01. Моделі даних і захардкоджені дані

> Завдання ЛР5: підготовка до п. 1–2 (екрани і спискові структури на «hardcoded» даних).
> Результат: класи `Purchase`, `Claim` (з вкладеннями та історією), перелічення статусів, форматери й моки — з тими самими даними, що в макеті. UI ще не змінюється.

---

## Промпт для агента

```text
Крок 01. Створи доменні моделі і захардкоджені дані для розділів «Покупки та гарантії»
і «Мої звернення». UI НЕ змінюй. Поля моделей відповідають екранам дизайну
(docs/lab5/design/03–11).

1) lib/core/features/purchases/domain/purchase.dart
   - enum PurchaseCategory { electronics, appliances, computers, phones, furniture, other }
     з getter `label` (Електроніка, Побутова техніка, Комп'ютери, Телефони, Меблі, Інше).
     Domain без Flutter — жодних IconData тут.
   - enum WarrantyStatus { active, expiringSoon, expired } з `label`
     (Діє / Скоро завершується / Завершилась).
   - immutable class Purchase:
       id, productName, store (магазин / продавець), category, purchaseDate (DateTime),
       price (double, грн), warrantyMonths (int), notes (String?),
       serialNumber (String? — з гарантійного талона, у формі не редагується, потрібен
         для перевірки гарантії на кроці 05),
       receiptFileName (String? — «Чек», напр. receipt_rozetka_181024.pdf),
       warrantyFileName (String? — «Гарантія», напр. warranty_sony_24m.jpg).
     Обчислювані: DateTime get warrantyUntil (purchaseDate + warrantyMonths, коректно для
     кінця місяця); int daysLeft(DateTime now); WarrantyStatus status(DateTime now)
     (expired: daysLeft < 0; expiringSoon: daysLeft <= 60; інакше active).
     copyWith, toJson()/fromJson() (дати ISO-8601, enum — name), ==/hashCode за всіма полями.

2) lib/core/features/claims/domain/claim.dart
   - enum ClaimStatus { underReview, inProgress, resolved, rejected } з `label`
     (На розгляді / В роботі / Вирішено / Відхилено).
   - class ClaimAttachment { fileName, kind (enum AttachmentKind { image, video }),
     sizeBytes (int) } + getter `subtitle` → 'JPG · 2,4 МБ' / 'MP4 · 12,8 МБ'.
   - class ClaimHistoryEntry { title, at (DateTime), note, done (bool) } —
     пункт «Історії звернення» (Створено / Гарантію перевірено / На розгляді ...).
   - immutable class Claim:
       id, number (String, формат 'ГВ-2026-010'), purchaseId, defectDate (DateTime —
       «Дата виникнення несправності»), serialNumber, description («Опис проблеми»),
       status, createdAt, updatedAt, attachments (List<ClaimAttachment>),
       history (List<ClaimHistoryEntry>), warrantyVerified (bool).
     copyWith, toJson/fromJson (включно з вкладеними списками), ==/hashCode
     (для списків — listEquals або порівняння через toJson).

3) lib/core/utils/formatters.dart (без пакета intl), експорт через core.dart:
   formatDate → '18.10.2024'; formatDateTime → '10.10.2026 · 14:32';
   formatPrice(14999) → '14 999 ₴'; formatMonths(24) → '24 місяці' (1 місяць, 2–4 місяці,
   5+ місяців); formatDaysLeft(17) → '17 днів' (1 день, 2–4 дні, 5–20 днів, 21 день ...);
   formatFileSize(2516582) → '2,4 МБ'.

4) Захардкоджені дані (значення — як у дизайні):
   - features/purchases/data/purchases_mock_data.dart: PurchasesMockData.items —
     покупки з макета: Навушники Sony WH-1000XM5 (Rozetka, Електроніка, 18.10.2024,
     14 999, 24 міс, notes «Зберігати чек і повну комплектацію до завершення гарантії.»,
     serial 'S01-1234567-8', receipt_rozetka_181024.pdf, warranty_sony_24m.jpg);
     Кавомашина De'Longhi Magnifica (Comfy, Побутова техніка, 29.10.2024, 16 799, 24);
     Робот-пилосос Roborock Q8 Max (Foxtrot, 26.09.2026, 18 499, 24);
     Apple Magic Keyboard (iSpace, Електроніка, 14.09.2026, 5 999, 12);
     Електрочайник Tefal Loft (Епіцентр, 03.09.2026, 1 699, 24);
     Монітор Dell UltraSharp U2723QE (MOYO, Комп'ютери, 12.11.2024, 24 999, 24);
     + 3–4 власні (з різними категоріями; хоча б одна з гарантією, що вже завершилась).
     id: 'p1'.. . Кожна покупка має serialNumber і назви файлів документів.
   - features/claims/data/claims_mock_data.dart: 5 звернень як у таблиці «Мої звернення»
     (Sony — На розгляді, 10.10.2026, «У лівому навушнику зник звук. Тріск під час
     шумозаглушення.»; De'Longhi — В роботі; Roborock — В роботі; Apple — Вирішено;
     Tefal — Вирішено), з номерами ГВ-2026-0xx, вкладеннями (для Sony: «Лівий навушник.jpg»
     2,4 МБ та «Перевірка звуку.mp4» 12,8 МБ) та історією (для Sony: Створено 14:32 —
     «Звернення успішно надіслано.»; Гарантію перевірено 14:32 — «Гарантія чинна до 18.10.2026.»;
     На розгляді 14:33 — «Очікуємо на відповідь продавця.», done=false).

5) Тести: test/features/purchases/purchase_test.dart (warrantyUntil, у т.ч. 31.01 + 1 міс;
   status() для трьох випадків з фіксованим now; toJson→fromJson == оригінал),
   test/features/claims/claim_test.dart (toJson→fromJson з вкладеннями та історією),
   test/core/utils/formatters_test.dart (ціна, дні, місяці, розмір файлу, дати).

Наприкінці — flutter analyze, flutter test, docs/lab5/agent_log/step_01.md.
```

---

## Документація кроку

### Що буде створено
| Файл | Роль |
|---|---|
| `features/purchases/domain/purchase.dart` | Модель покупки + статус гарантії + документи |
| `features/claims/domain/claim.dart` | Звернення, вкладення (фото/відео), історія статусів |
| `core/utils/formatters.dart` | `14 999 ₴`, `24 місяці`, `17 днів`, `2,4 МБ`, дати |
| `features/*/data/*_mock_data.dart` | «Hardcoded» дані (п. 2 завдання) — ті самі, що в макеті |
| `test/...` | Юніт-тести моделей і форматерів |

### Як моделі відповідають дизайну
| Екран | Поле моделі |
|---|---|
| Таблиця покупок: ТОВАР / ПРОДАВЕЦЬ, КАТЕГОРІЯ, ДАТА, ВАРТІСТЬ, ГАРАНТІЯ «до 18.10.2026» | `productName`, `store`, `category`, `purchaseDate`, `price`, `warrantyUntil` |
| Деталі покупки: «Завершується через 17 днів», «Документи: Чек · …pdf, Гарантія · …jpg» | `daysLeft()`, `receiptFileName`, `warrantyFileName` |
| Деталі звернення: «№ ГВ-2026-010», «Дата несправності», «Серійний номер», «Фото / відео дефекту», «Історія звернення» | `number`, `defectDate`, `serialNumber`, `attachments`, `history` |
| Діалог перевірки гарантії: серійний номер збігається з документом | `Purchase.serialNumber` порівнюється з `Claim.serialNumber` |

### Як це працює
1. **Незмінні (immutable) моделі.** Усі поля `final`, зміна — лише через `copyWith`, що повертає *новий* об'єкт. Коли контролер (крок 08) замінить об'єкт у списку на новий, `context.select` побачить зміну через `==`.
2. **Обчислювані властивості.** `warrantyUntil`, `daysLeft`, `status` рахуються з `purchaseDate + warrantyMonths` — неможливо отримати суперечливі дані. Тому у формі «Дата завершення гарантії» лише для читання (обчислюється).
3. **`now` — параметр.** `status(DateTime now)` робить тести детермінованими.
4. **Вкладені об'єкти.** `Claim` містить списки `ClaimAttachment` і `ClaimHistoryEntry`. `toJson/fromJson` серіалізують їх теж — знадобиться на кроці 12 для збереження у JSON-файл.
5. **Документи — лише назви файлів.** Самі файли (фото чека) без плагінів обрати не можна, тому зберігаємо назву; попередній перегляд на кроці 03 — з asset-зображення або заглушки.

### Як перевірити
```bash
flutter test test/features test/core/utils
```
У `purchases_mock_data.dart` мають бути покупки з усіма трьома статусами гарантії.

### Що піде у звіт
Код моделі `Purchase` (необов'язково) — у розділі 2 як «об'єкт даних». Скріншотів на цьому кроці немає.
