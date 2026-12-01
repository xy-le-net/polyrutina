import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/features/settings/presentation/rubka_columns.dart';

void main() {
  testWidgets('left-handed mode mirrors the 3:1 columns and their alignment', (
    tester,
  ) async {
    Future<Rect> contentRect(bool leftHanded) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: leftHanded
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: SizedBox(
                width: 400,
                height: 50,
                child: RubkaColumns(
                  side: 32,
                  leftHanded: leftHanded,
                  content: const SizedBox(
                    key: ValueKey('content'),
                    width: 20,
                    height: 20,
                  ),
                  controls: const SizedBox(
                    key: ValueKey('controls'),
                    width: 20,
                    height: 20,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return tester.getRect(find.byKey(const ValueKey('content')));
    }

    final rightHandedContent = await contentRect(false);
    final rightHandedControls = tester.getRect(
      find.byKey(const ValueKey('controls')),
    );
    expect(rightHandedContent.left, lessThan(rightHandedControls.left));

    final leftHandedContent = await contentRect(true);
    final leftHandedControls = tester.getRect(
      find.byKey(const ValueKey('controls')),
    );
    expect(leftHandedContent.left, greaterThan(leftHandedControls.left));
  });
}
