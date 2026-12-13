import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/core/application/ticker.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/fields/application/field_repository.dart';
import 'package:polyrutina/features/fields/application/providers.dart';
import 'package:polyrutina/features/routines/application/providers.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/application/routine_repository.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/routines/presentation/routine_plate.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/shared/presentation/widgets/block.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';
import 'package:polyrutina/features/routines/presentation/timer_text.dart';
import 'package:polyrutina/features/traces/application/providers.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/features/traces/application/trace_repository.dart';

void main() {
  testWidgets('completion pult replaces the routine ticker until a slot runs', (
    tester,
  ) async {
    final routine = Routine.create(1, at: 100);
    final app = await _routinePlateApp(routine);
    addTearDown(app.dispose);

    await tester.pumpWidget(app.widget);
    expect(find.byType(TimerText), findsNothing);
    expect(find.byType(PultTick), findsOneWidget);
    expect(_findPult('list_complete_1'), findsOneWidget);
    expect(_findPult('routine_1'), findsNothing);

    routine.startBlockAt(
      RoutineBlock.work,
      DateTime.now().millisecondsSinceEpoch ~/ 1000 - 5,
    );
    app.notifyListeners();
    await tester.pump();
    expect(find.byType(TimerText), findsOneWidget);
    expect(find.byType(PultTick), findsNothing);
    expect(_findPult('routine_1'), findsOneWidget);
  });

  testWidgets(
    'slot collapse mark fits its backing and keeps symmetric padding',
    (tester) async {
      const pad = 8.0;
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Block(
              title: 'Slot',
              bg: Colors.white,
              dim: Colors.grey,
              fg: Colors.black,
              signal: Colors.red,
              titleSize: 20,
              pad: pad,
              gap: 0,
              strokeW: 1,
              radiusW: 4,
            ),
          ),
        ),
      );

      final padding = tester.widget<Padding>(
        find
            .descendant(of: find.byType(Stack), matching: find.byType(Padding))
            .first,
      );
      expect(padding.padding, const EdgeInsets.fromLTRB(pad, pad, pad, pad));
      final icon = tester.widget<Icon>(find.byIcon(Icons.unfold_less));
      expect(icon.size, 20 * 1.2 * 0.65);
    },
  );

  testWidgets(
    'the full slot control strip collapses without stealing pult taps',
    (tester) async {
      var collapseTaps = 0;
      var controlTaps = 0;
      const controlsKey = ValueKey('slot-controls');
      const pultKey = ValueKey('slot-pult');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: Block(
                title: 'Slot',
                collapsed: false,
                onToggleCollapsed: () => collapseTaps++,
                cornerRightTop: SizedBox(
                  key: controlsKey,
                  width: 80,
                  height: 40,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: GestureDetector(
                      key: pultKey,
                      onTap: () => controlTaps++,
                      child: Container(
                        width: 32,
                        height: 32,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                ),
                bg: Colors.white,
                dim: Colors.grey,
                fg: Colors.black,
                signal: Colors.red,
                titleSize: 20,
                pad: 8,
                gap: 0,
                strokeW: 1,
                radiusW: 4,
                child: const Text('body'),
              ),
            ),
          ),
        ),
      );

      final controls = tester.getRect(find.byKey(controlsKey));
      await tester.tapAt(Offset(controls.right - 4, controls.center.dy));
      await tester.pump();
      expect(collapseTaps, 1);

      await tester.tap(find.byKey(pultKey));
      await tester.pump();
      expect(controlTaps, 1);
      expect(collapseTaps, 1);
    },
  );

  testWidgets(
    'routine timer stays with its pult and highlights an unfinished checklist',
    (tester) async {
      final routine = Routine.create(1, at: 100)
        ..startBlockAt(
          RoutineBlock.work,
          DateTime.now().millisecondsSinceEpoch ~/ 1000 - 5,
        );
      final traceLayer = TraceLayer(_EmptyTraceRepository())
        ..traces[10] = Trace(
          id: 10,
          kind: TraceKind.text,
          parents: [1],
          files: [TraceFile(kind: MediaKind.photo, path: '/tmp/photo.jpg')],
        )
        ..traces[11] = Trace(
          id: 11,
          kind: TraceKind.checklist,
          parents: [1],
          items: [
            TraceItem(text: 'Pending'),
            TraceItem(text: 'Done', done: true),
            TraceItem(text: '   '),
          ],
        );
      final app = await _routinePlateApp(routine, traceLayer: traceLayer);
      addTearDown(app.dispose);

      await tester.pumpWidget(app.widget);

      expect(find.byType(TimerText), findsOneWidget);
      expect(find.byIcon(Icons.edit_note), findsOneWidget);
      expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
      final pult = tester.getRect(find.byIcon(Icons.pause));
      final timer = tester.getRect(find.byType(TimerText));
      final tracesFinder = find.byKey(const ValueKey('routine-traces-1'));
      final traces = tester.getRect(tracesFinder);
      final checklistIcon = find.descendant(
        of: tracesFinder,
        matching: find.byIcon(Icons.check_box_outlined),
      );
      final highlightedChecklist = find.ancestor(
        of: checklistIcon,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color ==
                  app.checklistSignalBackground,
        ),
      );

      expect((timer.center.dx - pult.center.dx).abs(), lessThan(0.1));
      expect(timer.right, lessThan(traces.left));
      expect(highlightedChecklist, findsOneWidget);
      expect(
        tester.widget<Icon>(checklistIcon).color,
        app.checklistSignalForeground,
      );
    },
  );

  testWidgets('completed checklist is not shown as pending', (tester) async {
    final routine = Routine.create(1, at: 100);
    final traceLayer = TraceLayer(_EmptyTraceRepository())
      ..traces[10] = Trace(
        id: 10,
        kind: TraceKind.checklist,
        parents: [1],
        items: [
          TraceItem(text: 'Done', done: true),
          TraceItem(text: '   '),
        ],
      );
    final app = await _routinePlateApp(routine, traceLayer: traceLayer);
    addTearDown(app.dispose);

    await tester.pumpWidget(app.widget);

    final tracesFinder = find.byKey(const ValueKey('routine-traces-1'));
    final checklistIcon = find.descendant(
      of: tracesFinder,
      matching: find.byIcon(Icons.check_box_outlined),
    );
    final highlightedChecklist = find.ancestor(
      of: checklistIcon,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color ==
                app.checklistSignalBackground,
      ),
    );

    expect(checklistIcon, findsOneWidget);
    expect(highlightedChecklist, findsNothing);
  });
}

