import 'package:material_ui/material_ui.dart';
import 'package:warranty_and_purchase_manager/core/core.dart';

/// Світла тема застосунку (прототип виконано у світлій темі).
abstract final class AppTheme {
  static ThemeData get light {
    final ThemeData base = ThemeData(
      useMaterial3: true,
      // Якщо шрифт Inter не підключено, використовується системний шрифт macOS.
      fontFamily: 'Inter',
      fontFamilyFallback: const ['SF Pro Text', '.AppleSystemUIFont'],
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        surface: AppColors.surface,
      ),
      scaffoldBackgroundColor: AppColors.background,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        width: 480,
      ),
    );
  }

  static ThemeData get dark {
    final ThemeData base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      fontFamilyFallback: const ['SF Pro Text', '.AppleSystemUIFont'],
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.dark,
        primary: AppColors.primary,
        surface: const Color(0xFF182235),
      ),
      scaffoldBackgroundColor: const Color(0xFF101827),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: const Color(0xFFF7F9FC),
        displayColor: const Color(0xFFF7F9FC),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        width: 480,
      ),
    );
  }
}
