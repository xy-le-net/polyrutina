// test/argen_smoke_test.dart — the full generation → cross-check chain.
//
// ORDERING MATTERS: all setUpAll callbacks run before any test, in
// registration order. So the argen generation lives in THIS file's
// setUpAll (registered first), and tools/dlo_smoke_test.dart's main()
// is called after it — its own setUpAll (reading gen-param.json) is
// registered second and therefore runs after the data exists.
//
// Usage:
//   flutter test test/argen_smoke_test.dart
import 'package:flutter_test/flutter_test.dart';

import '../tools/argen.dart' as argen;
import '../tools/dlo_smoke_test.dart' as dlo;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Phase 1: generate the dataset into polyx_test/ — the location the
  // dlo cross-checks expect (polyrutina.sqlite, report.md, exports/).
  setUpAll(() async {
    final report = await argen.runArgen(outDir: 'polyx_test');

    expect(report['timeline']['journalRows'], greaterThan(0));

    final dloActual = report['dlo_actual'] as Map;
    for (final entry in (report['errors'] as Map).entries) {
      expect(
        dloActual[entry.key],
        entry.value,
        reason: 'DLO count mismatch for "${entry.key}"',
      );
    }
  });

  // Phase 2: registers the dlo cross-checks (report.md vs SQLite vs
  // ZIP vs gen-param.json, DLO encode round-trip). Their setUpAll will
  // run right after the one above, with the files already in place.
  dlo.main();
}
