// Back/Escape dispatcher: handlers are tried from the top of the stack;
// the first one that returns true consumes the gesture. When the stack
// is empty, `dispatch` returns false and the caller decides (minimize
// the window on desktop, leave the app on Android).

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

/// A single back handler. Returning true means the gesture was handled
/// and must not fall through to lower handlers.
typedef BackHandler = bool Function();

/// App-wide dispatcher; all back/Escape paths go through it.
final BackDispatcher backDispatcher = BackDispatcher();

class BackDispatcher {
  final List<BackHandler> _stack = [];

  bool get isEmpty => _stack.isEmpty;
  bool get isNotEmpty => _stack.isNotEmpty;
  int get length => _stack.length;

  void push(BackHandler handler) {
    _stack.add(handler);
  }

  void remove(BackHandler handler) {
    _stack.remove(handler);
  }

  bool dispatch() {
    while (_stack.isNotEmpty) {
      final handler = _stack.last;
      bool handled;
      try {
        handled = handler();
      } catch (error, stackTrace) {
        debugPrint('Back handler failed: $error\n$stackTrace');
        handled = false;
      }
      if (handled) return true;
      // A handler that did not consume may have been removed by itself;
      // drop it only if it is still the top to avoid a spin.
      if (_stack.isNotEmpty && identical(_stack.last, handler)) {
        return false;
      }
    }
    return false;
  }

  void clear() => _stack.clear();
}

/// Default fallback when no handler consumed the back gesture:
/// minimize the window on desktop, leave the app on Android.
Future<void> exitAppFallback() async {
  if (Platform.isAndroid) {
    await SystemNavigator.pop();
    return;
  }
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    try {
      await windowManager.minimize();
    } catch (error, stackTrace) {
      debugPrint('Window minimize failed: $error\n$stackTrace');
    }
  }
}