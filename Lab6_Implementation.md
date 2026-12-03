у# ЛР6 «Синхронізація даних із хмарним сховищем. Робота з файлами та медіа» — що реалізовано

Застосунок: «Менеджер гарантій і покупок» (варіант 2), гілка `lab6/firestore-storage`.
Документ описує (1) перевірку проєкту на відповідність специфікації ЛР2, (2) виконання кожного завдання ЛР6 з поясненням підходу, (3) усі змінені файли та кроки, які треба виконати вручну в консолі Firebase.

---

## 0. Короткий підсумок

| Що | До ЛР6 | Після ЛР6 |
|---|---|---|
| Сховище покупок і звернень | JSON-файли на пристрої (`path_provider`) | **Cloud Firestore** `users/{uid}/purchases`, `users/{uid}/claims` + вбудований офлайн-кеш |
| Профіль | лише Firebase Auth + кеш у SharedPreferences | + документ `users/{uid}` у Firestore |
| Категорії | лише `enum` | колекція `categories` + локальний довідник як запасний варіант |
| Чеки / гарантійні талони | імітація: генерувалась лише назва файлу | **реальний вибір файлу** (`file_picker`) → **Supabase Storage** → URL у документі покупки, прев'ю через `Image.network` |
| Фото / відео дефекту | імітація | реальне завантаження у Supabase Storage, мініатюри з мережі |
| Фото профілю | лише HTTPS-посилання | + «Завантажити з пристрою» → Supabase Storage → `photoURL` |
| Номер звернення | максимум із локального файлу + 1 | **транзакція** над лічильником `users/{uid}/meta/counters` |
| Правила доступу | — | `firestore.rules` (лише власник, валідація полів); Supabase Storage policies (лише власник через Firebase JWT) |
| Тести | 97 | **109+** (усі проходять), `flutter analyze` — без зауважень |

Менеджер стану не змінювався: як і в ЛР5 — **Provider + ChangeNotifier**. Для завантаження файлів додано окремий контролер `FileUploadController` з ієрархією станів у стилі BLoC (`UploadIdle → UploadInProgress → UploadSuccess / UploadFailure`).

---

## 1. Перевірка проєкту на відповідність звіту ЛР2

Я пройшовся по кожному пункту специфікації ЛР2 і порівняв із кодом у `lib/`. Стан — **після** змін ЛР6.

### 1.1 Функціональні вимоги

| Вимога ЛР2 | Що є в коді | Відповідність |
|---|---|---|
| ФВ-1 Реєстрація, вхід (email/Google), відновлення пароля | `auth/…` — `FirebaseAuthRepository`, `AuthController`, екрани входу, реєстрації, «Забули пароль?», Google-вхід | ✅ повністю |
| ФВ-2 Профіль: зміна пароля, оновлення фото | зміна пароля з повторною автентифікацією (ЛР4); завантаження фото у Supabase Storage; додано світлу й темну тему | ✅ повністю |
| ФВ-3 CRUD покупок «у хмарній та локальній БД» | до ЛР6 — лише локальні JSON; тепер Firestore + офлайн-кеш Firestore | ✅ після ЛР6 |
| ФВ-4 Медіа чеків і гарантій, кнопки «Камера» / «Галерея / файл», завантаження у Storage, URL в об'єкті покупки, зум і повноекранний режим | реалізовано вибір файлу та зйомку камерою, Supabase Storage, URL, мережеве прев'ю, `InteractiveViewer`; PDF показується іконкою й посиланням | ✅ повністю для зображень; PDF не вбудований переглядач |
| ФВ-5 Push-сповіщення 30/7/1 день, блок «Гарантії, що закінчуються незабаром», банер «Відкрито зі сповіщення…» | блок на головній є; Scheduled Cloud Function перевіряє пороги; FCM-токени зберігаються у Firestore; клієнт показує foreground-сповіщення й перехід до деталей із банером | ✅ повністю |
| ФВ-6 Подання звернення (з деталей покупки або «Нове звернення» → «Вибір покупки»), фото/відео, номер, статус «На розгляді», тост, перехід на «Деталі звернення» | усе є; фото/відео тепер справжні у Storage | ✅ |
| ФВ-7 Перевірка автентичності гарантії | `WarrantyVerificationService` + `WarrantyCheckController` + діалог успіх/помилка | ✅ (перевірка на клієнті, див. завдання 2) |
| ФВ-8 «Мої звернення»: таблиця, пошук, фільтр статусу, деталі з історією | `ClaimsScreen`, `ClaimDetailsScreen`, `ClaimTimeline` | ✅ |

### 1.2 Об'єкти даних

| Об'єкт ЛР2 | Відповідність |
|---|---|
| Користувацькі профілі | ✅ ID, ім'я, email, фото, дата реєстрації, провайдери — у документі `users/{uid}`. **Пароль (хеш) свідомо не зберігається у Firestore**: його зберігає Firebase Auth — так і має бути з точки зору безпеки. |
| Покупки та гарантії | ✅ усі поля + `receiptUrl`, `warrantyUrl`. Статус гарантії не зберігається, а **обчислюється** з дати завершення (інакше він «застаріває» щодня). `warrantyUntil` зберігається у Firestore для запитів. |
| Категорії | ✅ після ЛР6: колекція `categories` + локальний довідник. ⚠️ Набір категорій у коді (`Електроніка, Побутова техніка, Комп'ютери, Телефони, Меблі, Інше`) **не містить «Одяг»** з прикладу ЛР2. |
| Сповіщення | ❌ колекція описана в правилах, але клієнт її не наповнює (потрібен сервер — завдання 2). |
| Гарантійні звернення | ✅ формат номера `ГВ-2026-010`, статуси, історія, результат перевірки. ⚠️ У коді є додатковий статус **«Відхилено»**, якого немає в ЛР2. |

