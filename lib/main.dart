// App composition: initializes core and feature layers, then routes root tabs.

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:package_info_plus/package_info_plus.dart';
import 'package:window_manager/window_manager.dart';
import 'package:polyrutina/shared/application/back_stack.dart';
import 'package:polyrutina/shared/application/navigation_provider.dart';
import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/traces/application/providers.dart';
import 'package:polyrutina/features/fields/application/providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/application/providers.dart';
import 'package:polyrutina/core/application/ticker.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/application/providers.dart';
import 'package:polyrutina/features/routines/presentation/routine_card.dart';
import 'package:polyrutina/shared/presentation/app_layout.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/application/app_actions.dart';
import 'package:polyrutina/shared/presentation/control_row.dart';
import 'package:polyrutina/shared/application/format.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_sheet.dart';
import 'package:polyrutina/features/routines/application/notification_manager.dart';
import 'package:polyrutina/core/application/notification_service.dart';
import 'package:polyrutina/features/days/presentation/days_tab.dart';
import 'package:polyrutina/features/routines/presentation/routines_tab.dart';
import 'package:polyrutina/features/export_import/presentation/rubka_tab.dart';
import 'package:polyrutina/features/export_import/presentation/report.dart';
import 'package:polyrutina/features/export_import/presentation/incoming_archive_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
  }
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ProviderScope(child: PolyRutinaApp()));
}

class RootTabItem {
  final IconData icon;
  final String labelKey;
  const RootTabItem({required this.icon, required this.labelKey});
}

class PolyRutinaApp extends ConsumerStatefulWidget {
  const PolyRutinaApp({super.key});
  @override
  ConsumerState<PolyRutinaApp> createState() => _PolyRutinaAppState();
}

// Default scroll behaviour: no global scrollbars. The previous
// always-visible scrollbar leaked into text fields (horizontal in the
// name field, vertical in the trace text field).
class _AlwaysScrollbarBehavior extends MaterialScrollBehavior {
  const _AlwaysScrollbarBehavior();

  // No scrollbars anywhere: desktop/system bars leaked into text
  // fields and the routine card.
  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

class _PolyRutinaAppState extends ConsumerState<PolyRutinaApp>
    with WidgetsBindingObserver {
  late final JournalLayer _journal;
  late final OperationalLayer _bort;
  late final RoutineLayer _routineLayer;
  late final TraceLayer _traceLayer;
  late final FieldLayer _fieldLayer;
  late final AppTicker _ticker;
  NotificationManager? _notificationManager;
  _OverdueSchedulerImpl? _scheduler;

  final _pultState = PultState();
  final _navigatorKey = GlobalKey<NavigatorState>();

  I18n? _i18n;
  String? _splashSlogan;
  String? _initError;
  // The main UI appears after successful initialization.
  bool _bootDone = false;

  // Alpha label: "draft 0.1.3(9)". Version and build come from the
  // package at startup; empty until read.
  String _version = '';
  String _build = '';

  // Keep the waiting screen in the loaded palette.
  Color get _splashBg => _bort.bg;

  int get _tab => ref.read(selectedTabProvider);
  // True while the tab sheet opened by the root pult is visible; the
  // root pult turns signal-coloured for that time.
  bool _tabsSheetOpen = false;

  VoidCallback? _onTickerTick;
  String _bortSignature = '';
  StreamSubscription<dynamic>? _incomingArchiveSubscription;

  // Poll pending notification actions.
  Timer? _pendingPollTimer;
  bool _pendingActionInProgress = false;

  static const List<RootTabItem> _allTabs = [
    RootTabItem(icon: Icons.checklist, labelKey: 'tab.routines'),
    RootTabItem(icon: Icons.calendar_month, labelKey: 'tab.days'),
    RootTabItem(icon: Icons.settings, labelKey: 'tab.rubka'),
  ];

  bool _tabVisible(int i) => true;

  static const double _rootPad = 6.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    backDispatcher.push(_tabBackHandler);
    _incomingArchiveSubscription =
        const EventChannel(
          'polyrutina/incoming_archives',
        ).receiveBroadcastStream().listen(
          _onIncomingArchive,
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('Incoming archive error: $error\n$stackTrace');
          },
        );
    NotificationService.init().then((_) {
      NotificationService.payloadNotifier.addListener(_onNotificationTap);
      _onNotificationTap();
    });

