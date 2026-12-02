// Shared by interface settings and confirmation pults for platform haptics.

import 'package:flutter/services.dart';

Future<void> triggerHapticFeedback(int intensity) {
  switch (intensity) {
    case 0:
      return HapticFeedback.lightImpact();
    case 2:
      return HapticFeedback.heavyImpact();
    default:
      return HapticFeedback.mediumImpact();
  }
}