### 1.3 Нефункціональні вимоги

| Вимога | Стан |
|---|---|
| Кросплатформність (Android, iOS, Web, Windows, macOS, Linux) | ⚠️ Код кросплатформний, але `lib/firebase_options.dart` налаштований **лише для macOS**. Для інших платформ треба `flutterfire configure`. |
| Офлайн-режим із синхронізацією | ✅ після ЛР6 (кеш Firestore, див. §5.3) |
| Паролі в зашифрованому вигляді, HTTPS | ✅ Firebase Auth / Firestore / Storage працюють лише через HTTPS |
| Світла і темна тема | ✅ `ThemeController`, `AppTheme.light`, `AppTheme.dark`, перемикач у профілі та збереження вибору |
| Адаптивність під смартфони | ⚠️ екрани зверстані під десктоп (двоколонкові `Row`), на вузькому екрані будуть тіснуватими |
| Архітектура BLoC / Provider | ✅ Provider |

### 1.4 Неточності в самому звіті ЛР2 (варто виправити)

- У висновку написано «сформульовано **шість** функціональних вимог», а у звіті їх **вісім** (ФВ-1…ФВ-8).
- Матриця «Екрани → вимоги» зсунута відносно нумерації ФВ: фото профілю — це ФВ-2, а не ФВ-5; CRUD — ФВ-3, а не ФВ-4; завантаження фото чеків — ФВ-4, а не ФВ-5; статус гарантії — не ФВ-6 (ФВ-6 — звернення).
- У матриці немає екранів звернень (ФВ-6…ФВ-8): «Мої звернення», «Вибір покупки», «Заявити про гарантійний випадок», «Деталі звернення».

---

## 2. Завдання 1 — таблиця статусів реалізації вимог

| № | Назва вимоги | Статус виконання |
|---|---|---|
| ФВ-1 | Реєстрація, авторизація та відновлення пароля | Виконано в лаб №4 |
| ФВ-2 | Керування профілем (зміна пароля, фото) | Зміна пароля — лаб №4; завантаження фото у Supabase Storage та профіль у Firestore — **лаб №6** |
| ФВ-3 | CRUD покупок і гарантій | Інтерфейс і стан — лаб №5; хмарна БД Firestore + офлайн-синхронізація — **лаб №6** |
| ФВ-4 | Робота з медіафайлами (чеки, гарантії) | Перегляд і зум — лаб №5; вибір файлу та Supabase Storage — **лаб №6**; камера реалізована |
| ФВ-5 | Сповіщення про закінчення гарантії | Блок «Гарантії, що закінчуються незабаром» — лаб №5; push-сповіщення — **не виконано** (див. завдання 2) |
| ФВ-6 | Подання гарантійного звернення | Лаб №5; збереження у Firestore і медіа у Storage — **лаб №6** |
| ФВ-7 | Перевірка автентичності гарантії | Виконано в лаб №5 (клієнтська перевірка) |
| ФВ-8 | Перегляд і відстеження звернень | Виконано в лаб №5; дані з Firestore — **лаб №6** |

## 3. Завдання 2 — обґрунтування невиконаних частин

1. **Push-сповіщення (ФВ-5)** — реалізовано повністю. Scheduled Cloud Function щодня перевіряє дату завершення покупок і пороги 30/7/1 день, записує `users/{uid}/notifications/{id}` і надсилає FCM кожному пристрою з `users/{uid}/devices`. Клієнт отримує/показує foreground-сповіщення та відкриває екран деталей із банером «Відкрито зі сповіщення…».
2. **Зміна статусу звернення продавцем / сервісом (ФВ-8: «В роботі», «Вирішено»)** — виняток 2b. Статус змінює інша сторона (продавець), а не власник звернення, тож це потребує серверної логіки або адмін-панелі. У застосунку користувач бачить статус і історію.
3. **Перевірка автентичності гарантії (ФВ-7)** реалізована на клієнті (звірка серійного номера, дати чека та терміну з даними покупки). Перевірка в зовнішній базі виробника потребувала б Cloud Functions / API — виняток 2b.
4. **Кнопка «Камера» (ФВ-4, ФВ-6)** — реалізовано через `image_picker`. Однаковий `FileUploadController` завантажує фото з камери в Supabase Storage і повертає URL. На платформах, де камера недоступна або системна авторизація відхилена, UI показує стан помилки.

---

## 4. Завдання 3 — колекції Firestore

**Підхід.** Усі приватні дані зберігаються як **підколекції документа користувача** `users/{uid}/…`. Це дає:
- природну ізоляцію даних — правило доступу пишеться один раз за `uid` у шляху;
- прості запити без фільтра `where('userId', …)` і без композитних індексів;
- видалення всього акаунта = видалення одного дерева.

Шляхи винесено в одне місце — `lib/core/data/firestore_paths.dart`.

```
users/{uid}                              профіль
 ├─ purchases/{purchaseId}               покупки та гарантії
 ├─ claims/{claimId}                     гарантійні звернення
 ├─ notifications/{notificationId}       нагадування (наповнює сервер)
 └─ meta/{counters | migration}          службові документи
categories/{categoryId}                  загальний довідник (лише читання)
```

