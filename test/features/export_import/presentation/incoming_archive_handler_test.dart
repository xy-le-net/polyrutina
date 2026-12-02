import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/export_import/application/providers.dart';
import 'package:polyrutina/features/export_import/presentation/incoming_archive_handler.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

void main() {
  testWidgets(
    'handles a pending archive while the data section is not mounted',
    (tester) async {
      final i18n = await tester.runAsync(() => I18n.load('en'));
      expect(i18n, isNotNull);
      final loadedI18n = i18n!;
      const archivePath = 'missing-incoming-test-archive.zip';
      final bort = OperationalLayer();
      final pultState = PultState();
      final container = ProviderContainer(
        overrides: [
          i18nProvider.overrideWith(() => _TestI18nController(loadedI18n)),
          operationalLayerProvider.overrideWith((ref) => bort),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(pultState.dispose);

      container.read(incomingArchivePathsProvider.notifier).state = [
        archivePath,
      ];

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: PultScope(
            state: pultState,
            child: const MaterialApp(
              home: IncomingArchiveHandler(
                child: Text('Collapsed data section'),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Collapsed data section'), findsOneWidget);
      expect(find.text(loadedI18n.t('import.empty')), findsOneWidget);
      expect(container.read(incomingArchivePathsProvider), isEmpty);

      await tester.tap(find.text(loadedI18n.t('common.ok')));
      await tester.pumpAndSettle();
    },
  );
}

class _TestI18nController extends I18nController {
  _TestI18nController(this.i18n);

  final I18n i18n;

  @override
  I18n? build() => i18n;
}
