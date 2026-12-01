import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/presentation/rubka_appearance.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

import '../../../support/provider_scope_helpers.dart';

void main() {
  testWidgets('scale slider does not snap to the maximum while dragging', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 1200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final bort = OperationalLayer()..blockAppearance = true;
    final pultState = PultState();
    final i18n = await I18n.load('en');
    addTearDown(pultState.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BortScope(
            bort: bort,
            child: I18nScope(
              i18n: i18n,
              child: PultScope(
                state: pultState,
                child: const RubkaAppearance(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final sliderFinder = find.byType(Slider);
    expect(tester.getSize(sliderFinder).width, greaterThan(600));
    final initialValue = bort.scale;
    final gesture = await tester.startGesture(tester.getCenter(sliderFinder));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(10, 0));
      await tester.pump();
    }

    final selectedValue = tester.widget<Slider>(sliderFinder).value;
    expect(selectedValue, greaterThan(initialValue));
    expect(selectedValue, lessThan(OperationalLayer.maxScale));
    expect(bort.scale, closeTo(selectedValue, 0.001));

    await gesture.up();
    await tester.pumpAndSettle();

    expect(bort.scale, greaterThan(initialValue));
    expect(bort.scale, lessThan(OperationalLayer.maxScale));
    expect(tester.takeException(), isNull);
  });
}
