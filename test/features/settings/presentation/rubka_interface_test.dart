import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/presentation/rubka_interface.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';

import '../../../support/provider_scope_helpers.dart';

void main() {
  testWidgets('enabling haptic feedback vibrates immediately', (tester) async {
    final bort = OperationalLayer()..haptics = false;
    final pultState = PultState();
    final i18n = await I18n.load('en');
    addTearDown(pultState.dispose);

    final hapticCalls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          hapticCalls.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: BortScope(
              bort: bort,
              child: I18nScope(
                i18n: i18n,
                child: PultScope(
                  state: pultState,
                  child: RubkaInterface(
                    onSet: (key, value) {
                      if (key == 'haptics') bort.haptics = value == 'true';
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final hapticsTick = find.byWidgetPredicate(
      (widget) => widget is PultTick && widget.id == 'bool_haptics',
    );
    await tester.tap(hapticsTick);
    await tester.pump();

    expect(bort.haptics, isTrue);
    expect(
      hapticCalls.where((call) => call.method == 'HapticFeedback.vibrate'),
      hasLength(1),
    );
  });
}
