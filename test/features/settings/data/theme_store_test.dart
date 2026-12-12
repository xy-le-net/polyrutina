// test/features/settings/data/theme_store_test.dart
// Unit tests for ThemeStore: palette resolution under night / auto /
// custom rules, custom-form inversion between day and night, system
// brightness setter, color parsing helpers, applyThemeKey for
// theme.<name>.<role> keys, JSON round-trip, and the ensureThemes
// migration for missing built-ins. ThemeStore keeps no filesystem or
// Flutter binding dependency beyond Color, so the tests run in pure
// Dart.
//
// Color.value is deprecated in current Flutter; all comparisons go
// through Color.toARGB32(), which returns the same 32-bit ARGB integer
// the old accessor exposed.

import 'package:flutter/widgets.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Color;
import 'package:polyrutina/features/settings/data/theme_store.dart';

/// Palette equality helper: two maps are equal when they share keys and
/// each color has the same ARGB value. Avoids relying on Color equality
/// that would also compare `runtimeType`.
bool _sameColors(Map<String, Color> a, Map<String, Color> b) {
  if (a.length != b.length) return false;
  for (final k in a.keys) {
    if (b[k]?.toARGB32() != a[k]?.toARGB32()) return false;
  }
  return true;
}

void main() {
  group('parseColor and colorToHex', () {
    test('parseColor accepts #RRGGBB and RRGGBB', () {
      expect(parseColor('#FF0000')?.toARGB32(), 0xFFFF0000);
      expect(parseColor('00FF00')?.toARGB32(), 0xFF00FF00);
    });

    test('parseColor rejects a missing or malformed value', () {
      expect(parseColor(null), isNull);
      expect(parseColor(''), isNull);
      expect(parseColor('#12345'), isNull);
      expect(parseColor('#ZZZZZZ'), isNull);
    });

    test('colorToHex renders lowercase RRGGBB with a leading hash', () {
      const red = Color(0xFFFF0000);
      const green = Color(0xFF00FF00);
      expect(colorToHex(red), '#ff0000');
      expect(colorToHex(green), '#00ff00');
    });

    test('round-trip through parse and hex preserves the channel values', () {
      const original = Color(0xFF3F4D5A);
      final hex = colorToHex(original);
      final back = parseColor(hex);
      expect(back?.toARGB32(), original.toARGB32());
    });
  });

  group('default resolution', () {
    test('auto on and light system resolves to the day palette', () {
      final store = ThemeStore();
      store.ensureThemes();
      store.auto = true;
      store.systemBrightness = Brightness.light;
      store.resolve();
      // The day palette's bg is 0xFFD9D3C7 (built-in).
      expect(store.bg.toARGB32(), 0xFFD9D3C7);
    });

    test('auto on and dark system resolves to the night palette', () {
      final store = ThemeStore();
      store.ensureThemes();
      store.auto = true;
      store.systemBrightness = Brightness.dark;
      store.resolve();
      expect(store.bg.toARGB32(), 0xFF181D27);
    });

    test('night forces the night palette regardless of system brightness', () {
      final store = ThemeStore();
      store.ensureThemes();
      store.auto = false;
      store.night = true;
      store.systemBrightness = Brightness.light;
      store.resolve();
      expect(store.bg.toARGB32(), 0xFF181D27);
    });

    test('night off with auto off resolves to the day palette', () {
      final store = ThemeStore();
      store.ensureThemes();
      store.auto = false;
      store.night = false;
      store.systemBrightness = Brightness.dark;
      store.resolve();
      expect(store.bg.toARGB32(), 0xFFD9D3C7);
    });

    test('setting night on clears auto', () {
      final store = ThemeStore();
      store.auto = true;
      store.night = true;
      expect(store.auto, isFalse);
    });

    test('setting auto on clears night', () {
      final store = ThemeStore();
      store.night = true;
      store.auto = true;
      expect(store.night, isFalse);
    });
  });

  group('custom palette', () {
    test('custom + night returns the custom palette as stored', () {
      final store = ThemeStore();
      store.ensureThemes();
      store.customEnabled = true;
      store.night = true;
      store.resolve();
      // The default custom bg in night form is 0xFF3F4D5A.
      expect(store.bg.toARGB32(), 0xFF3F4D5A);
    });

    test('custom + day inverts the stored custom palette', () {
      final store = ThemeStore();
      store.ensureThemes();
      store.customEnabled = true;
      store.night = false;
      store.auto = false;
      store.resolve();
      // Inverting the custom palette maps bg <-> fg. The stored custom
      // fg is 0xFFB9B3A6, so the day bg should be that.
      expect(store.bg.toARGB32(), 0xFFB9B3A6);
    });
  });

  group('colorsForOpposite', () {
    test('returns the inverse of the current palette', () {
      final store = ThemeStore();
      store.ensureThemes();
      store.auto = true;
      store.systemBrightness = Brightness.light;
      store.resolve();
      final current = {
        'bg': store.bg,
        'bgsignal': store.bgsignal,
        'mid': store.mid,
        'fg': store.fg,
        'fgsignal': store.fgsignal,
      };
      final opposite = store.colorsForOpposite();
      expect(opposite, isNotNull);
      expect(opposite!['bg']!.toARGB32(), current['fg']!.toARGB32());
      expect(opposite['fg']!.toARGB32(), current['bg']!.toARGB32());
      expect(opposite['mid']!.toARGB32(), current['mid']!.toARGB32());
      expect(opposite['bgsignal']!.toARGB32(), current['fgsignal']!.toARGB32());
      expect(opposite['fgsignal']!.toARGB32(), current['bgsignal']!.toARGB32());
    });
  });

  group('applyThemeKey', () {
    test('applies theme.<name>.<role> keys', () {
      final store = ThemeStore();
      store.ensureThemes();
      final handled = store.applyThemeKey('theme.custom.bg', '#123456');
      expect(handled, isTrue);
      final custom = store.themes['custom']!;
      expect(custom['bg']!.toARGB32(), 0xFF123456);
    });

    test('ignores keys that do not start with theme.', () {
      final store = ThemeStore();
      store.ensureThemes();
      expect(store.applyThemeKey('scale', '1.4'), isFalse);
    });

    test('ignores keys with wrong segment count', () {
      final store = ThemeStore();
      store.ensureThemes();
      expect(store.applyThemeKey('theme.custom', '#000000'), isFalse);
      expect(store.applyThemeKey('theme.custom.bg.extra', '#000000'), isFalse);
    });

    test(
      'unknown roles are still handled (return true) but change nothing',
      () {
        final store = ThemeStore();
        store.ensureThemes();
        final before = Map<String, Color>.from(store.themes['custom']!);
        final handled = store.applyThemeKey('theme.custom.unknown', '#000000');
        expect(handled, isTrue);
        expect(_sameColors(before, store.themes['custom']!), isTrue);
      },
    );

    test('malformed colors are ignored', () {
      final store = ThemeStore();
      store.ensureThemes();
      final before = Map<String, Color>.from(store.themes['custom']!);
      final handled = store.applyThemeKey('theme.custom.bg', 'not-a-color');
      expect(handled, isTrue);
      expect(_sameColors(before, store.themes['custom']!), isTrue);
    });
  });

  group('ensureThemes', () {
    test('adds day, night, and custom when missing', () {
      final store = ThemeStore();
      expect(store.themes, isEmpty);
      store.ensureThemes();
      expect(store.themes.containsKey('day'), isTrue);
      expect(store.themes.containsKey('night'), isTrue);
      expect(store.themes.containsKey('custom'), isTrue);
    });

    test('a second call is a no-op', () {
      final store = ThemeStore();
      store.ensureThemes();
      final count = store.themes.length;
      store.ensureThemes();
      expect(store.themes.length, count);
    });
  });

  group('JSON round-trip', () {
    test('toJson and parseThemes preserve colors', () {
      final store = ThemeStore();
      store.ensureThemes();
      final before = {
        for (final e in store.themes.entries)
          e.key: Map<String, Color>.from(e.value),
      };
      final json = store.toJson();
      final rebuilt = ThemeStore();
      rebuilt.parseThemes(json);
      for (final key in before.keys) {
        expect(_sameColors(before[key]!, rebuilt.themes[key]!), isTrue);
      }
    });

    test('toFlatStrings emits one entry per theme.role pair', () {
      final store = ThemeStore();
      store.ensureThemes();
      final flat = store.toFlatStrings();
      // Three built-in themes, five roles each.
      expect(flat.length, 15);
      expect(flat.containsKey('theme.day.bg'), isTrue);
      expect(flat.containsKey('theme.custom.fgsignal'), isTrue);
    });
  });

  group('invert helper', () {
    test('swaps bg/fg and bgsignal/fgsignal, keeps mid', () {
      const c = <String, Color>{
        'bg': Color(0xFF010203),
        'bgsignal': Color(0xFF040506),
        'mid': Color(0xFF070809),
        'fg': Color(0xFF0A0B0C),
        'fgsignal': Color(0xFF0D0E0F),
      };
      final inv = ThemeStore.invert(c);
      expect(inv['bg']!.toARGB32(), c['fg']!.toARGB32());
      expect(inv['fg']!.toARGB32(), c['bg']!.toARGB32());
      expect(inv['mid']!.toARGB32(), c['mid']!.toARGB32());
      expect(inv['bgsignal']!.toARGB32(), c['fgsignal']!.toARGB32());
      expect(inv['fgsignal']!.toARGB32(), c['bgsignal']!.toARGB32());
    });
  });
}
