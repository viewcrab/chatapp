import 'package:flutter/material.dart';

class LocaleProvider with ChangeNotifier {
  Locale _locale = const Locale('zh', 'CN'); // 默认中文

  Locale get locale => _locale;

  void setLocale(Locale newLocale) {
    if (_locale != newLocale) {
      _locale = newLocale;
      notifyListeners(); // 通知所有监听者（如UI）重建
    }
  }

  // 支持的语言列表
  static final List<Map<String, dynamic>> supportedLanguages = [
    {'name': '中文', 'locale': const Locale('zh', 'CN')},
    {'name': 'English', 'locale': const Locale('en', 'US')},
  ];
}