Finder _findPult(String id) =>
    find.byWidgetPredicate((widget) => widget is Pult && widget.spec.id == id);

Future<_RoutinePlateApp> _routinePlateApp(
  Routine routine, {
  TraceLayer? traceLayer,
}) async {
  final bort = OperationalLayer();
  final ticker = AppTicker()..pause();
  final fieldLayer = FieldLayer(_EmptyFieldRepository());
  final routineLayer = RoutineLayer(
    repository: _EmptyRoutineRepository(),
    fieldContext: () => (activeFieldId: null, rootId: null),
    copyTraces: (journal, sourceId, targetId, slots) async {},
  )..routines.add(routine);
  final resolvedTraceLayer = traceLayer ?? TraceLayer(_EmptyTraceRepository());
  final state = PultState();
  final i18n = await I18n.load('ru');
  // The ticker owns a Timer from its constructor; pause() cancels it,
  // but the ChangeNotifier survives unless it is disposed. Leaving it
  // alive across tests used to hang the next testWidgets at pumpWidget,
  // because the FakeAsync zone keeps the object subscribed.
  addTearDown(ticker.dispose);

  return _RoutinePlateApp(
    ticker: ticker,
    widget: ProviderScope(
      overrides: [
        operationalLayerProvider.overrideWith((ref) => bort),
        tickerProvider.overrideWith((ref) => ticker),
        fieldLayerProvider.overrideWith((ref) => fieldLayer),
        routineLayerProvider.overrideWith((ref) => routineLayer),
        traceLayerProvider.overrideWith((ref) => resolvedTraceLayer),
        i18nProvider.overrideWith(() => _TestI18nController(i18n)),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: PultScope(
            state: state,
            child: RoutinePlate(
              routine: routine,
              onTap: () {},
              onLongPress: () {},
              onChanged: () {},
            ),
          ),
        ),
      ),
    ),
    notifyListeners: routineLayer.notifyListeners,
    dispose: state.dispose,
    checklistSignalBackground: bort.bgsignal,
    checklistSignalForeground: bort.fgsignal,
  );
}

class _RoutinePlateApp {
  final Widget widget;
  final VoidCallback notifyListeners;
  final VoidCallback dispose;
  final Color checklistSignalBackground;
  final Color checklistSignalForeground;
  // Kept so teardown can dispose it; see _routinePlateApp.
  final AppTicker ticker;

  _RoutinePlateApp({
    required this.widget,
    required this.notifyListeners,
    required this.dispose,
    required this.checklistSignalBackground,
    required this.checklistSignalForeground,
    required this.ticker,
  });
}

class _TestI18nController extends I18nController {
  final I18n value;

  _TestI18nController(this.value);

  @override
  I18n? build() => value;
}

class _EmptyFieldRepository implements FieldRepository {
  @override
  Future<FieldCache> load() async => const FieldCache.empty();

  @override
  Future<void> save({
    required int? activeFieldId,
    required List<FieldNode> nodes,
    required int lastJournalId,
  }) async {}
}

class _EmptyRoutineRepository implements RoutineRepository {
  @override
  Future<RoutineCache> load() async => const RoutineCache.empty();

  @override
  Future<void> save({
    required List<Routine> routines,
    required String? lastActiveBlockKind,
    required int lastJournalId,
  }) async {}
}

class _EmptyTraceRepository implements TraceRepository {
  @override
  Future<TraceCache> load() async => const TraceCache.empty();

  @override
  Future<void> save({
    required List<Trace> traces,
    required int lastJournalId,
  }) async {}
}
