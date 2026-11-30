import 'package:flutter/foundation.dart';

import '../data/app_preferences.dart';

/// Глобальний стан світлої/темної теми застосунку.
class ThemeController extends ChangeNotifier {
  ThemeController(this._preferences)
    : isDark = _preferences?.darkTheme ?? false;

  final AppPreferences? _preferences;
  bool isDark;

  Future<void> setDark(bool value) async {
    if (isDark == value) return;
    isDark = value;
    notifyListeners();
    await _preferences?.setDarkTheme(value);
  }
}
