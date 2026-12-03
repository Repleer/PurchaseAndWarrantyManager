import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:warranty_and_purchase_manager/app.dart';
import 'package:warranty_and_purchase_manager/core/features/analytics/data/analytics_service.dart';
import 'package:warranty_and_purchase_manager/core/features/auth/application/auth_controller.dart';
import 'package:warranty_and_purchase_manager/core/features/auth/data/auth_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/crashlytics/data/crashlytics_service.dart';
import 'package:warranty_and_purchase_manager/core/features/purchases/data/purchase_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/purchases/application/purchases_controller.dart';
import 'package:warranty_and_purchase_manager/core/features/purchases/data/local_file_purchase_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/purchases/data/firestore_purchase_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/claims/data/claim_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/claims/application/claims_controller.dart';
import 'package:warranty_and_purchase_manager/core/features/claims/data/local_file_claim_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/claims/data/firestore_claim_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/categories/data/category_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/profile/data/user_profile_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/data/file_picker_service.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/data/file_storage_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/storage/data/supabase_file_storage_repository.dart';
import 'package:warranty_and_purchase_manager/core/features/claims/data/warranty_verification_service.dart';
import 'package:warranty_and_purchase_manager/core/features/profile/application/profile_controller.dart';
import 'package:warranty_and_purchase_manager/core/features/profile/data/profile_cache.dart';
import 'package:warranty_and_purchase_manager/core/features/profile/data/shared_preferences_profile_cache.dart';
import 'package:warranty_and_purchase_manager/core/data/app_preferences.dart';
import 'package:warranty_and_purchase_manager/core/data/json_file_store.dart';
import 'package:warranty_and_purchase_manager/core/theme/theme_controller.dart';
import 'package:warranty_and_purchase_manager/core/features/notifications/data/push_notification_service.dart';
import 'package:warranty_and_purchase_manager/firebase_options.dart';
import 'package:warranty_and_purchase_manager/core/config/app_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);

  final bool useCrashlytics =
      !kIsWeb &&
      {
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }.contains(defaultTargetPlatform);
  final CrashlyticsService crashlyticsService;
  if (useCrashlytics) {
    final FirebaseCrashlytics crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(true);
    FlutterError.onError = crashlytics.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      unawaited(crashlytics.recordError(error, stack, fatal: true));
      return true;
    };
    crashlyticsService = CrashlyticsService.firebase(crashlytics);
  } else {
    crashlyticsService = CrashlyticsService.sentry();
  }

  final FirebaseAuthRepository authRepository = FirebaseAuthRepository(
    FirebaseAuth.instance,
    GoogleSignIn.instance,
  );
  final AnalyticsService analytics = AnalyticsService(
    FirebaseAnalytics.instance,
  );
  final JsonFileStore fileStore = JsonFileStore();
  if (kDebugMode && AppConfig.enableLogging) {
    debugPrint('Середовище застосунку: ${AppConfig.environment}');
    final String basePath = (await fileStore.baseDirectory()).path;
    debugPrint('Каталог локальних даних: $basePath/users');
  }
  // ЛР6: Cloud Firestore з локальним кешем (офлайн-режим + синхронізація).
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  firestore.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  // Локальні JSON-репозиторії з ЛР5 лишаються джерелом одноразового
  // перенесення даних у хмару для кожного акаунта.
  final LocalFilePurchaseRepository localPurchases =
      LocalFilePurchaseRepository(fileStore);
  final LocalFileClaimRepository localClaims = LocalFileClaimRepository(
    fileStore,
  );
  final PurchaseRepository purchaseRepository = FirestorePurchaseRepository(
    firestore,
    initialData: (uid) => localPurchases.fetchAll(userId: uid),
  );
  final ClaimRepository claimRepository = FirestoreClaimRepository(
    firestore,
    initialData: (uid) => localClaims.fetchAll(userId: uid),
  );
  final UserProfileRepository profileRepository =
      FirestoreUserProfileRepository(firestore);
  final CategoryRepository categoryRepository = FirestoreCategoryRepository(
    firestore,
  );
  final FileStorageRepository fileStorage = SupabaseFileStorageRepository();
  const FilePickerService filePicker = PlatformFilePickerService();
  final WarrantyVerificationService warrantyVerificationService =
      MockWarrantyVerificationService();
  final AppPreferences prefs = await AppPreferences.create();
  final ProfileCache profileCache = SharedPreferencesProfileCache(prefs);
  final PushNotificationService pushNotifications = PushNotificationService(
    firestore,
  );
  await pushNotifications.initialize();

  final Widget application = MultiProvider(
    providers: [
      Provider<AuthRepository>.value(value: authRepository),
      Provider<AppPreferences>.value(value: prefs),
      Provider<PushNotificationService>.value(value: pushNotifications),
      ChangeNotifierProvider<ThemeController>(
        create: (_) => ThemeController(prefs),
      ),
      Provider<AnalyticsService>.value(value: analytics),
      Provider<PurchaseRepository>.value(value: purchaseRepository),
      Provider<UserProfileRepository>.value(value: profileRepository),
      Provider<CategoryRepository>.value(value: categoryRepository),
      Provider<FileStorageRepository>.value(value: fileStorage),
      Provider<FilePickerService>.value(value: filePicker),
      ChangeNotifierProvider<PurchasesController>(
        create: (ctx) => PurchasesController(
          ctx.read<PurchaseRepository>(),
          preferences: ctx.read<AppPreferences>(),
          storage: ctx.read<FileStorageRepository>(),
        ),
      ),
      Provider<ClaimRepository>.value(value: claimRepository),
      Provider<WarrantyVerificationService>.value(
        value: warrantyVerificationService,
      ),
      Provider<ProfileCache>.value(value: profileCache),
      ChangeNotifierProvider<ProfileController>(
        create: (ctx) => ProfileController(
          ctx.read<AuthRepository>(),
          ctx.read<ProfileCache>(),
          analytics: ctx.read<AnalyticsService>(),
          profileRepository: ctx.read<UserProfileRepository>(),
          storage: ctx.read<FileStorageRepository>(),
          picker: ctx.read<FilePickerService>(),
        ),
      ),
      ChangeNotifierProvider<ClaimsController>(
        create: (ctx) => ClaimsController(
          ctx.read<ClaimRepository>(),
          ctx.read<WarrantyVerificationService>(),
          preferences: ctx.read<AppPreferences>(),
          storage: ctx.read<FileStorageRepository>(),
        ),
      ),
      Provider<CrashlyticsService>.value(value: crashlyticsService),
      ChangeNotifierProvider<AuthController>(
        create: (_) =>
            AuthController(authRepository, analytics, preferences: prefs),
      ),
    ],
    child: const WarrantyManagerApp(),
  );

  if (useCrashlytics) {
    runApp(application);
  } else {
    await SentryFlutter.init((options) {
      options.dsn = const String.fromEnvironment('SENTRY_DSN');
    }, appRunner: () => runApp(application));
  }
}
