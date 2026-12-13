import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/presentation/rubka_interface.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

import '../../../support/provider_scope_helpers.dart';

void main() {
  testWidgets('language menu exposes choices from the current-language pult', (
    tester,
  ) async {
    final bort = OperationalLayer()..lang = 'ru';
    final pultState = PultState();
    final i18n = await I18n.load('ru');
    addTearDown(pultState.dispose);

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
                  child: RubkaInterface(onSet: (key, value) {}),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final currentLanguagePult = find.byWidgetPredicate(
      (widget) => widget is Pult && widget.spec.id == 'lang_current',
    );
    expect(currentLanguagePult, findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Pult && widget.spec.id.startsWith('lang_'),
      ),
      findsOneWidget,
    );

    final options = tester
        .widget<Pult>(currentLanguagePult)
        .spec
        .subsBuilder!();
    // Four languages now: Russian, English, Latin and Chinese. The
    // current one is selected; the rest are not. Labels come from the
    // `lang.<code>` entries, which are language-agnostic for the four
    // native names.
    expect(options.map((option) => option.label), [
      'Русский',
      'English',
      'Latina',
      '中文',
    ]);
    expect(options.map((option) => option.selected), [
      true,
      false,
      false,
      false,
    ]);
  });
}
