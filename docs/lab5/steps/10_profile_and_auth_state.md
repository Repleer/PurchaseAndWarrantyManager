# Крок 10. Стан профілю (`ProfileController`) і стан авторизації

> Завдання ЛР5: **п. 3.1** (реєстрація та логін через менеджер стану) і **п. 3.2** (завантаження та редагування профілю).
> Результат: дані профілю завантажуються і змінюються через контролер; авторизація (Provider, ЛР4) приведена до того ж стилю. Кеш профілю поки **в пам'яті** — на пристрій його перенесе крок 11.

---

## Промпт для агента

```text
Крок 10. Додай ProfileController і впорядкуй використання AuthController в UI.
Верстку профілю (крок 06) і екранів входу не змінюй.

1) features/profile/data/profile_cache.dart:
   abstract interface class ProfileCache {
     Future<UserProfile?> read(String uid);
     Future<void> write(UserProfile profile);
     Future<void> clear(String uid);
   }
   + InMemoryProfileCache.

2) features/profile/application/profile_controller.dart (ChangeNotifier):
   залежності: AuthRepository (наявний), ProfileCache,
     UserProfile? Function()? currentProfileReader (для тестів; за замовчуванням —
     мапер fromFirebaseUser(repo.currentUser)).
   стан: LoadStatus status, UserProfile? profile, bool isOffline (показано з кешу),
     bool isSaving, String? errorMessage, String? successMessage.
   bindUser(String? uid): null → reset; інакше load().
   load(): спершу cache.read(uid) → якщо є, показати одразу (isOffline=true, ready);
     потім актуальні дані з Firebase → profile, isOffline=false, cache.write.
   updatePhoto(String httpsUrl): AuthRepository.updatePhotoUrl → оновити profile і кеш →
     successMessage 'Зміни профілю збережено.'; AuthFailure → errorMessage.
   Зміна пароля лишається в AuthController (ЛР4) — не дублюй.

3) main.dart: Provider<ProfileCache>(InMemoryProfileCache), ChangeNotifierProvider
   <ProfileController>; AuthGate._bindSession(uid) — також profile.bindUser(uid).

4) ProfileScreen:
   - ліва картка (аватар, email) — Consumer<ProfileController> лише навколо неї;
   - діалог «Оновити фото» викликає profileController.updatePhoto (замість прямого
     виклику AuthController.updatePhotoUrl, якщо він є) — кнопка «Зберегти» діалогу з
     індикатором через context.select(isSaving);
   - зелений банер «Зміни профілю збережено.» показуй з successMessage
     ProfileController (фото) або з успіху AuthController.changePassword (пароль);
   - якщо isOffline — маленька примітка під email «Показано збережені дані».
   - бокове меню / головна, якщо показують ім'я чи аватар, — беруть їх з ProfileController.

5) Авторизація (п. 3.1) — AuthController НЕ переписуй, лише перевір і вирівняй:
   - Login/Register/ForgotPassword: дії — context.read<AuthController>();
     стан кнопок — context.select<AuthController, bool>((c) => c.isLoading)
     (заміни context.watch, якщо він бере лише isLoading);
   - повідомлення про помилку — context.select((c) => c.failureMessage);
   - перехід після входу робить AuthGate — так і лиши.
   Опиши в agent_log, що змінено в auth-екранах.

6) Тести profile_controller_test.dart: фейковий AuthRepository (implements, лише потрібні
   методи) + InMemoryProfileCache + currentProfileReader: load спершу віддає кеш, потім
   свіжі дані; updatePhoto оновлює кеш; AuthFailure → errorMessage.

flutter analyze, flutter test, docs/lab5/agent_log/step_10.md.
```

---

## Документація кроку

### Профіль = Firebase + кеш
```
                  ┌── AuthRepository (Firebase Auth): uid, email, ім'я, фото, дата, провайдери
ProfileController ┤
                  └── ProfileCache: останній завантажений профіль (для показу без мережі)
```
`load()` працює за схемою **«спершу кеш, потім мережа»**: профіль з'являється миттєво з кешу, а коли прийдуть свіжі дані з Firebase — тихо оновлюється. Зараз кеш у пам'яті (після перезапуску порожній), на кроці 11 — SharedPreferences.

### Редагування профілю
У макеті редагування профілю — це **оновлення фото** і **зміна пароля**. Фото тепер іде через `ProfileController.updatePhoto` (стан `isSaving`, повідомлення, оновлення кешу). Пароль лишився в `AuthController` з ЛР4 — дублювати логіку не потрібно, а банер «Зміни профілю збережено.» спільний для обох дій.

### Авторизація як керований стан (п. 3.1)
| Елемент | Роль |
|---|---|
| `AuthController extends ChangeNotifier` | `AuthStatus {initial, loading, success, failure}`, `failureMessage` |
| `_run(action)` | loading → виклик репозиторію → success/failure → `notifyListeners()` |
| `ChangeNotifierProvider<AuthController>` у `main.dart` | надає контролер усьому дереву |
| `context.select((c) => c.isLoading)` на екрані входу | блокування кнопки «Увійти» та індикатор |
| `AuthGate` (`StreamBuilder` над `authStateChanges`) | одноразова дія — навігація + `_bindSession(uid)`; аналог `BlocListener` |

`select` замість `watch`: екран перебудовується лише при зміні `isLoading`, а не при будь-якій зміні контролера (контрольне питання 15).

### Як перевірити
- Профіль → «Оновити фото» → оберіть зображення → «Зберегти»: індикатор, потім банер «Зміни профілю збережено.» і нове фото; аватар оновився і в інших місцях.
- Зміна пароля → той самий банер.
- Вхід з неправильним паролем → кнопка блокується під час запиту, потім помилка.
- Перезапуск → профіль на мить порожній (кеш у пам'яті) — це виправить крок 11.

### Що піде у звіт
- **Розділ 3.1** — фрагмент `AuthController` (`_run`, `signIn`) + використання на `LoginScreen`.
- **Рис. 16** — вхід: стан завантаження / помилка.
- **Розділ 3.2** — `ProfileController` (`load`, `updatePhoto`) + `Consumer` на `ProfileScreen`.
- **Рис. 17** — профіль після оновлення фото з банером «Зміни профілю збережено.»
