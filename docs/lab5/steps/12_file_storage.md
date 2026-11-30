# Крок 12. Офлайн-збереження покупок і звернень (JSON-файли)

> Завдання ЛР5: **п. 4** — файлова частина. Реалізує обіцянку з макета форми покупки: «Збереження доступне офлайн».
> Результат: `LocalFilePurchaseRepository` і `LocalFileClaimRepository` зберігають дані кожного користувача в JSON-файлах. Підміна — кілька рядків у `main.dart`; контролери й екрани не змінюються.

---

## Промпт для агента

```text
Крок 12. Додай пакет path_provider (flutter pub add path_provider) і реалізуй файлове
збереження покупок і звернень. Контролери та екрани НЕ змінюй.

1) lib/core/data/json_file_store.dart:
   class JsonFileStore {
     JsonFileStore({Future<Directory> Function()? baseDir}) — за замовчуванням
       getApplicationSupportDirectory; параметр — для тестів (Directory.systemTemp).
     Future<List<Map<String, dynamic>>?> readList(String relativePath); // null — файлу немає
     Future<void> writeList(String relativePath, List<Map<String, dynamic>> data);
     Future<void> deleteDir(String relativeDir);
   }
   - Шлях: <baseDir>/users/<uid>/<name>.json; каталоги — recursive: true.
   - Атомарний запис: <file>.tmp → rename у цільовий файл.
   - Битий JSON → DataFailure('Локальні дані пошкоджено').
   - JsonEncoder.withIndent('  ') — файл зручно показати у звіті.

2) features/purchases/data/local_file_purchase_repository.dart implements PurchaseRepository
   (users/<uid>/purchases.json): немає файлу → засіяти PurchasesMockData.items і записати;
   create/update/delete → змінити кеш → записати → повернути. Кеш у пам'яті по userId.
   Аналогічно features/claims/data/local_file_claim_repository.dart (claims.json;
   nextNumber рахує з даних файлу).

3) main.dart: заміни InMemory-реалізації на файлові — ЄДИНА зміна поза data-шаром.
   InMemory-класи лиши (для тестів).

4) При виході дані на диску лишаються. Видалення локальних даних — лише через
   AppPreferences.clearUser + JsonFileStore.deleteDir; кнопку в UI НЕ додавай (її немає
   в макеті) — додай лише метод LocalDataCleaner.clear(uid) і тест.

5) Тести з тимчасовим каталогом: перший fetchAll створює файл зі стартовими даними;
   create → НОВИЙ екземпляр репозиторію (як після перезапуску) бачить зміни; delete;
   битий JSON → DataFailure; ізоляція користувачів; Claim з вкладеннями та історією
   переживає запис/читання без втрат.

6) У debug-режимі один раз при старті debugPrint шлях до каталогу даних — запиши
   фактичний шлях у agent_log.

flutter analyze, flutter test, docs/lab5/agent_log/step_12.md.
```

---

## Документація кроку

### Чому файл, а не SharedPreferences чи БД
| Варіант | Для нас |
|---|---|
| SharedPreferences | Не для списків об'єктів з вкладеними даними (історія, вкладення) — крок 11 |
| sqflite / Drift / Isar | Правильно для великих даних із запитами, але потребує схеми й міграцій — надмірно для десятків записів |
| **JSON-файл (path_provider + dart:io)** | Моделі вже вміють `toJson/fromJson` (крок 01), файл легко показати у звіті, атомарний запис — надійність |

Це відповідь на контрольне питання 1: вибір сховища залежить від обсягу, структури та вимог до безпеки даних.

### Як працює запис
```
create(p) → кеш[uid] = [...кеш, p]
          → jsonEncode(кеш.map(toJson))
          → purchases.json.tmp
          → rename(.tmp → purchases.json)   ← атомарна операція файлової системи
```
Якщо застосунок впаде під час запису, зіпсується лише `.tmp`, основний файл лишиться цілим.

### Де лежать файли
`getApplicationSupportDirectory()` — приватний каталог застосунку. macOS (sandbox):
`~/Library/Containers/<bundle id>/Data/Library/Application Support/<bundle id>/users/<uid>/purchases.json`.

### Головна демонстрація кроку
`git diff` покаже в `main.dart` кілька рядків:
```dart
- final PurchaseRepository purchaseRepository = InMemoryPurchaseRepository();
+ final PurchaseRepository purchaseRepository = LocalFilePurchaseRepository(fileStore);
```
Контролери, екрани, тести контролерів — без змін. Практичний доказ, навіщо на кроці 07 вводили інтерфейс репозиторію і DI через Provider.

### Офлайн і синхронізація
Тепер текст із макета форми «Збереження доступне офлайн» — правда: дані пишуться локально без мережі. Синхронізація з сервером («Після підключення дані синхронізуються») — тема наступних ЛР (Firestore).

### Як перевірити
1. Додайте покупку і подайте звернення з вкладеннями → закрийте застосунок → відкрийте: усе на місці, разом з історією.
2. Відкрийте `purchases.json` (шлях — у debug-консолі).
3. Увійдіть іншим акаунтом — інший набір даних.

### Що піде у звіт
- **Розділ 4.2** — `JsonFileStore.writeList`, `LocalFilePurchaseRepository.fetchAll/create`, рядки DI у `main.dart`.
- **Рис. 25** — вміст `purchases.json` + застосунок після перезапуску з доданим записом.
