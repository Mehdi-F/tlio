import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/constants.dart';

enum AppThemeMode { light, dark, auto }

class SettingsProvider extends ChangeNotifier {
  static const _themeModeKey = 'settings_theme_mode';
  static const _languageKey = 'settings_language';
  static const _listKey = 'books_as_list';

  AppThemeMode _themeMode = AppThemeMode.auto;
  String _language = 'fr';
  bool _booksAsList = false;

  AppThemeMode get themeMode => _themeMode;
  String get language => _language;

  /// Books shown as a list instead of on their shelves.
  bool get booksAsList => _booksAsList;

  SettingsProvider() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _themeMode = AppThemeMode.values[prefs.getInt(_themeModeKey) ?? 2];
    _language = prefs.getString(_languageKey) ?? 'fr';
    _booksAsList = prefs.getBool(_listKey) ?? false;
    notifyListeners();
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    _themeMode = mode;
    // Notify before persisting: the UI only needs the in-memory value, and
    // waiting on SharedPreferences first is what made the change lag or,
    // if anything threw on the way, never apply at all.
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_themeModeKey, mode.index);
  }

  Future<void> setBooksAsList(bool value) async {
    _booksAsList = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_listKey, value);
  }

  Future<void> setLanguage(String lang) async {
    if (!AppConstants.supportedLanguages.contains(lang)) {
      throw ArgumentError('Unsupported language: $lang. Supported: ${AppConstants.supportedLanguages.join(", ")}');
    }
    _language = lang;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, lang);
  }
}