    _pendingPollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _handlePendingNotificationAction(),
    );

    _journal = ref.read(journalLayerProvider);
    _bort = ref.read(operationalLayerProvider);
    _traceLayer = ref.read(traceLayerProvider);
    _fieldLayer = ref.read(fieldLayerProvider);
    _routineLayer = ref.read(routineLayerProvider);
    _ticker = ref.read(tickerProvider);

    _onTickerTick = () => _bort.tickBort();
    _ticker.addListener(_onTickerTick!);

    _bort.addListener(_onBortChanged);
    _init();
  }

  void _onIncomingArchive(dynamic event) {
    if (event is! String || event.isEmpty) {
      debugPrint('Ignoring an invalid incoming archive event: $event');
      return;
    }
    final provider = ref.read(incomingArchivePathsProvider.notifier);
    if (!provider.state.contains(event)) {
      provider.state = [...provider.state, event];
    }
    ref.read(selectedTabProvider.notifier).select(2);
  }

  String _computeBortSignature() {
    return '${_bort.themeCustom}|'
        '${_bort.themeNight}|'
        '${_bort.themeAuto}|'
        '${_bort.scale.toStringAsFixed(4)}|'
        '${_bort.systemBrightness.name}|'
        '${_bort.lang}|'
        '${_bort.rightHanded}|'
        '${_bort.colorToHex(_bort.bg)}|'
        '${_bort.colorToHex(_bort.bgsignal)}|'
        '${_bort.colorToHex(_bort.mid)}|'
        '${_bort.colorToHex(_bort.fg)}|'
        '${_bort.colorToHex(_bort.fgsignal)}';
  }

  void _onBortChanged() {
    final s = _computeBortSignature();
    if (s == _bortSignature) return;
    _bortSignature = s;
    // Defer localization reload until cache-reset dialogs finish.
    if (_i18n != null && _i18n!.lang != _bort.lang) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reloadI18n();
      });
    }
    if (mounted) setState(() {});
  }

  Future<void> _init() async {
    final minimumSplashDuration = Future<void>.delayed(
      const Duration(milliseconds: 800),
    );
    try {
      // Alpha label version and build.
      try {
        final info = await PackageInfo.fromPlatform();
        _version = info.version;
        _build = info.buildNumber;
      } catch (_) {}

      // Load the default-language slogan before initializing app layers.
      try {
        final raw = await rootBundle.loadString('assets/defaults.json');
        final data = jsonDecode(raw) as Map<String, dynamic>;
        final lang = data['lang'] as String? ?? 'ru';
        _i18n = await I18n.load(lang);
        ref.read(i18nProvider.notifier).update(_i18n!);
        _splashSlogan = _chooseSplashSlogan(_i18n!);
        if (mounted) setState(() {});
      } catch (_) {
        // Initialization retries the dictionary load after preferences load.
      }

      final systemBrightness =
          WidgetsBinding.instance.platformDispatcher.platformBrightness;

      await _journal.init();
      await _bort.init(systemBrightness);
      await _traceLayer.init(_journal);

      final previousLang = _i18n?.lang;
      _i18n = await I18n.load(_bort.lang);
      ref.read(i18nProvider.notifier).update(_i18n!);
      if (previousLang != _i18n!.lang || _splashSlogan == null) {
        _splashSlogan = _chooseSplashSlogan(_i18n!);
      }

      await _fieldLayer.init(_journal);
      await _fieldLayer.createRootIfNeeded(
        _journal,
        name: _i18n!.t('field.root'),
      );

      await _routineLayer.init(_journal);
      _routineLayer.migrateFieldParents();

      _bort.attachJournal(_journal);
      _journal.start();
      _bort.setLastRereadId(await _journal.lastEntryId());
      _bortSignature = _computeBortSignature();

      // Configure and reconcile scheduled notifications.
      _scheduler = _OverdueSchedulerImpl(_i18n!);
      _routineLayer.scheduler = _scheduler;
      unawaited(_scheduler!.reconcile(_routineLayer.routines));

      _notificationManager = NotificationManager(
        bort: _bort,
        routineLayer: _routineLayer,
        fieldNameForId: (id) => _fieldLayer.nodes[id]?.name,
        ticker: _ticker,
        i18n: _i18n!,
      );

      _publishAppActions();
      await minimumSplashDuration;
      // First launch opens Rubka; later launches open the main screen.
      ref
          .read(selectedTabProvider.notifier)
          .select(_bort.wasFirstLaunch ? 2 : _mainScreenTab);
      _bootDone = true;
    } catch (e, st) {
      debugPrint('INIT FAILED: $e\n$st');
      _initError = '$e';
    }

    if (mounted) setState(() {});
  }

  // Tab index chosen as the landing screen in Rubka: 0 for routines,
  // 1 for the calendar. Anything else falls back to routines.
  int get _mainScreenTab => _bort.mainScreen == 'days' ? 1 : 0;

  Future<void> _afterJournalReset() async {
    if (_i18n == null) return;
    await _fieldLayer.createRootIfNeeded(
      _journal,
      name: _i18n!.t('field.root'),
    );
    final active = _fieldLayer.activeFieldId;
    final root = _fieldLayer.rootId;
    if (root != null &&
        (active == null || !_fieldLayer.nodes.containsKey(active))) {
      _fieldLayer.setActiveField(root);
    }
    if (mounted) setState(() {});
  }

  void _publishAppActions() {
    final actions = AppActions(
      refresh: _refreshAll,
      reloadI18n: _reloadI18n,
      openRoutine: _openRoutine,
      exportRoutine: (routineId, context) async {
        await ReportBuilder.buildSingle(
          ref.read(exportContextProvider),
          _i18n!,
          routineId,
          uiContext: context,
        );
      },
      afterJournalReset: _afterJournalReset,
    );
    ref.read(appActionsProvider.notifier).state = actions;
  }

  Future<void> _reloadI18n() async {
    final i18n = await I18n.load(_bort.lang);
    if (mounted) {
      setState(() {
        _i18n = i18n;
        _notificationManager?.dispose();
        _notificationManager = NotificationManager(
          bort: _bort,
          routineLayer: _routineLayer,
          fieldNameForId: (id) => _fieldLayer.nodes[id]?.name,
          ticker: _ticker,
          i18n: i18n,
        );
        _scheduler = _OverdueSchedulerImpl(i18n);
        _routineLayer.scheduler = _scheduler;
      });
      ref.read(i18nProvider.notifier).update(i18n);
      _publishAppActions();
    }
  }

  Future<void> _refreshAll() async {
    if (mounted) setState(() {});
  }

  void _onNotificationTap() {
    final payload = NotificationService.payloadNotifier.value;
    if (payload == null) return;
    NotificationService.payloadNotifier.value = null;

    if (payload.startsWith('shift_')) {
      _switchTab(0);
    } else if (payload.startsWith('routine_')) {
      final idStr = payload.split('_').last;
      final rId = int.tryParse(idStr);
      if (rId != null) {
        _switchTab(0).then((_) => _openRoutine(rId));
      }
    }
  }

  Future<void> _handlePendingNotificationAction() async {
    if (_pendingActionInProgress) return;
    _pendingActionInProgress = true;
    try {
      final data = await NotificationService.consumePendingAction();
      if (data == null) return;

      final action = data['action'] ?? '';
      final payload = data['payload'] ?? '';
      await _applyShadeAction(action, payload);

      if (mounted) setState(() {});
    } finally {
      _pendingActionInProgress = false;
    }
  }

  Future<void> _applyShadeAction(String action, String payload) async {
    if (action == 'stop_shift' && payload.startsWith('shift_')) {
      if (!_bort.shiftEnabled) {
        await NotificationService.cancelShift();
        return;
      }
      if (_bort.onShift(0)) {
        await _journal.log(
          type: JournalType.actor,
          body: '{"action":"shift_stop","field_id":0}',
        );
        _bort.stopShift(0);

        if (_bort.mutexShift) {
          for (final r in _routineLayer.routines) {
            for (final b in r.blocks) {
              if (b.isRunning) {
                await _routineLayer.pauseBlock(_journal, r.id, b.kind);
              }
            }
          }
        }
      }
      await NotificationService.cancelShift();
      return;
    }

    if (action == 'stop_routine' && payload.startsWith('routine_')) {
      final rId = int.tryParse(payload.split('_').last);
      if (rId != null) {
        final r = _routineLayer.findRoutine(rId);
        if (r != null) {
          for (final b in r.blocks) {
            if (b.isRunning) {
              await _routineLayer.pauseBlock(_journal, rId, b.kind);
            }
          }
        }
      }
      await NotificationService.cancelRoutine();
      return;
    }

    // Overdue notice actions: answer the current tick or snooze it.
    if (payload.startsWith('routine_')) {
      final rId = int.tryParse(payload.split('_').last);
      if (rId == null) return;
      if (action == NotificationService.actionAck) {
        await _routineLayer.answerTick(_journal, rId);
        await NotificationService.cancelOverdueNotice(rId);
        return;
      }
      if (action == NotificationService.actionSnooze15) {
        await _routineLayer.snoozeTick(_journal, rId, 15 * 60);
        return;
      }
      if (action == NotificationService.actionSnooze60) {
        await _routineLayer.snoozeTick(_journal, rId, 60 * 60);
        return;
      }
    }
  }

  @override
  void dispose() {
    backDispatcher.remove(_tabBackHandler);
    WidgetsBinding.instance.removeObserver(this);
    _incomingArchiveSubscription?.cancel();
    NotificationService.payloadNotifier.removeListener(_onNotificationTap);
    _pendingPollTimer?.cancel();
    if (_onTickerTick != null) {
      _ticker.removeListener(_onTickerTick!);
    }
    _notificationManager?.dispose();
    _bort.removeListener(_onBortChanged);
    _pultState.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Save on every path that may precede a close: paused, inactive
    // (dialog on top), detached (engine tearing down). Flush the bort
    // activity mark so a stale pulse does not leak into the next session.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.inactive) {
      _bort.bortLastActionAt = 0;
      _bort.saveNow();
      _routineLayer.saveNow();
      _traceLayer.saveNow();
      _fieldLayer.saveNow();
      _journal.saveNow();
      _ticker.pause();
      return;
    }
    if (state == AppLifecycleState.resumed) {
      _ticker.resume();
      _refreshSystemBrightness();
      _handlePendingNotificationAction();
    }
  }

  @override
  void didChangePlatformBrightness() {
    _refreshSystemBrightness();
  }

  void _refreshSystemBrightness() {
    final b = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    _bort.setSystemBrightness(b);
    if (mounted) setState(() {});
  }

  Future<void> _switchTab(int i) async {
    _bort.pulseBort();
    final navigator = _navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.popUntil((r) => r.isFirst);
    }
    if (_tab != i) ref.read(selectedTabProvider.notifier).select(i);
  }

  Future<void> _openRoutine(int id, {bool autofocusName = false}) async {
    backDispatcher.push(_routineBackHandler);
    try {
      await _navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              RoutineCard(routineId: id, autofocusName: autofocusName),
        ),
      );
    } finally {
      backDispatcher.remove(_routineBackHandler);
    }
  }

  // Return to the landing tab on back when another tab is open.
  bool _tabBackHandler() {
    final target = _mainScreenTab;
    if (_tab != target) {
      ref.read(selectedTabProvider.notifier).select(target);
      return true;
    }
    return false;
  }

  // Pop the routine card on back while it is open.
  bool _routineBackHandler() {
    final navigator = _navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return true;
    }
    return false;
  }

  // Root pult opens the tab sheet. The context here is the navigator's
  // own context, which has no Overlay ancestor, so pass the navigator's
  // overlay explicitly. While the sheet is open the root pult turns
  // signal-coloured (selected), like any pult that opens a sheet.
  Future<void> _openTabsSheet() async {
    final navigator = _navigatorKey.currentState;
    final ctx = navigator?.overlay?.context;
    if (navigator == null || ctx == null) return;
    if (closePultSheet()) return;
    final side = _pultState.smallSide;
    final labels = _bort.labelsButtons;
    setState(() => _tabsSheetOpen = true);
    await showPultSheet(
      context: ctx,
      overlay: navigator.overlay,
      subs: [
        for (var i = 0; i < _allTabs.length; i++)
          if (_tabVisible(i))
            PultSpec(
              id: 'tab_$i',
              icon: _allTabs[i].icon,
              label: labels ? _i18n!.t(_allTabs[i].labelKey) : null,
              selected: _tab == i,
              onTap: () => _switchTab(i),
            ),
      ],
      fg: _bort.fg,
      bg: _bort.bg,
      signal: _bort.fgsignal,
      side: side,
      rightHanded: _bort.rightHanded,
    );
    if (mounted) setState(() => _tabsSheetOpen = false);
  }

  double _pultSide(BuildContext context) {
    final systemScale = MediaQuery.textScalerOf(context).scale(1.0);
    return BortMetrics.calculateSide(
      platformScale: systemScale,
      appScale: _bort.scale,
    );
  }

  SystemUiOverlayStyle _overlayStyle(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: _bort.bg,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: _bort.bg,
      systemNavigationBarDividerColor: _bort.bg,
      systemNavigationBarIconBrightness: dark
          ? Brightness.light
          : Brightness.dark,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    );
  }

  Brightness _effectiveBrightness(Brightness systemBrightness) {
    return _bort.bg.computeLuminance() > 0.5
        ? Brightness.light
        : Brightness.dark;
  }

  Widget _tabBody() {
    switch (_tab) {
      case 0:
        return const RoutinesTab();
      case 1:
        return const DaysTab();
      case 2:
      default:
        return const RubkaTab();
    }
  }

  // Back and escape: close the sheet, pop a route, or return to the
  // landing screen. On the calendar tab, back first jumps to today.
  void _handleBack() {
    if (backDispatcher.dispatch()) return;
    unawaited(exitAppFallback());
  }

  void _handleEscape() {
    _handleBack();
  }

  // Show the app icon and an optional localized slogan during startup.
  String? _chooseSplashSlogan(I18n i18n) {
    final parts = i18n
        .t('slogans')
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? null : parts[Random().nextInt(parts.length)];
  }

  Widget _waitingScreen() {
    final fg = _splashBg.computeLuminance() > 0.5
        ? Colors.black87
        : Colors.white70;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: _splashBg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: Image.asset('assets/icon.png', fit: BoxFit.contain),
                  ),
                ),
                if (_splashSlogan != null) ...[
                  const SizedBox(height: 24),
                  Text(
                    _splashSlogan!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: fg,
                      fontSize: BortMetrics.fontSizeForSide(
                        BortMetrics.baseSide * _bort.scale,
                        BortTextRole.base,
                      ),
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorScreen() {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              'init failed:\n$_initError',
              style: TextStyle(
                color: Colors.red,
                fontSize: BortMetrics.fontSizeForSide(
                  BortMetrics.baseSide * _bort.scale,
                  BortTextRole.caption,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(selectedTabProvider);
    if (!_bootDone) {
      if (_initError != null) return _errorScreen();
      return _waitingScreen();
    }

    if (_i18n == null) {
      return _waitingScreen();
    }

    if (!_tabVisible(_tab)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_tabVisible(_tab)) {
          ref.read(selectedTabProvider.notifier).select(_mainScreenTab);
        }
      });
    }

    final side = _pultSide(context);
    _pultState.baseSide = side;
    _pultState.maxSide = BortMetrics.maxSide;

    // Root pult uses the small side — the same calibre as slot pults
    // and Rubka blocks; the reserve follows it.
    final rootSide = _pultState.smallSide;
    final rootReserve = ControlRow.reserve(rootSide, rootPad: _rootPad);
    final brightness = _effectiveBrightness(_bort.systemBrightness);
    final textTheme = BortMetrics.normalizeTextTheme(
      ThemeData(useMaterial3: true, brightness: brightness).textTheme,
      BortMetrics.fontSizeForSide(side, BortTextRole.base),
    ).apply(bodyColor: _bort.fg, displayColor: _bort.fg);

    // Alpha label: "draft 0.1.3(9)" in caption size, mid colour.
    final alphaSize = BortMetrics.fontSizeForSide(side, BortTextRole.caption);
    final alphaLabel = _version.isEmpty
        ? null
        : '${_i18n!.t('app.alpha_label')} '
              '$_version${_build.isEmpty ? '' : '($_build)'}';

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: _i18n!.t('app.title'),
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _AlwaysScrollbarBehavior(),
      theme: ThemeData(
        useMaterial3: true,
        brightness: brightness,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _bort.fg,
          brightness: _effectiveBrightness(_bort.systemBrightness),
        ).copyWith(surface: _bort.bg, onSurface: _bort.fg),
        scaffoldBackgroundColor: _bort.bg,
        appBarTheme: AppBarTheme(
          backgroundColor: _bort.bg,
          foregroundColor: _bort.fg,
          elevation: 0,
          centerTitle: false,
          titleSpacing: rootReserve,
          systemOverlayStyle: _overlayStyle(
            _effectiveBrightness(_bort.systemBrightness),
          ),
        ),
        textTheme: textTheme,
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderSide: BorderSide(color: _bort.mid)),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: _bort.mid),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: _bort.fgsignal, width: 2),
          ),
          hintStyle: TextStyle(color: _bort.mid),
        ),
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: _bort.bgsignal,
          selectionColor: _bort.bgsignal.withValues(alpha: 0.35),
          selectionHandleColor: _bort.bgsignal,
        ),
        iconTheme: IconThemeData(color: _bort.fg),
      ),
      builder: (context, child) {
        final systemBrightness = MediaQuery.platformBrightnessOf(context);
        _bort.setSystemBrightness(systemBrightness);
        SystemChrome.setSystemUIOverlayStyle(
          _overlayStyle(_effectiveBrightness(systemBrightness)),
        );

        return DefaultTextStyle.merge(
          style: const TextStyle(fontWeight: FontWeight.normal),
          child: CallbackShortcuts(
            bindings: {
              if (defaultTargetPlatform == TargetPlatform.windows ||
                  defaultTargetPlatform == TargetPlatform.linux ||
                  defaultTargetPlatform == TargetPlatform.macOS)
                const SingleActivator(LogicalKeyboardKey.escape): _handleEscape,
            },
            child: Directionality(
              // Global text direction is always LTR: the hand flips
              // control clusters explicitly, never the reading direction.
              textDirection: TextDirection.ltr,
              child: PultScope(
                state: _pultState,
                child: MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.noScaling),
                  child: AnnotatedRegion<SystemUiOverlayStyle>(
                    value: _overlayStyle(
                      _effectiveBrightness(systemBrightness),
                    ),
                    child: ColoredBox(
                      color: _bort.bg,
                      child: Listener(
                        behavior: HitTestBehavior.translucent,
                        onPointerDown: (event) {
                          _bort.pulseBort();
                          if (event.kind == PointerDeviceKind.mouse &&
                              (event.buttons & kSecondaryMouseButton) != 0) {
                            _handleEscape();
                          }
                        },
                        child: SafeArea(
                          child: Stack(
                            children: [
                              child ?? const SizedBox.shrink(),
                              PositionedDirectional(
                                start: _bort.rightHanded ? _rootPad : null,
                                end: _bort.rightHanded ? null : _rootPad,
                                top: _rootPad,
                                child: Pult(
                                  spec: PultSpec(
                                    id: 'root_tabs',
                                    icon: Icons.dashboard,
                                    selected: _tabsSheetOpen,
                                    onTap: _openTabsSheet,
                                  ),
                                  fg: _bort.fg,
                                  bg: _bort.bg,
                                  signal: _bort.fgsignal,
                                  overrideSize: rootSide,
                                ),
                              ),
                              if (alphaLabel != null)
                                PositionedDirectional(
                                  start: 0,
                                  end: 0,
                                  bottom: 6,
                                  child: IgnorePointer(
                                    child: Text(
                                      alphaLabel,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _bort.mid,
                                        fontSize: alphaSize,
                                        decoration: TextDecoration.none,
                                        decorationStyle:
                                            TextDecorationStyle.solid,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      home: IncomingArchiveHandler(
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            _handleBack();
          },
          child: Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: appScreenMaxWidth(side)),
                child: _tabBody(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Adapt routine scheduling to the platform notification service.
class _OverdueSchedulerImpl implements OverdueScheduler {
  final I18n i18n;
  Future<void> _tail = Future<void>.value();

  _OverdueSchedulerImpl(this.i18n);

  String get _ackLabel => i18n.t('common.ok');
  String get _snooze15Label => i18n.t('notif.snooze_15');
  String get _snooze60Label => i18n.t('notif.snooze_60');

  @override
  void refresh(Routine routine) {
    unawaited(_enqueue(() => _doRefresh(routine)));
  }

  @override
  void cancel(int routineId) {
    unawaited(
      _enqueue(() => NotificationService.cancelOverdueNotice(routineId)),
    );
  }

  Future<void> reconcile(Iterable<Routine> routines) {
    final snapshot = List<Routine>.of(routines);
    return _enqueue(() async {
      for (final routine in snapshot) {
        await NotificationService.cancelOverdueNotice(routine.id);
      }
      for (final routine in snapshot) {
        await _updateNotice(routine);
      }
    });
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _tail.then((_) async {
      try {
        await action();
      } catch (e, st) {
        debugPrint('Overdue notification update failed: $e\n$st');
      }
    });
    _tail = next;
    return next;
  }

  Future<void> _doRefresh(Routine r) async {
    await NotificationService.cancelOverdueNotice(r.id);
    await _updateNotice(r);
  }

  Future<void> _updateNotice(Routine r) async {
    if (r.completed || r.deleted) return;
    final due = r.scheduledAt;
    if (due == null || due <= 0) return;

    final moment = r.noticeMoment();
    if (moment == null) return;

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final missed = r.missedCountAt(now);

    if (moment > now) {
      await NotificationService.scheduleOverdueNotice(
        routineId: r.id,
        at: DateTime.fromMillisecondsSinceEpoch(moment * 1000),
        title: _title(r),
        body: _body(r, overdue: false, missed: 0),
        ackLabel: _ackLabel,
        snooze15Label: _snooze15Label,
        snooze60Label: _snooze60Label,
      );
      return;
    }

    await NotificationService.showOverdue(
      routineId: r.id,
      title: _title(r),
      body: _body(r, overdue: due <= now, missed: missed),
      ackLabel: _ackLabel,
      snooze15Label: _snooze15Label,
      snooze60Label: _snooze60Label,
    );
  }

  String _title(Routine r) {
    if (r.name.isEmpty) return i18n.t('routine.no_name');
    return r.name;
  }

  String _body(Routine r, {required bool overdue, required int missed}) {
    final due = r.scheduledAt;
    final dueStr = due != null ? fmtDateFull(due, i18n.t) : '—';
    final prefix = overdue
        ? i18n.t('routine.overdue')
        : i18n.t('routine.repeat_title');
    final base = '$prefix: $dueStr.';
    if (missed <= 1) return base;
    return '$base ${i18n.t('notif.missed')}: $missed.';
  }
}
