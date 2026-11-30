# Крок 11. Локальне сховище налаштувань: SharedPreferences

> Завдання ЛР5: **п. 4** (збереження користувацьких даних на пристрої) — key–value частина.
> Результат: пакет `shared_preferences`, сервіс `AppPreferences`: останній email для входу, фільтри й сортування таблиць, кеш профілю. Дані переживають перезапуск. **Вигляд екранів не змінюється** — у макеті немає «Запам'ятати мене», тому все відбувається непомітно.

---

## Промпт для агента

```text
Крок 11. Додай пакет shared_preferences (flutter pub add shared_preferences) і збережи
налаштування користувача на пристрої. Нових елементів UI не додавай (їх немає в макеті).

1) lib/core/data/app_preferences.dart — обгортка над SharedPreferences:
   class AppPreferences {
     AppPreferences(this._prefs);
     static Future<AppPreferences> create() async =>
         AppPreferences(await SharedPreferences.getInstance());
     final SharedPreferences _prefs;
     // ключі — приватні константи з префіксом 'wpm.'
     String? get lastEmail;                      Future<void> setLastEmail(String? v);
     Map<String, String>? purchasesFilters(String uid);   // category, status, sortField, ascending
     Future<void> setPurchasesFilters(String uid, Map<String, String> v);
     String? claimsStatusFilter(String uid);     Future<void> setClaimsStatusFilter(String uid, String? v);
     String? profileJson(String uid);            Future<void> setProfileJson(String uid, String? json);
     Future<void> clearUser(String uid);         // усі ключі з цим uid
   }
   null → remove. Лише типи SharedPreferences (String/bool/int/double/List<String>);
   мапи й об'єкти — JSON-рядком (jsonEncode).

2) main.dart: final prefs = await AppPreferences.create(); до runApp;
   Provider<AppPreferences>.value(value: prefs).

3) Останній email: після УСПІШНОГО входу email/password — setLastEmail(email)
   (метод AuthController або маленький LoginPreferences-сервіс, не з build()).
   LoginScreen: у initState, якщо поле email порожнє, підставляє prefs.lastEmail.
   Пароль НЕ зберігати ніколи.

4) Фільтри: PurchasesController отримує необов'язковий AppPreferences.
   bindUser → відновити appliedQuery і draftQuery (category, status, sortField, ascending)
   з prefs; невідомі значення → за замовчуванням. applyFilters/toggleSort/resetFilters →
   зберегти. Пошуковий рядок НЕ зберігається (опиши чому). Аналогічно ClaimsController —
   статус-фільтр і напрям сортування за датою.

5) features/profile/data/shared_preferences_profile_cache.dart implements ProfileCache
   (крок 10) через AppPreferences.profileJson; битий JSON → null, не падати.
   Заміни InMemoryProfileCache у main.dart.

6) Тести test/core/data/app_preferences_test.dart (SharedPreferences.setMockInitialValues({})
   у setUp): кожен ключ, remove при null, clearUser видаляє лише ключі цього uid.
   Оновити тести контролерів: фільтри відновлюються з prefs.

flutter analyze, flutter test, docs/lab5/agent_log/step_11.md.
```

---

## Документація кроку

### SharedPreferences коротко
Key–value сховище для **невеликих простих** даних. Плагін використовує нативний механізм: `NSUserDefaults` (macOS/iOS), `SharedPreferences` (Android), `localStorage` (Web).
```dart
final prefs = await SharedPreferences.getInstance();
await prefs.setString('wpm.last_email', 'olena.koval@example.com');
final email = prefs.getString('wpm.last_email'); // null, якщо ключа немає
await prefs.remove('wpm.last_email');
```

### Що зберігаємо і чому
| Ключ | Значення | Навіщо |
|---|---|---|
| `wpm.last_email` | String | поле Email на екрані входу вже заповнене |
| `wpm.<uid>.purchases_filters` | JSON-рядок | категорія, статус гарантії, сортування таблиці покупок |
| `wpm.<uid>.claims_filters` | String | статус і сортування «Моїх звернень» |
| `wpm.<uid>.profile` | JSON-рядок | кеш профілю — показати одразу, навіть без мережі |

- **Ключі з `uid`** — налаштування різних користувачів на одному пристрої не змішуються; `clearUser(uid)` прибирає «хвости».
- **Пароль і токени не зберігаємо.** Сеанс відновлює Firebase Auth сам, тому `flutter_secure_storage` тут не потрібен. Для власного JWT він був би обов'язковим, бо SharedPreferences **не шифрує** дані.
- **Пошуковий рядок не зберігаємо** — це тимчасовий намір, а не налаштування.
- **Чому без UI.** У макеті немає «Запам'ятати мене» чи налаштувань, тому збереження відбувається непомітно — дизайн не змінюється.

### Навіщо обгортка `AppPreferences`
Ключі в одному місці, типізовані методи замість «магічних рядків», простий тест через `SharedPreferences.setMockInitialValues({})`.

### Обмеження (контрольні питання 5–6)
- Не для великих чи складних даних: усе вантажиться в пам'ять, немає запитів та індексів.
- Немає 100% гарантії запису при аварійному завершенні процесу.
- Тому **покупки і звернення** зберігаємо не тут, а у файлах (крок 12).

### Як перевірити
1. Увійдіть → вийдіть (або перезапустіть) → Email уже в полі.
2. «Покупки та гарантії» → «Електроніка» + «Фільтрувати», сортування за «ВАРТІСТЬ» → перезапуск → фільтр і сортування відновлені.
3. Профіль → перезапуск → фото й email з'являються одразу (з кешу).
4. (macOS) файл `~/Library/Containers/<bundle id>/Data/Library/Preferences/<bundle id>.plist` — ключі `flutter.wpm.*`.

### Що піде у звіт
- **Розділ 4.1** — `AppPreferences`, `SharedPreferencesProfileCache`, відновлення фільтрів у `PurchasesController.bindUser`.
- **Рис. 23** — екран входу з підставленим email після перезапуску.
- **Рис. 24** — відновлені фільтр і сортування покупок після перезапуску.
