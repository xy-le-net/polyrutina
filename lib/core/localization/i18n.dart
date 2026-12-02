// Loads locale dictionaries from assets for localized UI consumers.

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class I18n {
  final Map<String, Map<String, String>> _data;
  final String lang;

  static Future<Map<String, Map<String, String>>>? _dictionaryFuture;

  I18n._(this._data, this.lang);

  // Load the dictionary. `lang` is «ru» or «en». Other languages are
  // added to the JSON without touching the code.
  static Future<I18n> load(String lang) async {
    final future = _dictionaryFuture ??= _loadDictionary();
    final data = await future;
    return I18n._(data, lang);
  }

  static Future<Map<String, Map<String, String>>> _loadDictionary() async {
    try {
      final raw = await rootBundle.loadString('assets/i18n.json');
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded.map(
          (k, v) => MapEntry(k, Map<String, String>.from(v as Map)),
        );
      }
      debugPrint('i18n.json is not a JSON object');
    } catch (e) {
      debugPrint('Failed to load i18n.json: $e');
    }
    return {'ru': {}, 'en': {}};
  }

  // String by key. If the key is missing in the current language, the
  // English one is used, then the key itself.
  String t(String key) {
    return _data[lang]?[key] ?? _data['en']?[key] ?? key;
  }
}
