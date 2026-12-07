import 'package:material_ui/material_ui.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:provider/provider.dart';
import 'package:warranty_and_purchase_manager/core/routes/app_router.dart';
import 'package:warranty_and_purchase_manager/core/core.dart';
import 'package:warranty_and_purchase_manager/core/features/auth/presentation/auth_gate.dart';
import 'package:warranty_and_purchase_manager/core/theme/theme_controller.dart';
import 'package:warranty_and_purchase_manager/core/config/app_config.dart';


/// Кореневий віджет застосунку «Менеджер гарантій і покупок».
/// test comment
class WarrantyManagerApp extends StatelessWidget {
  const WarrantyManagerApp({super.key});

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final bool isDark = context.watch<ThemeController>().isDark;
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: AppConfig.displayName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      initialRoute: AppRoutes.login,
      onGenerateRoute: AppRouter.onGenerateRoute,
      navigatorObservers: [
        FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance),
      ],
      builder: (context, child) {
        // Keep dependencies that still use Flutter's legacy Material types
        // compatible while they migrate to package:material_ui.
        // ignore: deprecated_member_use
        return MaterialUiCompatibilityBridge(
          child: AuthGate(
            navigatorKey: navigatorKey,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
