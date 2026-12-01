import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/export_import/presentation/rubka_tab.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

import '../../../support/provider_scope_helpers.dart';

void main() {
  testWidgets('rubka block title follows expanded and collapsed styles', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 1500);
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
              child: PultScope(state: pultState, child: const RubkaTab()),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.getSize(find.byType(Slider).first).width, greaterThan(600));

    final titleFinder = find.text(i18n.t('block.appearance'));
    var title = tester.widget<Text>(titleFinder);
    expect(title.style?.color, bort.fgsignal);
    expect(
      title.style?.fontSize,
      BortMetrics.fontSizeForSide(32, BortTextRole.caption),
    );
    final collapsedTitle = tester.widget<Text>(
      find.text(i18n.t('block.interface')),
    );
    expect(collapsedTitle.style?.color, bort.fgsignal);
    expect(
      collapsedTitle.style?.fontSize,
      BortMetrics.fontSizeForSide(32, BortTextRole.header),
    );

    bort.blockAppearance = false;
    bort.notifyListeners();
    await tester.pump();

    title = tester.widget<Text>(titleFinder);
    expect(
      title.style?.fontSize,
      BortMetrics.fontSizeForSide(32, BortTextRole.header),
    );
    expect(tester.takeException(), isNull);
  });
}