### `users/{uid}` — профіль

| Поле | Тип | Опис |
|---|---|---|
| `email` | string | email з Firebase Auth |
| `displayName` | string? | ім'я (з Google або з email) |
| `photoUrl` | string? | посилання на аватар (Storage або HTTPS) |
| `createdAt` | timestamp? | дата реєстрації |
| `providers` | array<string> | `password`, `google.com` |
| `updatedAt` | timestamp | серверний час останньої синхронізації |

### `users/{uid}/purchases/{purchaseId}`

| Поле | Тип | Опис |
|---|---|---|
| `productName` | string | назва товару (1–200) |
| `store` | string | магазин / продавець |
| `category` | string | id категорії (`electronics`, `appliances`, …) |
| `purchaseDate` | timestamp | дата покупки |
| `price` | number | вартість, ≥ 0 |
| `warrantyMonths` | int | термін гарантії, 0–120 міс. |
| `warrantyUntil` | timestamp | обчислена дата завершення (для запитів / нагадувань) |
| `notes` | string? | нотатки (≤ 500) |
| `serialNumber` | string? | серійний номер |
| `receiptFileName` / `receiptUrl` | string? | назва й посилання на файл чека у Storage |
| `warrantyFileName` / `warrantyUrl` | string? | назва й посилання на гарантійний талон |
| `createdAt`, `updatedAt` | timestamp | серверні мітки часу |

### `users/{uid}/claims/{claimId}`

| Поле | Тип | Опис |
|---|---|---|
| `number` | string | `ГВ-2026-011`, незмінний після створення |
| `purchaseId` | string | id покупки |
| `defectDate` | timestamp | дата несправності |
| `serialNumber` | string | серійний номер |
| `description` | string | опис проблеми (≤ 2000) |
| `status` | string | `underReview` / `inProgress` / `resolved` / `rejected` |
| `warrantyVerified` | bool | результат перевірки автентичності |
| `attachments` | array<map> | `{fileName, kind: image/video, sizeBytes, url}` |
| `history` | array<map> | `{title, at: timestamp, note, done}` |
| `createdAt`, `updatedAt` | timestamp | |

> **Чому `attachments` і `history` — масиви, а не підколекції?** Вони завжди читаються разом зі зверненням, їх небагато (обмежено 20 вкладеннями в правилах), і вони мають змінюватися **атомарно** разом із документом. Підколекція дала б зайві запити й ризик неузгодженості.

### `users/{uid}/notifications/{id}` (для ФВ-5, наповнює сервер)
`purchaseId`, `sentAt` (timestamp), `text`, `read` (bool).

### `users/{uid}/meta/counters` і `meta/migration`
- `counters.claimSeq` — останній виданий номер звернення (оновлюється транзакцією).
- `migration.purchases`, `migration.claims` — прапорці одноразового перенесення локальних даних ЛР5.

### `categories/{categoryId}`
`name` (string), `iconName` (string). Стартовий набір — `firebase/seed/categories.json`; додається вручну в консолі (клієнтам запис заборонено).

---

## 5. Завдання 4 — правила доступу

### 5.1 Firestore Rules (`firestore.rules`)

