import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/presentation/rubka_interface.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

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
      BortScope(
        bort: bort,
        child: I18nScope(
          i18n: i18n,
          child: PultScope(
            state: pultState,
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: RubkaInterface(onSet: bort.set),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final hapticsPult = find.byWidgetPredicate(
      (widget) => widget is Pult && widget.spec.id == 'haptics',
    );
    expect(
      find.descendant(of: hapticsPult, matching: find.text('2')),
      findsOneWidget,
    );
    await tester.tap(hapticsPult);
    await tester.pump();

    expect(bort.haptics, isTrue);
    expect(
      hapticCalls.where(
        (call) =>
            call.method == 'HapticFeedback.vibrate' &&
            call.arguments == 'HapticFeedbackType.mediumImpact',
      ),
      hasLength(1),
    );

    await tester.longPress(hapticsPult);
    await tester.pumpAndSettle();
    expect(find.text('soft'), findsOneWidget);
    expect(find.text('normal'), findsOneWidget);
    expect(find.text('strong'), findsOneWidget);
    await tester.tap(find.text('soft'));
    await tester.pump();

    expect(bort.hapticIntensity, 0);
    expect(
      find.descendant(of: hapticsPult, matching: find.text('1')),
      findsOneWidget,
    );
    expect(
      hapticCalls.where(
        (call) =>
            call.method == 'HapticFeedback.vibrate' &&
            call.arguments == 'HapticFeedbackType.lightImpact',
      ),
      hasLength(1),
    );

    await tester.longPress(hapticsPult);
    await tester.pumpAndSettle();
    await tester.tap(find.text('strong'));
    await tester.pump();

    expect(bort.hapticIntensity, 2);
    expect(
      find.descendant(of: hapticsPult, matching: find.text('3')),
      findsOneWidget,
    );
    expect(
      hapticCalls.where(
        (call) =>
            call.method == 'HapticFeedback.vibrate' &&
            call.arguments == 'HapticFeedbackType.heavyImpact',
      ),
      hasLength(1),
    );

    await tester.tap(hapticsPult);
    await tester.pump();

    expect(bort.haptics, isFalse);
    expect(
      hapticCalls.where((call) => call.method == 'HapticFeedback.vibrate'),
      hasLength(3),
    );
  });
}
