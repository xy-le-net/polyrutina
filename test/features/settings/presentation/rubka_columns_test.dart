import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/features/settings/presentation/rubka_columns.dart';

void main() {
  testWidgets('left-handed mode swaps the 3:1 columns', (tester) async {
    Future<Rect> contentRect(bool rightHanded) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: rightHanded
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: SizedBox(
                width: 400,
                height: 50,
                child: RubkaColumns(
                  side: 32,
                  rightHanded: rightHanded,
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

    // Left-handed mode swaps the columns; alignments stay put, so
    // under RTL the pult lands on the left and the label on the right
    // — both hugging the central gap.
    final leftHandedContent = await contentRect(true);
    final leftHandedControls = tester.getRect(
      find.byKey(const ValueKey('controls')),
    );
    expect(leftHandedContent.left, greaterThan(leftHandedControls.left));
  });
}
