import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../translations/app_translations.dart';

class LanguageService extends ChangeNotifier {
  static const String _languageKey = 'selected_language';

  // 🔥 Your original variable
  String _currentLanguage = 'en';

  // 🔥 Added variable for currentLanguageCode (fixes your error)
  String get currentLanguageCode => _currentLanguage;

  // Getter used in other screens
  String get currentLanguage => _currentLanguage;

  LanguageService() {
    _loadLanguage();
  }

  // 🔥 Load saved language (your original code)
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    _currentLanguage = prefs.getString(_languageKey) ?? 'en';
    notifyListeners();
  }

  // 🔥 Change language (your original code)
  Future<void> changeLanguage(String languageCode) async {
    if (_currentLanguage == languageCode) return;

    _currentLanguage = languageCode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, languageCode);
    notifyListeners();
  }

  // 🔥 Your original translation using app_translations.dart
  String translate(String key) {
    return AppTranslations.get(key, _currentLanguage);
  }

  // 🔥 Static method (your original)
  static Future<String> getSavedLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_languageKey) ?? 'en';
  }
}