Ключові рішення:
- **Лише власник** читає і змінює `users/{uid}/**` (`request.auth.uid == uid`).
- **Валідація схеми** на сервері: `hasAll` (обов'язкові поля) + `hasOnly` (заборона зайвих), перевірка типів, довжин рядків, діапазонів (`price >= 0`, `warrantyMonths 0..120`), формату номера звернення (`^ГВ-[0-9]{4}-[0-9]{3,}$`), множини статусів.
- **Незмінність**: при оновленні звернення не можна змінити `number` і `createdAt`.
- **Сповіщення**: створює тільки сервер (`allow create: if false`), користувач може лише змінити поле `read`.
- **Категорії**: читають усі авторизовані, запис — лише через консоль.
- Усе інше — `allow read, write: if false` (Production mode).

Фрагмент:

```js
match /users/{uid} {
  allow read: if isOwner(uid);
  allow create, update: if isOwner(uid) && validProfile();
  allow delete: if false;

  match /purchases/{purchaseId} {
    allow read, delete: if isOwner(uid);
    allow create, update: if isOwner(uid) && validPurchase();
  }

  match /claims/{claimId} {
    allow read, delete: if isOwner(uid);
    allow create: if isOwner(uid) && validClaim();
    allow update: if isOwner(uid) && validClaim()
      && data().number == resource.data.number
      && data().createdAt == resource.data.createdAt;
  }
  …
}
match /categories/{categoryId} {
  allow read: if signedIn();
  allow write: if false;
}
```

Правила перевірені командою `firebase deploy --only firestore:rules --dry-run` → `rules file firestore.rules compiled successfully`.

### 5.2 Storage access policies

Поточне файлове сховище — Supabase Storage. Bucket `warranty-files` є public для показу постійних URL; insert/update/delete мають бути обмежені Supabase RLS policies через Firebase third-party JWT і UID у `users/{uid}/...`. MIME та максимальний розмір файлу перевіряються застосунком до завантаження. Файл `storage.rules` залишився від попереднього Firebase Storage варіанта і більше не використовується.

### 5.3 Конфігурація
- `firebase.json` — додано секції `firestore` (rules + indexes) і `storage` (rules).
- `.firebaserc` — проєкт за замовчуванням `warranty-and-purchase-manager`.
- `firestore.indexes.json` — порожній: усі запити сортують по одному полю, композитні індекси не потрібні.

---

## 6. Завдання 5 — пакети, моделі та репозиторії

### 6.1 Залежності (`pubspec.yaml`)

| Пакет | Навіщо |
|---|---|
| `cloud_firestore` | хмарна БД |
| `supabase_flutter` | хмарне файлове сховище (Supabase Storage) із Firebase ID token як third-party JWT |
| `file_picker` | вибір файлу з диска / галереї на всіх платформах |
| `fake_cloud_firestore` (dev) | юніт-тести репозиторіїв без мережі |

macOS: у `DebugProfile.entitlements` і `Release.entitlements` додано `com.apple.security.files.user-selected.read-only` — без нього sandbox не дасть прочитати обраний файл.

### 6.2 Моделі

Доменні моделі **не залежать від Firebase**; перетворення винесено в мапери шару `data`:

- `Purchase` — додано `receiptUrl`, `warrantyUrl` (+ `copyWith`, `toJson`/`fromJson`, `==`, `hashCode`).
- `ClaimAttachment` — додано `url`.
- `PurchaseFirestoreMapper`, `ClaimFirestoreMapper` — `DateTime ⇄ Timestamp`, серверні мітки часу, захист від пошкоджених документів (`DataFailure`).
- Нові: `ProductCategory`, `PickedFile` / `PickKind`, `StoredFile`.

### 6.3 Репозиторії

**Підхід:** інтерфейси `PurchaseRepository` і `ClaimRepository` з ЛР5 **не змінювались**. Firestore-реалізації просто їх імплементують, тож контролери та більшість тестів лишилися як були — це і є сенс шаблону «Репозиторій» + DI.

| Інтерфейс | Firestore-реалізація | Файл |
|---|---|---|
| `PurchaseRepository` | `FirestorePurchaseRepository` | `lib/core/features/purchases/data/firestore_purchase_repository.dart` |
| `ClaimRepository` | `FirestoreClaimRepository` | `lib/core/features/claims/data/firestore_claim_repository.dart` |
| `UserProfileRepository` | `FirestoreUserProfileRepository` | `lib/core/features/profile/data/user_profile_repository.dart` |
| `CategoryRepository` | `FirestoreCategoryRepository` | `lib/core/features/categories/data/category_repository.dart` |
| `FileStorageRepository` | `SupabaseFileStorageRepository` | `lib/core/features/storage/data/supabase_file_storage_repository.dart` |
| `FilePickerService` | `PlatformFilePickerService` | `lib/core/features/storage/data/file_picker_service.dart` |

Приклад (скорочено):

```dart
class FirestorePurchaseRepository implements PurchaseRepository {
  FirestorePurchaseRepository(this._db, {this.initialData});

  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _db.collection('users').doc(uid).collection('purchases');

  @override
  Future<List<Purchase>> fetchAll({required String userId}) async {
    try {
      await _migrateIfNeeded(userId);
      final snapshot = await _collection(userId)
          .orderBy('purchaseDate', descending: true)
          .get();
      return List.unmodifiable(
        snapshot.docs.map(PurchaseFirestoreMapper.fromFirestore),
      );
    } on FirebaseException catch (error) {
      throw firebaseDataFailure(error);
    }
  }

  @override
  Future<Purchase> create({required String userId, required Purchase purchase}) async {
    await awaitFirestoreWrite(_collection(userId).doc(purchase.id).set({
      ...PurchaseFirestoreMapper.toFirestore(purchase),
      'createdAt': FieldValue.serverTimestamp(),
    }));
    return purchase;
  }

  Stream<List<Purchase>> watchAll({required String userId}) => … .snapshots() …;
}
```

Окремі рішення, які варто пояснити на захисті:

1. **`doc(id).set()` замість `add()`.** Ідентифікатор покупки/звернення генерується на клієнті **ще при відкритті форми**, щоб файли можна було класти в `users/{uid}/purchases/{id}/` до збереження запису. З `add()` id з'явився б лише після запису.
2. **`update()` для редагування.** Якщо документа немає, Firestore кидає `not-found` → `DataFailure('Запис не знайдено')` — поведінка збігається з локальною версією ЛР5 (це перевіряє тест).
3. **Офлайн (`lib/core/data/firestore_write.dart`).** Firestore одразу кладе запис у локальний кеш, але `Future` завершується лише після підтвердження сервером; без мережі він «висить». `awaitFirestoreWrite` чекає до 6 с, а потім вважає запис поставленим у чергу — SDK сам синхронізує його при появі мережі. Помилки правил, що приходять раніше, прокидаються як звичайні винятки. У `main.dart` увімкнено `Settings(persistenceEnabled: true, cacheSizeBytes: CACHE_SIZE_UNLIMITED)`.
4. **Номер звернення — транзакція.** `nextNumber` читає `meta/counters.claimSeq`, бере максимум із лічильника та наявних номерів, збільшує на 1 і записує в одній транзакції → унікальність навіть із двох пристроїв. Транзакції не працюють офлайн, тому при помилці / тайм-ауті номер рахується з кешованих звернень (як у ЛР5).
5. **Перенесення даних ЛР5 у хмару.** Локальні JSON-репозиторії не видалено: вони передаються як `initialData`. При першому `fetchAll` для акаунта, якщо колекція порожня, дані одним `WriteBatch` переносяться в Firestore, і ставиться прапорець `meta/migration`. Прапорець гарантує, що після видалення всіх покупок демо-дані не з'являться знову (перевіряє тест).
6. **Помилки.** `firebaseDataFailure()` (`lib/core/data/firestore_errors.dart`) перетворює коди Firestore/Storage (`permission-denied`, `unavailable`, `not-found`, `quota-exceeded`…) на українські повідомлення. UI не знає про Firebase SDK.

---

## 7. Завдання 6 — репозиторії у спискових екранах

Списки «Покупки та гарантії», «Мої звернення», блоки головного екрана, «Вибір покупки» вже були побудовані в ЛР5 через `PurchasesController` і `ClaimsController`. Достатньо було **підмінити реалізацію в DI** (`lib/main.dart`):

```dart
final FirebaseFirestore firestore = FirebaseFirestore.instance;
firestore.settings = const Settings(
  persistenceEnabled: true,
  cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
);
final localPurchases = LocalFilePurchaseRepository(fileStore);
final localClaims = LocalFileClaimRepository(fileStore);

final PurchaseRepository purchaseRepository = FirestorePurchaseRepository(
  firestore,
  initialData: (uid) => localPurchases.fetchAll(userId: uid),
);
final ClaimRepository claimRepository = FirestoreClaimRepository(
  firestore,
  initialData: (uid) => localClaims.fetchAll(userId: uid),
);
```

Ланцюжок даних: `AuthGate._bindSession(uid)` → `PurchasesController.bindUser(uid)` → `load()` → `FirestorePurchaseRepository.fetchAll(uid)` → `LoadStatus.ready` → `Consumer` перебудовує таблицю. Стани `loading` / `failure` (з кнопкою повтору) працюють як і раніше.

---

## 8. Завдання 7 — створення та редагування через менеджер стану

Менеджер стану з ЛР5 — **Provider / ChangeNotifier**. Аналог BLoC-подій тут — методи контролера, аналог станів — поля + `notifyListeners()`.

| BLoC з прикладу методички | У цьому проєкті |
|---|---|
| `CreateMovieEvent` | `PurchasesController.add(purchase)`, `ClaimsController.submit(draft)` |
| `UpdateMovieEvent` | `PurchasesController.update(purchase)`, `ClaimsController.update(claim)` |
| `MovieCreatingState` / `Updating` | `isSaving == true` (кнопка «Зберегти» показує спінер і блокується) |
| `MovieCreateErrorState` | `errorMessage != null` → `FeedbackBanner` у формі |
| `MovieCreateSuccessState` | метод повертає `true` / `Claim` → `Navigator.pop` + SnackBar |

Що змінено в контролерах у ЛР6:
- **`PurchasesController`** — додано `userId` (форма знає, у яку теку Storage класти файли) і необов'язкову залежність `FileStorageRepository storage`: після успішного видалення покупки її чек і гарантійний талон видаляються зі Storage у фоні.
- **`ClaimsController`** — так само: при відкликанні звернення видаляються його фото/відео.
- **`ProfileController`** — `uploadPhotoFromDevice()` (вибір → Storage з прогресом → `updatePhoto(url)` → видалення попереднього аватара), а також `_syncRemote()` — запис профілю в `users/{uid}` після завантаження з Auth і після зміни фото.

Захист від «гонок» (сесія користувача змінилась під час запиту) — механізм `_session` / `_generation` з ЛР5 — працює і для хмарних запитів без змін.

---

## 9. Завдання 8 — хмарне файлове сховище (Supabase Storage)

### 9.1 Структура bucket

Файли завантажуються у Supabase Storage bucket `warranty-files`.

```
users/{uid}/profile/{ts}_{name}                  фото профілю
users/{uid}/purchases/{purchaseId}/{ts}_{name}   чеки та гарантії
users/{uid}/claims/{claimId}/{ts}_{name}         фото / відео дефекту
```
Файли ніколи не кладуться в корінь bucket. Префікс-мітка часу запобігає перезапису файлів з однаковою назвою; назва «очищується» від небезпечних символів.

### 9.2 Репозиторій

Реалізація `SupabaseFileStorageRepository` зберігає контракт `FileStorageRepository`; DI у `main.dart` підмінено одним рядком. URL генерується як публічне посилання bucket, тож UI з Firebase-моделями не змінювався.

Клієнт створюється ліниво з `SUPABASE_URL` і `SUPABASE_ANON_KEY` compile-time значень, а Firebase ID token передається Supabase як third-party access token:

```dart
SupabaseClient(
  supabaseUrl,
  supabaseAnonKey,
  accessToken: () => FirebaseAuth.instance.currentUser?.getIdToken(),
);
```

Для захисту файлів Firebase-проєкт потрібно під'єднати у Supabase Dashboard як third-party Firebase Auth provider; політики Storage перевіряють UID у шляху `users/{uid}/...`.

```dart
abstract interface class FileStorageRepository {
  Future<StoredFile> upload({
    required String userId,
    required String folder,
    required PickedFile file,
    void Function(double progress)? onProgress,
  });
  Future<void> deleteByUrl(String url);
}
```

`SupabaseFileStorageRepository.upload` → `uploadBinary(path, bytes, FileOptions(contentType, metadata))`, після завершення — `getPublicUrl(path)`. `deleteByUrl` витягує шлях із URL bucket і викликає `remove`; URL інших сховищ ігноруються. API цього SDK не надає потік upload-progress для binary upload, тому контракт збережено, а інтерфейс отримує 0% і 100% на початку/завершенні.

Завантаження виконується через Supabase `uploadBinary`, отже один і той самий шлях працює на платформах із `Uint8List`. Поточний Storage API не надає upload-progress stream; контролер отримує 0% до запиту та 100% після його завершення.

### 9.3 Менеджер стану завантаження — `FileUploadController`

```dart
sealed class UploadState {}
final class UploadIdle       extends UploadState {}
final class UploadInProgress extends UploadState { fileName, progress }
final class UploadSuccess    extends UploadState { StoredFile file }
final class UploadFailure    extends UploadState { String message }

class FileUploadController extends ChangeNotifier {
  UploadState stateOf(String slot);
  bool get isBusy;
  Future<StoredFile?> pickAndUpload({slot, userId, folder, PickKind kind});
  Future<void> discard(String url);
}
```

- **Слоти** (`receipt`, `warranty`, `media`) — у формі покупки два документи завантажуються незалежно.
- **Час життя** — контролер створюється разом із формою (`ChangeNotifierProvider` у `ClaimFormScreen`, поле стану в `PurchaseFormScreen`), як `WarrantyCheckController` у ЛР5: стан завантаження ефемерний і не потрібен поза формою.
- UI використовує `switch` по sealed-класу: прогрес-бар із відсотками, червоний текст помилки або назва файлу з іконкою «у хмарі».
- Кнопки «Зберегти» / «Надіслати звернення» заблоковані, поки триває завантаження (`isBusy`).

### 9.4 Прибирання «сиріт»

Файл потрапляє у Storage ще до збереження запису, тому:
- якщо форму закрито без збереження — усі файли, завантажені в цій сесії форми, видаляються (`dispose`);
- якщо файл замінено іншим до збереження — попередній видаляється одразу;
- якщо при редагуванні збережено новий файл — старий видаляється після успішного збереження;
- при видаленні вкладення зі звернення файл, доданий у цій сесії, видаляється одразу; раніше збережений — лише після збереження звернення;
- при видаленні покупки / відкликанні звернення файли видаляються контролером.

### 9.5 Відображення
- `PurchaseDocumentCard` (деталі покупки) — `Image.network` з індикатором завантаження; для PDF — іконка й посилання. Кнопки «Збільшити» (`InteractiveViewer`) і «Розгорнути» працюють і з мережевими зображеннями.
- `AttachmentThumbnail` — мініатюра фото з мережі; для відео — значок «play».
- Профіль — діалог «Оновити фото профілю» має кнопку «Завантажити з пристрою (JPG, PNG)» з прогрес-баром; варіант із HTTPS-посиланням з ЛР4 збережено.

---

## 10. Завдання 9 — REST API

Застосунок **не використовує сторонніх REST API** (http / Dio): усі дані йдуть через Firebase SDK. Завдання пропущено згідно з методичкою.

---

## 11. Тестування

`flutter test` — **109 тестів, усі пройшли**; `flutter analyze` — **No issues found**; нативна збірка macOS (`xcodebuild … CODE_SIGNING_ALLOWED=NO`) — **BUILD SUCCEEDED**.

Нові тести:

| Файл | Що перевіряє |
|---|---|
| `test/features/purchases/firestore_purchase_repository_test.dart` | CRUD у `users/{uid}/purchases`, `Timestamp` і `warrantyUntil`, ізоляція користувачів, `not-found` → `DataFailure`, одноразове перенесення локальних даних |
| `test/features/claims/firestore_claim_repository_test.dart` | збереження вкладень та історії без втрат, номер через транзакцію (`ГВ-2026-001`, `-002`, лічильник), продовження нумерації після перенесення (`ГВ-2026-011`) |
| `test/features/storage/file_upload_controller_test.dart` | переходи станів `InProgress → Success`, скасування вибору, `UploadFailure`, `discard`, MIME-типи |
| `test/helpers/fake_storage.dart` | фейкові `FileStorageRepository` і `FilePickerService` для widget-тестів |

Оновлені widget-тести: форма покупки тепер перевіряє, що обраний файл завантажено й URL записано в `Purchase.receiptUrl`; потік подання звернення — що вкладення мають `url` у Storage.

> Тести використовують `fake_cloud_firestore`, тому **Security Rules ними не перевіряються** — правила перевірено лише компіляцією (`--dry-run`). Для повної перевірки потрібен Firebase Emulator Suite.

## 12. Реалізація push-сповіщень

### 12.1 Реєстрація пристрою

Клас `PushNotificationService` запитує дозвіл на сповіщення, отримує FCM-токен і зберігає його у:

```text
users/{uid}/devices/{deviceId}
```

Документ містить `token`, `platform` і `updatedAt`. Повторне оновлення використовується для зміни/ротації FCM-токена.

```dart
final String? token = await FirebaseMessaging.instance.getToken();
if (token != null) {
  await firestore
      .collection('users')
      .doc(uid)
      .collection('devices')
      .doc(token.hashCode.toString())
      .set({
        'token': token,
        'platform': defaultTargetPlatform.name,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
}
```

У foreground-режимі локальне сповіщення показується через `flutter_local_notifications`. Термінові поля повідомлення передаються в deep-link:

```dart
await localNotifications.show(
  id: notification.hashCode,
  title: notification?.title,
  body: notification?.body,
  payload: message.data['purchaseId'],
  notificationDetails: NotificationDetails(
    android: AndroidNotificationDetails(
      'warranty_expiry',
      'Термін гарантії',
      importance: Importance.high,
      priority: Priority.high,
    ),
  ),
);
```

### 12.2 Scheduled Cloud Function

Функція [functions/src/index.ts](functions/src/index.ts) запускається щодня у часовому поясі Києва. Для кожної покупки обчислює дати завершення і перевіряє пороги `30`, `7`, `1`.

Ключові фрагменти:

```ts
const remaining = daysLeft(purchaseDate, warrantyMonths);
if (![30, 7, 1].includes(remaining)) continue;

const thresholdId = `${purchaseDoc.id}_${remaining}`;
const notificationRef =
  userRef.collection("notifications").doc(thresholdId);

await messaging.sendEachForMulticast({
  tokens,
  notification: {
    title: "Нагадування про гарантію",
    body: `${purchase.productName}: гарантія завершується через ${remaining} дн.`,
  },
  data: {
    purchaseId: purchaseDoc.id,
    remainingDays: String(remaining),
  },
});
```

### 12.3 Правила і захист

- користувач може читати й видаляти лише власні пристрої;
- клієнт може створювати/оновлювати лише документ із рядковим `token` і `platform`;
- користувач може читати нагадування й змінювати лише поле `read`;
- створення `notifications` клієнтом заборонене (`allow create: if false`);
- Cloud Function має адмінський контекст серверу і є єдиним джерелом створення нагадувань.

### 12.4 Розгортання

```bash
cd functions
npm install
npm run build
firebase deploy --only functions,firestore:rules,storage
```

Після розгортання потрібно увімкнути Cloud Messaging у Firebase Console та перевірити Android/iOS/macOS дозволи на сповіщення.

## 13. Реалізація камери

Для вибору зйомки додано `image_picker` до абстракції:

```dart
abstract interface class FilePickerService {
  Future<PickedFile?> pick(PickKind kind);
  Future<PickedFile?> pickFromCamera(PickKind kind);
}
```

У формі:

```dart
final StoredFile? stored = await uploads.cameraAndUpload(
  slot: 'receipt',
  userId: uid,
  folder: 'purchases/$purchaseId',
  kind: PickKind.image,
);
```

На платформах із нативною камерою фото завантажується у Supabase Storage; якщо камера недоступна або дозвіл відхилено, менеджер стану переходить у `UploadFailure`.

## 14. Світла і темна теми

Додано `ThemeController` на базі `ChangeNotifier` та ключ у `SharedPreferences`:

```dart
Future<void> setDark(bool value) async {
  isDark = value;
  notifyListeners();
  await preferences?.setDarkTheme(value);
}
```

Кореневий `MaterialApp` тепер налаштований так:

```dart
theme: AppTheme.light,
darkTheme: AppTheme.dark,
themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
```

Перемикач розміщено в екрані профілю й збереження теми відновлюється після перезапуску.

## 15. Оновлена матриця вимог

Актуальна матриця з нумерацією ФВ-1…ФВ-8 і статусами розміщена у [ReqMatrix.md](ReqMatrix.md).

---

## 12. Що потрібно зробити вручну в консолі Firebase

1. **Firestore.** База `(default)` у проєкті `warranty-and-purchase-manager` вже існує (Native mode). Розгорнути правила:
   ```bash
   firebase deploy --only firestore:rules
   ```
   До розгортання діють правила за замовчуванням, і застосунок отримуватиме `permission-denied`.
2. **Supabase Storage.** Створіть безкоштовний Supabase-проєкт, bucket `warranty-files` і налаштуйте Firebase як third-party Auth provider у Supabase. Для запуску передайте URL і publishable/anon key:
   ```bash
   flutter run -d macos \
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
     --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_OR_ANON_KEY
   ```
   Не передавайте `service_role` key у клієнтський застосунок. Bucket має бути public, оскільки URL зберігається у Firestore і використовується напряму `Image.network`. Запис/видалення все одно мають бути обмежені RLS policy, що звіряє `auth.jwt()->>'sub'` з UID у шляху `users/{uid}/...`.
   Додайте політики у Supabase SQL Editor:
   ```sql
   create policy "firebase users upload own objects"
   on storage.objects for insert to anon, authenticated
   with check (
     bucket_id = 'warranty-files'
     and (storage.foldername(name))[1] = 'users'
     and (auth.jwt()->>'sub') is not null
     and (storage.foldername(name))[2] = (auth.jwt()->>'sub')
   );

   create policy "firebase users update own objects"
   on storage.objects for update to anon, authenticated
   using (
     bucket_id = 'warranty-files'
     and (storage.foldername(name))[1] = 'users'
     and (auth.jwt()->>'sub') is not null
     and (storage.foldername(name))[2] = (auth.jwt()->>'sub')
   )
   with check (
     bucket_id = 'warranty-files'
     and (storage.foldername(name))[1] = 'users'
     and (auth.jwt()->>'sub') is not null
     and (storage.foldername(name))[2] = (auth.jwt()->>'sub')
   );

   create policy "firebase users delete own objects"
   on storage.objects for delete to anon, authenticated
   using (
     bucket_id = 'warranty-files'
     and (storage.foldername(name))[1] = 'users'
     and (auth.jwt()->>'sub') is not null
     and (storage.foldername(name))[2] = (auth.jwt()->>'sub')
   );
   ```
   Оскільки bucket публічний, будь-хто, хто має URL, може переглянути файл. Не використовуйте такий режим для чутливих документів у production.
3. **Категорії (необов'язково).** Створіть колекцію `categories` з документами з `firebase/seed/categories.json` (id документа = `id`). Поки колекція порожня, застосунок використовує локальний довідник.
4. **Скріншоти для звіту:** вкладки *Firestore → Data* (колекції та підколекції), *Firestore → Rules*, *Supabase → Storage → Files* (теки `users/{uid}/…`), *Supabase → Policies*, форма покупки з індикатором завантаження, деталі покупки з фото чека.

---

## 13. Перелік змін у файлах

### Нові файли

| Файл | Призначення |
|---|---|
| `lib/core/data/firestore_paths.dart` | назви колекцій і структура БД |
| `lib/core/data/firestore_write.dart` | очікування запису з офлайн-тайм-аутом |
| `lib/core/data/firestore_errors.dart` | коди Firebase → `DataFailure` українською |
| `lib/core/features/purchases/data/purchase_firestore_mapper.dart` | `Purchase ⇄ Firestore` |
| `lib/core/features/purchases/data/firestore_purchase_repository.dart` | репозиторій покупок |
| `lib/core/features/claims/data/claim_firestore_mapper.dart` | `Claim ⇄ Firestore` |
| `lib/core/features/claims/data/firestore_claim_repository.dart` | репозиторій звернень + транзакційний номер |
| `lib/core/features/profile/data/user_profile_repository.dart` | профіль у `users/{uid}` |
| `lib/core/features/categories/domain/product_category.dart` | модель категорії + локальний довідник |
| `lib/core/features/categories/data/category_repository.dart` | довідник категорій |
| `lib/core/features/storage/domain/picked_file.dart` | обраний файл, `PickKind`, MIME-типи |
| `lib/core/features/storage/domain/stored_file.dart` | завантажений файл |
| `lib/core/features/storage/data/file_storage_repository.dart` | контракт і попередній Firebase Storage adapter |
| `lib/core/features/storage/data/supabase_file_storage_repository.dart` | реалізація `FileStorageRepository` для Supabase Storage |
| `lib/core/features/storage/data/file_picker_service.dart` | вибір файлу через `file_picker` |
| `lib/core/features/storage/application/file_upload_controller.dart` | менеджер стану завантаження |
| `firestore.rules`, `storage.rules`, `firestore.indexes.json`, `.firebaserc` | правила та конфігурація Firebase CLI |
| `firebase/seed/categories.json` | стартовий довідник категорій |
| `test/helpers/fake_storage.dart` + 3 нові тест-файли | тести |

### Змінені файли

| Файл | Зміна |
|---|---|
| `pubspec.yaml` / `pubspec.lock` | `cloud_firestore`, `firebase_storage` (старий backend-адаптер), `supabase_flutter`, `file_picker`, dev: `fake_cloud_firestore` |
| `firebase.json` | секції `firestore` і `storage` |
| `macos/Runner/*.entitlements` | доступ до файлів, обраних користувачем |
| `lib/main.dart` | Firestore з офлайн-кешем, нові репозиторії та провайдери Storage, перенесення даних ЛР5 |
| `lib/core/features/purchases/domain/purchase.dart` | `receiptUrl`, `warrantyUrl` |
| `lib/core/features/claims/domain/claim.dart` | `ClaimAttachment.url` |
| `lib/core/features/purchases/application/purchases_controller.dart` | `userId`, видалення файлів зі Storage |
| `lib/core/features/claims/application/claims_controller.dart` | видалення вкладень зі Storage |
| `lib/core/features/profile/application/profile_controller.dart` | завантаження аватара у Storage, синхронізація профілю у Firestore |
| `lib/core/features/purchases/presentation/purchase_form_screen.dart` | реальний вибір і завантаження документів, прогрес, прибирання «сиріт» |
| `lib/core/features/purchases/presentation/purchase_details_screen.dart` | передача URL у картки документів |
| `lib/core/features/purchases/presentation/widgets/purchase_document_card.dart` | прев'ю з мережі / PDF |
| `lib/core/features/claims/presentation/claim_form_screen.dart` | завантаження фото/відео дефекту, `FileUploadController` у провайдері форми |
| `lib/core/features/claims/presentation/widgets/attachment_thumbnail.dart` | мініатюра з мережі |
| `lib/core/features/profile/presentation/profile_screen.dart` | кнопка «Завантажити з пристрою» з прогресом |
| `test/...` (6 файлів) | провайдери Storage у widget-тестах, перевірка URL |

---

## 14. Шпаргалка для захисту (контрольні питання → код)

| Питання | Де показати |
|---|---|
| 3, 11 Колекції / документи / підколекції, різні схеми | §4; `users/{uid}/purchases` vs `meta/counters` — різні схеми в одній БД |
| 7, 13 Test mode vs Production mode | §5.1 — правила з `if false` за замовчуванням |
| 12 Доступ лише до власних документів | `isOwner(uid)` у `firestore.rules` |
| 14 Ініціалізація Firestore у Flutter | `FirebaseFirestore.instance` + `Settings(persistenceEnabled: true)` у `main.dart` |
| 15 `add()` vs `doc(id).set()` | §6.3 п.1 |
| 16 Що повертає `get()` | `QuerySnapshot` → `snapshot.docs` → мапер (`fetchAll`) |
| 18–20 Storage, bucket, чому не в корінь | §9.1, `storage.rules` |
| 21 Тимчасові правила Storage | `allow read, write: if request.auth != null` небезпечні: будь-хто авторизований бачить чужі чеки — тому шлях містить `uid` |
| 23 `path_provider` | `JsonFileStore` (ЛР5) — тепер джерело перенесення даних у хмару |
