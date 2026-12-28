// Coordinates persisted preferences, shift state, and time-series history.

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:polyrutina/core/application/notification_service.dart';
import 'package:polyrutina/features/settings/data/bort_file.dart';
import 'package:polyrutina/features/settings/domain/bort_time.dart';
import 'package:polyrutina/features/settings/data/drafts_store.dart';
import 'package:polyrutina/features/settings/domain/field_shift_state.dart';
import 'package:polyrutina/features/settings/domain/shift_accounting.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/features/settings/data/install_store.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/settings/application/operational_access.dart';
import 'package:polyrutina/features/settings/data/theme_store.dart';
import 'package:polyrutina/features/settings/domain/time_series.dart';
import 'package:polyrutina/features/settings/data/json_time_series_repository.dart';

/// Coordinates persisted app preferences, shift state, and time-series data.
class OperationalLayer extends ChangeNotifier implements OperationalAccess {
  static const int _schemaVersion = 6;

  final ThemeStore _themes = ThemeStore();
  final BortTime _bortTime = BortTime();
  final DraftsStore _draftsStore = DraftsStore();
  final InstallStore _install = InstallStore();
  final BortFile _file = BortFile();

  JournalLayer? _journal;

  @override
  final Map<String, TimeSeries> series = {};

  final Map<int, FieldShiftState> shifts = {};

  Color get bg => _themes.bg;
  Color get bgsignal => _themes.bgsignal;
  Color get mid => _themes.mid;
  Color get fg => _themes.fg;
  Color get fgsignal => _themes.fgsignal;
  Map<String, Map<String, Color>> get themes => _themes.themes;
  bool get themeCustom => _themes.customEnabled;
  bool get themeNight => _themes.night;
  bool get themeAuto => _themes.auto;
  Brightness get systemBrightness => _themes.systemBrightness;

  int get bortTime => _bortTime.bortTime;
  int get bortYesterday => _bortTime.yesterday;
  int get bortLastActionAt => _bortTime.lastActionAt;
  set bortLastActionAt(int v) => _bortTime.lastActionAt = v;

  String draft(String key) => _draftsStore.draft(key);
  bool isTraceSent(String key) => _draftsStore.isSent(key);

  @override
  int get firstRunUnixSec => _install.firstRunUnixSec;
  @override
  String get deviceId => _install.deviceId;

  TimeSeries get shiftHistory => series['shift']!;
  TimeSeries get bortHistory => series['bort']!;

  @override
  int nextMediaIndex() => _install.nextMediaIndex();

  static const double minScale = 0.8;
  static const double maxScale = 2.0;
  double _scale = 1.4;
  double get scale => _scale;
  set scale(double value) {
    if (!value.isFinite) return;
    _scale = value.clamp(minScale, maxScale).toDouble();
  }

  void setRoutineTreeState({
    required Set<int> expanded,
    required Set<int> doneExpanded,
    required Set<int> allFieldsExpanded,
    required bool orphansExpanded,
    required bool orphansDoneExpanded,
    required bool expandedAll,
    required bool doneExpandedAll,
  }) {
    routineTreeExpanded = Set<int>.of(expanded);
    routineTreeDoneExpanded = Set<int>.of(doneExpanded);
    routineTreeAllFieldsExpanded = Set<int>.of(allFieldsExpanded);
    routineTreeOrphansExpanded = orphansExpanded;
    routineTreeOrphansDoneExpanded = orphansDoneExpanded;
    routineTreeExpandedAll = expandedAll;
    routineTreeDoneExpandedAll = doneExpandedAll;
    routineTreeStateSaved = true;
    _scheduleSave();
    notifyListeners();
  }

  // Routine list display toggles. Categories are non-exclusive: the
  // list shows the union of categories whose flag is true, sorted as
  // running -> open -> scheduled -> completed. Defaults: only open.
  bool routineShowRunning = false;
  bool routineShowOpen = true;
  bool routineShowScheduled = false;
  bool routineShowCompleted = false;

  // Layout flag: right-hand filter toggles laid out horizontally when
  // true, vertically otherwise. Default true.
  bool routineFiltersHorizontal = true;

  void setRoutineShowRunning(bool v) {
    if (v == routineShowRunning) return;
    routineShowRunning = v;
    _scheduleSave();
    notifyListeners();
  }

  void setRoutineShowOpen(bool v) {
    if (v == routineShowOpen) return;
    routineShowOpen = v;
    _scheduleSave();
    notifyListeners();
  }

  void setRoutineShowScheduled(bool v) {
    if (v == routineShowScheduled) return;
    routineShowScheduled = v;
    _scheduleSave();
    notifyListeners();
  }

  void setRoutineShowCompleted(bool v) {
    if (v == routineShowCompleted) return;
    routineShowCompleted = v;
    _scheduleSave();
    notifyListeners();
  }

  void setRoutineFiltersHorizontal(bool v) {
    if (v == routineFiltersHorizontal) return;
    routineFiltersHorizontal = v;
    _scheduleSave();
    notifyListeners();
  }

  String lang = 'ru';
  String mainScreen = 'routines';
  String anchor = 'tl';
  bool labelsButtons = true;
  bool haptics = true;
  int hapticIntensity = 1;
  bool rightHanded = true;
  bool serialPhoto = false;
  bool serialVideo = false;
  // Permission toggles: when false, the app does not call the platform
  // API for that capability; the OS permission is not revoked.
  bool notificationsEnabled = true;
  bool cameraEnabled = true;
  bool microphoneEnabled = true;
  bool geolocationEnabled = true;
  bool blockAppearance = false;
  bool blockInterface = false;
  bool blockData = false;
  bool blockControl = false;
  bool blockPermissions = false;

  bool firstRunDone = false;
  bool _wasFirstLaunch = false;
  bool get wasFirstLaunch => _wasFirstLaunch;

  int mapScale = 64;
  bool mutexShift = true;
  bool mutexRoutines = false;
  bool mutexSlots = true;

  bool shiftEnabled = true;

  int lastExportId = 0;
  int lastRereadId = 0;

  int? lastOpenedCalendarMonth;
  Map<int, Set<String>> collapsedBlocks = {};
  Set<int> routineTreeExpanded = {};
  Set<int> routineTreeDoneExpanded = {};
  Set<int> routineTreeAllFieldsExpanded = {};
  bool routineTreeOrphansExpanded = true;
  bool routineTreeOrphansDoneExpanded = false;
  bool routineTreeExpandedAll = false;
  bool routineTreeDoneExpandedAll = false;
  bool routineTreeStateSaved = false;

  Set<String> defaultSlots = {'work'};

  Map<String, Map<String, int>> exportCounters = {};

  double kBlockGap = 0.1;
  double kFramePad = 0.1875;
  double kNumberSmall = 0.3;
  double kRadius = 0.15;
  double kStroke = 0.0075;
  double blockPadH = 1.0;
  double blockPadV = 0.5;
  double sheenStart = 0.6;
  double sheenEnd = 0.8;
  double sheenSignalStart = 0.6;
  double sheenSignalEnd = 0.8;
  double sheenDisabledStart = 0.2;
  double sheenDisabledEnd = 0.4;

  int _lastDayBoundaryCheck = 0;

  OperationalLayer();

  FieldShiftState shiftFor(int fieldId) =>
      shifts.putIfAbsent(0, FieldShiftState.new);

  bool onShift(int fieldId) => shiftFor(0).onShift;
  int totalShiftSeconds(int fieldId) => shiftFor(0).totalShiftSeconds;
  int? shiftStartedAt(int fieldId) => shiftFor(0).shiftStartedAt;
  bool shiftEdited(int fieldId) => shiftFor(0).shiftEdited;

  void _applyFirstLaunchLayout() {
    if (firstRunDone) return;
    _wasFirstLaunch = true;
    blockControl = true;
    blockInterface = true;
    firstRunDone = true;
  }

  Future<void> init(Brightness system) async {
    _themes.setSystemBrightness(system);
    await _file.init();
    await _install.init();

    series['shift'] = TimeSeries(
      JsonTimeSeriesRepository('shift_history.json'),
    );
    await series['shift']!.init();
    series['bort'] = TimeSeries(JsonTimeSeriesRepository('bort_history.json'));
    await series['bort']!.init();

    await _loadDefaults();
    await _loadFromFile();
    // Sync the notification gate with the loaded flag.
    NotificationService.enabled = notificationsEnabled;
    _applyFirstLaunchLayout();
    _themes.ensureThemes();
    _themes.resolve();

    if (!shiftEnabled && shifts[0] != null) {
      shifts[0]!.onShift = false;
      shifts[0]!.shiftStartedAt = null;
    }

    final oldDayStart = _bortTime.previousDayStart;
    final newDayStart = _bortTime.checkDayBoundary();
    if (newDayStart > 0) {
      if (shiftEnabled) _recordShiftDay(0, newDayStart, oldDayStart);
      _recordBortDay(newDayStart, oldDayStart);
      final s = shiftFor(0);
      s.totalShiftSeconds = 0;
      if (s.onShift &&
          s.shiftStartedAt != null &&
          s.shiftStartedAt! < newDayStart) {
        s.shiftStartedAt = newDayStart;
      }
      s.shiftEdited = false;
    }
    await _saveToFile();
    notifyListeners();
  }

  void attachJournal(JournalLayer journal) {
    if (_journal != null) return;
    _journal = journal;
    journal.register(
      name: 'series',
      types: [JournalType.actor],
      apply: _applySeriesEntry,
      reset: _resetSeries,
    );
  }

  void _applySeriesEntry(JournalEntry e) {
    // Damaged bodies throw (the pump marks the row disputable); unknown
    // actions report a noop; known actor actions that concern no series
    // are silently skipped.
    final data = jsonDecode(e.body) as Map<String, dynamic>;
    final action = data['action'];
    if (action is! String) {
      throw const FormatException('Actor journal entry has no action.');
    }
    switch (action) {
      case 'period_month':
        final kind = data['kind'] as String?;
        if (kind == null) return;
        final s = series[kind];
        if (s == null) return;
        final fieldId = (data['field_id'] as num?)?.toInt() ?? 0;
        final year = (data['year'] as num?)?.toInt();
        final month = (data['month'] as num?)?.toInt();
        final days = data['days'];
        if (year == null || month == null || days is! Map) {
          throw const FormatException('period_month body is malformed.');
        }
        for (final dk in days.keys) {
          final d = int.tryParse(dk.toString());
          if (d == null) continue;
          final v = (days[dk] as num?)?.toInt() ?? 0;
          s.addDay(fieldId, year, month, d, v, persist: false);
        }
        unawaited(s.saveNow());
        return;
      case 'shift_start':
      case 'shift_stop':
      case 'first_launch':
        // Known actor actions with no series projection; ignore.
        return;
      default:
        _journal?.reportNoop(e, 'series', action);
        return;
    }
  }

  void _resetSeries() {
    for (final s in series.values) {
      s.reset();
    }
  }

  @override
  Future<void> applySeriesMonth(
    String kind,
    int fieldId,
    int year,
    int month,
    Map<int, int> days, {
    int? at,
  }) async {
    final s = series[kind];
    if (s == null) return;
    // Journal first: the period_month record is written before the series
    // changes, so a failed journal write leaves the series untouched and a
    // rolled-back transaction cannot leave the series ahead of the journal.
    await _logSeriesMonth(kind, fieldId, year, month, days, at: at);
    // Snapshot the touched days before changing them, so a rollback can
    // restore the series to its exact prior state in memory as well.
    final snapshot = <int, int?>{
      for (final e in days.entries)
        e.key: s.dayValue(fieldId, year, month, e.key),
    };
    for (final e in days.entries) {
      s.addDay(fieldId, year, month, e.key, e.value, persist: false);
    }
    // Inside a journal transaction the series is saved only after the
    // transaction commits; on rollback the snapshot is restored and
    // nothing is written. Outside a transaction the series saves at once.
    final journal = _journal;
    if (journal != null && journal.inTransaction) {
      journal.afterTransaction(
        s.saveNow,
        onRollback: () async => s.restoreDays(fieldId, year, month, snapshot),
      );
    } else {
      await s.saveNow();
    }
  }

  Future<void> _logSeriesMonth(
    String kind,
    int fieldId,
    int year,
    int month,
    Map<int, int> days, {
    int? at,
  }) async {
    final journal = _journal;
    if (journal == null) return;
    final out = <String, int>{};
    for (final e in days.entries) {
      out[e.key.toString()] = e.value;
    }
    if (out.isEmpty) return;
    await journal.log(
      type: JournalType.actor,
      body: jsonEncode({
        'action': 'period_month',
        'kind': kind,
        'field_id': fieldId,
        'year': year,
        'month': month,
        'days': out,
      }),
      time: at,
    );
  }

  @override
  void dispose() {
    _file.dispose();
    for (final s in series.values) {
      s.dispose();
    }
    super.dispose();
  }

  void _recordShiftDay(int fieldId, int curMid, int oldPrev) {
    final s = shiftFor(0);
    final totals = ShiftAccounting.closeDay(
      currentMidnight: curMid,
      previousMidnight: oldPrev,
      onShift: s.onShift,
      startedAt: s.shiftStartedAt,
      accumulatedSeconds: s.totalShiftSeconds,
    );
    for (final total in totals) {
      final dt = DateTime.fromMillisecondsSinceEpoch(total.dayStart * 1000);
      shiftHistory.addDay(0, dt.year, dt.month, dt.day, total.seconds);
      final days = shiftHistory.daysFor(0, dt.year, dt.month);
      unawaited(
        _logSeriesMonth(
          'shift',
          0,
          dt.year,
          dt.month,
          days,
          at: total.dayStart,
        ),
      );
    }
  }

  void _recordBortDay(int curMid, int oldPrev) {
    final yesterday = _bortTime.yesterday;
    if (yesterday <= 0) return;
    final capped = yesterday > 86400 ? 86400 : yesterday;
    final skipped = oldPrev > 0 && curMid - oldPrev > 86400;
    final at = skipped && oldPrev > 0 ? oldPrev : (curMid - 86400);
    final dt = DateTime.fromMillisecondsSinceEpoch(at * 1000);
    bortHistory.addDay(0, dt.year, dt.month, dt.day, capped);
    final days = bortHistory.daysFor(0, dt.year, dt.month);
    unawaited(_logSeriesMonth('bort', 0, dt.year, dt.month, days, at: at));
  }

  void _migrateTheme(Map<String, dynamic> data) {
    final oldDay = data['theme_day'] as bool?;
    final oldAuto = data['theme_autoswitch'] as bool?;
    final newNight = data['theme_night'] as bool?;
    final newAuto = data['theme_auto'] as bool?;

    if (newNight != null || newAuto != null) {
      _themes.auto = newAuto ?? true;
      _themes.night = _themes.auto ? false : (newNight ?? false);
      return;
    }
    if (oldDay == null && oldAuto == null) {
      _themes.auto = true;
      _themes.night = false;
      return;
    }
    final auto = oldAuto ?? true;
    final night = auto ? false : !(oldDay ?? true);
    _themes.auto = auto;
    _themes.night = night;
  }

  Future<void> _loadDefaults() async {
    try {
      final raw = await rootBundle.loadString('assets/defaults.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final t = data['themes'];
      if (t is Map) _themes.parseThemes(t);
      _themes.customEnabled =
          data['theme_custom'] as bool? ?? _themes.customEnabled;
      _migrateTheme(data);

      scale = (data['scale'] as num?)?.toDouble() ?? scale;
      lang = data['lang'] as String? ?? lang;
      mainScreen = data['main_screen'] as String? ?? mainScreen;
      anchor = data['anchor'] as String? ?? anchor;
      labelsButtons = data['labels_buttons'] as bool? ?? labelsButtons;
      haptics = data['haptics'] as bool? ?? haptics;
      hapticIntensity = _clampHapticIntensity(
        (data['haptic_intensity'] as num?)?.toInt() ?? hapticIntensity,
      );
      rightHanded = data['right_handed'] as bool? ?? rightHanded;
      serialPhoto = data['serial_photo'] as bool? ?? serialPhoto;
      serialVideo = data['serial_video'] as bool? ?? serialVideo;
      notificationsEnabled =
          data['notifications_enabled'] as bool? ?? notificationsEnabled;
      cameraEnabled = data['camera_enabled'] as bool? ?? cameraEnabled;
      microphoneEnabled =
          data['microphone_enabled'] as bool? ?? microphoneEnabled;
      geolocationEnabled =
          data['geolocation_enabled'] as bool? ?? geolocationEnabled;
      blockAppearance = data['block_appearance'] as bool? ?? blockAppearance;
      blockInterface = data['block_interface'] as bool? ?? blockInterface;
      blockData = data['block_data'] as bool? ?? blockData;
      blockControl = data['block_control'] as bool? ?? blockControl;
      blockPermissions = data['block_permissions'] as bool? ?? blockPermissions;
      firstRunDone = data['first_run_done'] as bool? ?? false;
      shiftEnabled = data['shift_enabled'] as bool? ?? shiftEnabled;
      mutexRoutines = data['mutex_routines'] as bool? ?? mutexRoutines;
      mutexSlots = data['mutex_slots'] as bool? ?? mutexSlots;
      mapScale = (data['map_scale'] as num?)?.toInt() ?? mapScale;
      mutexShift = data['mutex_shift'] as bool? ?? mutexShift;

      final ds = data['default_slots'];
      if (ds is List) {
        defaultSlots = ds.map((e) => e.toString()).toSet();
      }

      kBlockGap = (data['k_block_gap'] as num?)?.toDouble() ?? kBlockGap;
      kFramePad = (data['k_frame_pad'] as num?)?.toDouble() ?? kFramePad;
      kNumberSmall =
          (data['k_number_small'] as num?)?.toDouble() ?? kNumberSmall;
      kRadius = (data['k_radius'] as num?)?.toDouble() ?? kRadius;
      kStroke = (data['k_stroke'] as num?)?.toDouble() ?? kStroke;
      blockPadH = (data['k_block_pad_h'] as num?)?.toDouble() ?? blockPadH;
      blockPadV = (data['k_block_pad_v'] as num?)?.toDouble() ?? blockPadV;
      sheenStart = (data['sheen_start'] as num?)?.toDouble() ?? sheenStart;
      sheenEnd = (data['sheen_end'] as num?)?.toDouble() ?? sheenEnd;
      sheenSignalStart =
          (data['sheen_signal_start'] as num?)?.toDouble() ?? sheenSignalStart;
      sheenSignalEnd =
          (data['sheen_signal_end'] as num?)?.toDouble() ?? sheenSignalEnd;
      sheenDisabledStart =
          (data['sheen_disabled_start'] as num?)?.toDouble() ??
          sheenDisabledStart;
      sheenDisabledEnd =
          (data['sheen_disabled_end'] as num?)?.toDouble() ?? sheenDisabledEnd;
    } catch (_) {}
    _themes.ensureThemes();
  }

  Future<void> _loadFromFile() async {
    final data = await _file.read();
    if (data == null) return;

    final schema = (data['schema'] as num?)?.toInt() ?? 0;

    final rawThemes = data['themes'];
    final hadCustom = rawThemes is Map && rawThemes.containsKey('custom');
    if (rawThemes is Map) _themes.parseThemes(rawThemes);
    _themes.customEnabled =
        data['theme_custom'] as bool? ?? _themes.customEnabled;
    _migrateTheme(data);

    scale = (data['scale'] as num?)?.toDouble() ?? scale;
    lang = data['lang'] as String? ?? lang;
    mainScreen = data['main_screen'] as String? ?? mainScreen;
    anchor = data['anchor'] as String? ?? anchor;
    labelsButtons = data['labels_buttons'] as bool? ?? labelsButtons;
    haptics = data['haptics'] as bool? ?? haptics;
    hapticIntensity = _clampHapticIntensity(
      (data['haptic_intensity'] as num?)?.toInt() ?? hapticIntensity,
    );
    rightHanded = data['right_handed'] as bool? ?? rightHanded;
    serialPhoto = data['serial_photo'] as bool? ?? serialPhoto;
    serialVideo = data['serial_video'] as bool? ?? serialVideo;
    notificationsEnabled =
        data['notifications_enabled'] as bool? ?? notificationsEnabled;
    cameraEnabled = data['camera_enabled'] as bool? ?? cameraEnabled;
    microphoneEnabled =
        data['microphone_enabled'] as bool? ?? microphoneEnabled;
    geolocationEnabled =
        data['geolocation_enabled'] as bool? ?? geolocationEnabled;
    blockAppearance = data['block_appearance'] as bool? ?? blockAppearance;
    blockInterface = data['block_interface'] as bool? ?? blockInterface;
    blockData = data['block_data'] as bool? ?? blockData;
    blockControl = data['block_control'] as bool? ?? blockControl;
    blockPermissions = data['block_permissions'] as bool? ?? blockPermissions;
    firstRunDone = data['first_run_done'] as bool? ?? true;
    shiftEnabled = data['shift_enabled'] as bool? ?? shiftEnabled;
    mutexRoutines = data['mutex_routines'] as bool? ?? mutexRoutines;
    mutexSlots = data['mutex_slots'] as bool? ?? mutexSlots;
    _bortTime.loadJson(data);
    _draftsStore.loadJson(data);

    mapScale = (data['map_scale'] as num?)?.toInt() ?? mapScale;
    mutexShift = data['mutex_shift'] as bool? ?? mutexShift;

    final sData = data['shifts'];
    if (sData is Map) {
      shifts.clear();
      for (final k in sData.keys) {
        final fId = int.tryParse(k.toString());
        if (fId == null) continue;
        final v = sData[k];
        if (v is Map) {
          final state = FieldShiftState();
          state.loadJson(Map<String, dynamic>.from(v));
          shifts[fId] = state;
        }
      }
    }

    final ds = data['default_slots'];
    if (ds is List) {
      defaultSlots = ds.map((e) => e.toString()).toSet();
    }

    lastExportId = (data['last_export_id'] as num?)?.toInt() ?? lastExportId;
    lastRereadId = (data['last_reread_id'] as num?)?.toInt() ?? lastRereadId;
    lastOpenedCalendarMonth = (data['last_opened_calendar_month'] as num?)
        ?.toInt();

    kBlockGap = (data['k_block_gap'] as num?)?.toDouble() ?? kBlockGap;
    kFramePad = (data['k_frame_pad'] as num?)?.toDouble() ?? kFramePad;
    kNumberSmall = (data['k_number_small'] as num?)?.toDouble() ?? kNumberSmall;
    kRadius = (data['k_radius'] as num?)?.toDouble() ?? kRadius;
    kStroke = (data['k_stroke'] as num?)?.toDouble() ?? kStroke;
    blockPadH = (data['k_block_pad_h'] as num?)?.toDouble() ?? blockPadH;
    blockPadV = (data['k_block_pad_v'] as num?)?.toDouble() ?? blockPadV;
    sheenStart = (data['sheen_start'] as num?)?.toDouble() ?? sheenStart;
    sheenEnd = (data['sheen_end'] as num?)?.toDouble() ?? sheenEnd;
    sheenSignalStart =
        (data['sheen_signal_start'] as num?)?.toDouble() ?? sheenSignalStart;
    sheenSignalEnd =
        (data['sheen_signal_end'] as num?)?.toDouble() ?? sheenSignalEnd;
    sheenDisabledStart =
        (data['sheen_disabled_start'] as num?)?.toDouble() ??
        sheenDisabledStart;
    sheenDisabledEnd =
        (data['sheen_disabled_end'] as num?)?.toDouble() ?? sheenDisabledEnd;

    final cb = data['collapsed_blocks'];
    if (cb is Map) {
      collapsedBlocks = {};
      for (final k in cb.keys) {
        final id = int.tryParse(k.toString());
        if (id == null) continue;
        final v = cb[k];
        if (v is List) {
          collapsedBlocks[id] = v.map((e) => e.toString()).toSet();
        }
      }
    }

    Set<int> readIdSet(dynamic value) {
      if (value is! List) return <int>{};
      return value
          .map((item) => item is num ? item.toInt() : int.tryParse('$item'))
          .whereType<int>()
          .toSet();
    }

    routineTreeExpanded = readIdSet(data['routine_tree_expanded']);
    routineTreeDoneExpanded = readIdSet(data['routine_tree_done_expanded']);
    routineTreeAllFieldsExpanded = readIdSet(
      data['routine_tree_all_fields_expanded'],
    );
    routineTreeOrphansExpanded =
        data['routine_tree_orphans_expanded'] as bool? ??
        routineTreeOrphansExpanded;
    routineTreeOrphansDoneExpanded =
        data['routine_tree_orphans_done_expanded'] as bool? ??
        routineTreeOrphansDoneExpanded;
    routineTreeExpandedAll =
        data['routine_tree_expanded_all'] as bool? ?? routineTreeExpandedAll;
    routineTreeDoneExpandedAll =
        data['routine_tree_done_expanded_all'] as bool? ??
        routineTreeDoneExpandedAll;
    routineTreeStateSaved =
        data['routine_tree_state_saved'] as bool? ??
        data.containsKey('routine_tree_expanded');
    routineShowRunning =
        data['routine_show_running'] as bool? ?? routineShowRunning;
    routineShowOpen = data['routine_show_open'] as bool? ?? routineShowOpen;
    routineShowScheduled =
        data['routine_show_scheduled'] as bool? ?? routineShowScheduled;
    routineShowCompleted =
        data['routine_show_completed'] as bool? ?? routineShowCompleted;
    routineFiltersHorizontal =
        data['routine_filters_horizontal'] as bool? ?? routineFiltersHorizontal;

    final ec = data['export_counters'];
    if (ec is Map) {
      exportCounters = {};
      for (final day in ec.keys) {
        final m = ec[day];
        if (m is Map) {
          final inner = <String, int>{};
          for (final k in m.keys) {
            inner[k.toString()] = (m[k] as num?)?.toInt() ?? 0;
          }
          exportCounters[day.toString()] = inner;
        }
      }
    }

    if (schema < 2) {
      FieldShiftState? picked;
      final ids = shifts.keys.toList()..sort();
      for (final id in ids) {
        final s = shifts[id]!;
        if (s.onShift) {
          picked = s;
          break;
        }
      }
      picked ??= ids.isEmpty ? null : shifts[ids.first];
      shifts.clear();
      if (picked != null) shifts[0] = picked;
    }

    if (schema == 2 && hadCustom) {
      final c = _themes.themes['custom'];
      if (c != null) {
        _themes.themes['custom'] = ThemeStore.invert(c);
      }
    }
  }

  void setSystemBrightness(Brightness b) {
    if (_themes.systemBrightness == b) return;
    _themes.setSystemBrightness(b);
    if (_themes.auto) {
      _themes.resolve();
      notifyListeners();
    }
  }

  Map<String, Color>? colorsForOpposite() => _themes.colorsForOpposite();

  ({Color bg, Color mid, Color fg, Color fgsignal}) runningColors() {
    final opp = colorsForOpposite();
    if (opp != null) {
      return (
        bg: opp['bg']!,
        mid: opp['mid']!,
        fg: opp['fg']!,
        fgsignal: opp['fgsignal']!,
      );
    }
    return (bg: fgsignal, mid: mid, fg: bg, fgsignal: bg);
  }

  bool isBlockCollapsed(int routineId, String kind) {
    final set = collapsedBlocks[routineId];
    if (set == null) {
      return kind != 'note' && kind != 'work';
    }
    return set.contains(kind);
  }

  void toggleBlockCollapsed(int routineId, String kind) {
    setBlockCollapsed(routineId, kind, !isBlockCollapsed(routineId, kind));
  }

  void setBlockCollapsed(
    int routineId,
    String kind,
    bool collapsed, {
    Set<String>? initiallyExpanded,
  }) {
    final current = collapsedBlocks[routineId];
    final states =
        current ??
        (initiallyExpanded == null
            ? <String>{
                for (final k in const [
                  'note',
                  'prep',
                  'transit',
                  'work',
                  'idle',
                  'closeout',
                  'summary',
                ])
                  if (k != 'note' && k != 'work') k,
              }
            : <String>{
                for (final k in const [
                  'note',
                  'prep',
                  'transit',
                  'work',
                  'idle',
                  'closeout',
                  'summary',
                ])
                  if (!initiallyExpanded.contains(k)) k,
              });
    collapsedBlocks[routineId] = states;
    if (collapsed) {
      states.add(kind);
    } else {
      states.remove(kind);
    }
    _scheduleSave();
    notifyListeners();
  }

  void setDefaultSlot(String kind, bool on) {
    if (on) {
      defaultSlots.add(kind);
    } else {
      defaultSlots.remove(kind);
    }
    _scheduleSave();
    notifyListeners();
  }

  @override
  void setLastExportId(int id) {
    lastExportId = id;
    _scheduleSave();
    notifyListeners();
  }

  void setLastOpenedCalendarMonth(int unixSec) {
    lastOpenedCalendarMonth = unixSec;
    _scheduleSave();
  }

  @override
  void setLastRereadId(int id) {
    lastRereadId = id;
    _scheduleSave();
    notifyListeners();
  }

  @override
  int nextExportIndex(String objectKey) {
    final n = DateTime.now();
    final day =
        '${n.year.toString().padLeft(4, '0')}'
        '${n.month.toString().padLeft(2, '0')}'
        '${n.day.toString().padLeft(2, '0')}';
    exportCounters.removeWhere((k, _) => k != day);
    final m = exportCounters.putIfAbsent(day, () => <String, int>{});
    final idx = (m[objectKey] ?? 0);
    m[objectKey] = idx + 1;
    _scheduleSave();
    return idx;
  }

  void pulseBort() {
    _bortTime.pulse();
    _scheduleSave();
  }

  void tickBort() {
    _bortTime.tick();
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (now - _lastDayBoundaryCheck >= 30) {
      _lastDayBoundaryCheck = now;
      final oldDayStart = _bortTime.previousDayStart;
      final newDayStart = _bortTime.checkDayBoundary();
      if (newDayStart > 0) {
        if (shiftEnabled) _recordShiftDay(0, newDayStart, oldDayStart);
        _recordBortDay(newDayStart, oldDayStart);
        final s = shiftFor(0);
        s.totalShiftSeconds = 0;
        if (s.onShift &&
            s.shiftStartedAt != null &&
            s.shiftStartedAt! < newDayStart) {
          s.shiftStartedAt = newDayStart;
        }
        s.shiftEdited = false;
        notifyListeners();
      }
    }
  }

  void setShiftTime(int fieldId, int seconds) {
    if (!shiftEnabled) return;
    final s = shiftFor(0);
    if (s.onShift) {
      s.totalShiftSeconds = seconds;
      s.shiftStartedAt = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      s.shiftEdited = false;
    } else {
      s.totalShiftSeconds = seconds;
      s.shiftStartedAt = null;
      s.shiftEdited = seconds > 0;
    }
    _scheduleSave();
    notifyListeners();
  }

  Future<void> resetCache() async {
    await _file.delete();
    _themes.themes = {};
    _themes.customEnabled = false;
    _themes.auto = true;
    _themes.night = false;
    _draftsStore.reset();
    _bortTime.reset();
    shiftHistory.reset();
    bortHistory.reset();
    shifts.clear();
    mapScale = 64;
    mutexShift = true;
    collapsedBlocks = {};
    routineTreeExpanded = {};
    routineTreeDoneExpanded = {};
    routineTreeAllFieldsExpanded = {};
    routineTreeOrphansExpanded = true;
    routineTreeOrphansDoneExpanded = false;
    routineTreeExpandedAll = false;
    routineTreeDoneExpandedAll = false;
    routineTreeStateSaved = false;
    routineShowRunning = false;
    routineShowOpen = true;
    routineShowScheduled = false;
    routineShowCompleted = false;
    routineFiltersHorizontal = true;
    exportCounters = {};
    defaultSlots = {'work'};
    mutexRoutines = false;
    mutexSlots = true;
    shiftEnabled = true;
    rightHanded = true;
    blockControl = false;
    lastExportId = 0;
    lastRereadId = 0;
    mainScreen = 'routines';
    kBlockGap = 0.1;
    kFramePad = 0.1875;
    kRadius = 0.15;
    kStroke = 0.0075;
    blockPadH = 1.0;
    blockPadV = 0.5;
    sheenStart = 0.6;
    sheenEnd = 0.8;
    sheenSignalStart = 0.6;
    sheenSignalEnd = 0.8;
    sheenDisabledStart = 0.2;
    sheenDisabledEnd = 0.4;
    await _loadDefaults();
    NotificationService.enabled = notificationsEnabled;
    _applyFirstLaunchLayout();
    _themes.resolve();
    await _saveToFile();
    notifyListeners();
  }

  Future<void> saveNow() async {
    await _file.writeNow(_buildFileMap);
  }

  void set(String key, String value) {
    _apply(key, value);
    _scheduleSave();
    notifyListeners();
  }

  void setSilent(String key, String value) {
    _apply(key, value);
    _scheduleSave();
  }

  void setBool(String key, bool v) {
    _apply(key, v ? 'true' : 'false');
    _scheduleSave();
    notifyListeners();
  }

  void setInt(String key, int v) {
    _apply(key, v.toString());
    _scheduleSave();
    notifyListeners();
  }

  void setDraft(String key, String text) {
    _draftsStore.setDraft(key, text);
  }

  void clearDraft(String key) {
    _draftsStore.clearDraft(key);
  }

  void markTraceSent(String key) {
    _draftsStore.markSent(key);
    notifyListeners();
  }

  static String traceDraftKey(int objectId, String slot) =>
      DraftsStore.traceKey(objectId, slot);

  void startShift(int fieldId, {int? at}) {
    if (!shiftEnabled) return;
    final s = shiftFor(0);
    if (s.onShift) return;
    final now = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    s.onShift = true;
    s.shiftStartedAt = now;
    s.shiftEdited = false;
    _journal?.log(
      type: JournalType.actor,
      body: jsonEncode({'action': 'shift_start', 'field_id': fieldId}),
      time: at,
    );
    _scheduleSave();
    notifyListeners();
  }

  void stopShift(int fieldId, {int? at}) {
    final s = shiftFor(0);
    if (!s.onShift) return;
    final now = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (s.shiftStartedAt != null) {
      s.totalShiftSeconds += now - s.shiftStartedAt!;
    }
    s.onShift = false;
    s.shiftStartedAt = null;
    _journal?.log(
      type: JournalType.actor,
      body: jsonEncode({'action': 'shift_stop', 'field_id': fieldId}),
      time: at,
    );
    _scheduleSave();
    notifyListeners();
  }

  int shiftSecondsNow(int fieldId) {
    final s = shiftFor(0);
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final dayStart = _bortTime.dayStartBefore(DateTime.now());
    return ShiftAccounting.secondsAt(
      accumulatedSeconds: s.totalShiftSeconds,
      startedAt: s.shiftStartedAt,
      now: now,
      dayStart: dayStart,
    );
  }

  void _apply(String key, String value) {
    if (_themes.applyThemeKey(key, value)) return;

    switch (key) {
      case 'theme_custom':
        _themes.customEnabled = _parseBool(value) ?? _themes.customEnabled;
        break;
      case 'theme_night':
        _themes.night = _parseBool(value) ?? _themes.night;
        break;
      case 'theme_auto':
        _themes.auto = _parseBool(value) ?? _themes.auto;
        break;
      case 'scale':
        scale = double.tryParse(value) ?? scale;
        break;
      case 'lang':
        lang = value;
        break;
      case 'main_screen':
        mainScreen = value;
        break;
      case 'anchor':
        anchor = value;
        break;
      case 'labels_buttons':
        labelsButtons = _parseBool(value) ?? labelsButtons;
        break;
      case 'haptics':
        haptics = _parseBool(value) ?? haptics;
        break;
      case 'haptic_intensity':
        final intensity = int.tryParse(value);
        if (intensity != null) {
          hapticIntensity = _clampHapticIntensity(intensity);
        }
        break;
      case 'right_handed':
        rightHanded = _parseBool(value) ?? rightHanded;
        break;
      case 'serial_photo':
        serialPhoto = _parseBool(value) ?? serialPhoto;
        break;
      case 'serial_video':
        serialVideo = _parseBool(value) ?? serialVideo;
        break;
      case 'notifications_enabled':
        {
          final nv = _parseBool(value) ?? notificationsEnabled;
          if (nv == notificationsEnabled) break;
          notificationsEnabled = nv;
          NotificationService.enabled = nv;
          if (!nv) {
            // Cancel scheduled and ongoing notifications so nothing
            // fires while notifications are disabled in the app; the
            // OS permission is not revoked.
            unawaited(NotificationService.cancelAll());
          }
        }
        break;
      case 'camera_enabled':
        cameraEnabled = _parseBool(value) ?? cameraEnabled;
        break;
      case 'microphone_enabled':
        microphoneEnabled = _parseBool(value) ?? microphoneEnabled;
        break;
      case 'geolocation_enabled':
        geolocationEnabled = _parseBool(value) ?? geolocationEnabled;
        break;
      case 'first_run_done':
        firstRunDone = _parseBool(value) ?? firstRunDone;
        break;
      case 'block_appearance':
        blockAppearance = _parseBool(value) ?? blockAppearance;
        break;
      case 'block_interface':
        blockInterface = _parseBool(value) ?? blockInterface;
        break;
      case 'block_data':
        blockData = _parseBool(value) ?? blockData;
        break;
      case 'block_control':
        blockControl = _parseBool(value) ?? blockControl;
        break;
      case 'block_permissions':
        blockPermissions = _parseBool(value) ?? blockPermissions;
        break;
      case 'mutex_routines':
        mutexRoutines = _parseBool(value) ?? mutexRoutines;
        break;
      case 'mutex_slots':
        mutexSlots = _parseBool(value) ?? mutexSlots;
        break;
      case 'mutex_shift':
        mutexShift = _parseBool(value) ?? mutexShift;
        break;
      case 'shift_enabled':
        final v = _parseBool(value) ?? shiftEnabled;
        if (v == shiftEnabled) break;
        shiftEnabled = v;
        if (!v) {
          final s = shiftFor(0);
          if (s.onShift) {
            final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
            if (s.shiftStartedAt != null) {
              s.totalShiftSeconds += now - s.shiftStartedAt!;
            }
            s.onShift = false;
            s.shiftStartedAt = null;
            _journal?.log(
              type: JournalType.actor,
              body: jsonEncode({'action': 'shift_stop', 'field_id': 0}),
            );
          }
        }
        break;
      case 'midnight':
        break;
      case 'map_scale':
        mapScale = int.tryParse(value) ?? mapScale;
        break;
      case 'k_block_gap':
        kBlockGap = double.tryParse(value) ?? kBlockGap;
        break;
      case 'k_frame_pad':
        kFramePad = double.tryParse(value) ?? kFramePad;
        break;
      case 'k_number_small':
        kNumberSmall = double.tryParse(value) ?? kNumberSmall;
        break;
      case 'k_radius':
        kRadius = double.tryParse(value) ?? kRadius;
        break;
      case 'k_stroke':
        kStroke = double.tryParse(value) ?? kStroke;
        break;
      case 'k_block_pad_h':
        blockPadH = double.tryParse(value) ?? blockPadH;
        break;
      case 'k_block_pad_v':
        blockPadV = double.tryParse(value) ?? blockPadV;
        break;
      case 'sheen_start':
        sheenStart = double.tryParse(value) ?? sheenStart;
        break;
      case 'sheen_end':
        sheenEnd = double.tryParse(value) ?? sheenEnd;
        break;
      case 'sheen_signal_start':
        sheenSignalStart = double.tryParse(value) ?? sheenSignalStart;
        break;
      case 'sheen_signal_end':
        sheenSignalEnd = double.tryParse(value) ?? sheenSignalEnd;
        break;
      case 'sheen_disabled_start':
        sheenDisabledStart = double.tryParse(value) ?? sheenDisabledStart;
        break;
      case 'sheen_disabled_end':
        sheenDisabledEnd = double.tryParse(value) ?? sheenDisabledEnd;
        break;
    }
  }

  bool? _parseBool(String s) {
    final t = s.trim().toLowerCase();
    if (t == 'true' || t == '1' || t == 'yes') return true;
    if (t == 'false' || t == '0' || t == 'no') return false;
    return null;
  }

  static int _clampHapticIntensity(int value) => value.clamp(0, 2);

  void _scheduleSave() {
    _file.schedule(_buildFileMap);
  }

  Future<void> _saveToFile() async {
    await _file.write(_buildFileMap());
  }

  Map<String, dynamic> _buildFileMap() {
    final cbOut = <String, dynamic>{};
    for (final e in collapsedBlocks.entries) {
      cbOut['${e.key}'] = e.value.toList();
    }
    final ecOut = <String, dynamic>{};
    for (final d in exportCounters.entries) {
      ecOut[d.key] = Map<String, int>.from(d.value);
    }
    final sOut = <String, dynamic>{};
    for (final e in shifts.entries) {
      sOut[e.key.toString()] = e.value.toJson();
    }
    return <String, dynamic>{
      'schema': _schemaVersion,
      'themes': _themes.toJson(),
      'theme_custom': _themes.customEnabled,
      'theme_night': _themes.night,
      'theme_auto': _themes.auto,
      'scale': scale,
      'lang': lang,
      'main_screen': mainScreen,
      'anchor': anchor,
      'labels_buttons': labelsButtons,
      'haptics': haptics,
      'haptic_intensity': hapticIntensity,
      'right_handed': rightHanded,
      'serial_photo': serialPhoto,
      'serial_video': serialVideo,
      'notifications_enabled': notificationsEnabled,
      'camera_enabled': cameraEnabled,
      'microphone_enabled': microphoneEnabled,
      'geolocation_enabled': geolocationEnabled,
      'block_appearance': blockAppearance,
      'block_interface': blockInterface,
      'block_data': blockData,
      'block_control': blockControl,
      'block_permissions': blockPermissions,
      'first_run_done': firstRunDone,
      'shift_enabled': shiftEnabled,
      'mutex_routines': mutexRoutines,
      'mutex_slots': mutexSlots,
      'map_scale': mapScale,
      'mutex_shift': mutexShift,
      'default_slots': defaultSlots.toList(),
      'last_export_id': lastExportId,
      'last_reread_id': lastRereadId,
      'last_opened_calendar_month': lastOpenedCalendarMonth,
      'k_block_gap': kBlockGap,
      'k_frame_pad': kFramePad,
      'k_number_small': kNumberSmall,
      'k_radius': kRadius,
      'k_stroke': kStroke,
      'k_block_pad_h': blockPadH,
      'k_block_pad_v': blockPadV,
      'sheen_start': sheenStart,
      'sheen_end': sheenEnd,
      'sheen_signal_start': sheenSignalStart,
      'sheen_signal_end': sheenSignalEnd,
      'sheen_disabled_start': sheenDisabledStart,
      'sheen_disabled_end': sheenDisabledEnd,
      'collapsed_blocks': cbOut,
      'routine_tree_expanded': routineTreeExpanded.toList(),
      'routine_tree_done_expanded': routineTreeDoneExpanded.toList(),
      'routine_tree_all_fields_expanded': routineTreeAllFieldsExpanded.toList(),
      'routine_tree_orphans_expanded': routineTreeOrphansExpanded,
      'routine_tree_orphans_done_expanded': routineTreeOrphansDoneExpanded,
      'routine_tree_expanded_all': routineTreeExpandedAll,
      'routine_tree_done_expanded_all': routineTreeDoneExpandedAll,
      'routine_tree_state_saved': routineTreeStateSaved,
      'routine_show_running': routineShowRunning,
      'routine_show_open': routineShowOpen,
      'routine_show_scheduled': routineShowScheduled,
      'routine_show_completed': routineShowCompleted,
      'routine_filters_horizontal': routineFiltersHorizontal,
      'export_counters': ecOut,
      'shifts': sOut,
      ..._bortTime.toJson(),
      ..._draftsStore.toJson(),
    };
  }

  String colorToHex(Color c) => _colorToHex(c);

  static String _colorToHex(Color c) {
    final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }

  Map<String, String> get allAsStrings {
    final out = <String, String>{};
    out.addAll(_themes.toFlatStrings());
    out['theme_custom'] = _themes.customEnabled.toString();
    out['theme_night'] = _themes.night.toString();
    out['theme_auto'] = _themes.auto.toString();
    out['scale'] = scale.toStringAsFixed(2);
    out['lang'] = lang;
    out['main_screen'] = mainScreen;
    out['labels_buttons'] = labelsButtons.toString();
    out['haptics'] = haptics.toString();
    out['haptic_intensity'] = hapticIntensity.toString();
    out['right_handed'] = rightHanded.toString();
    out['serial_photo'] = serialPhoto.toString();
    out['serial_video'] = serialVideo.toString();
    out['notifications_enabled'] = notificationsEnabled.toString();
    out['camera_enabled'] = cameraEnabled.toString();
    out['microphone_enabled'] = microphoneEnabled.toString();
    out['geolocation_enabled'] = geolocationEnabled.toString();
    out['first_run_done'] = firstRunDone.toString();
    out['block_appearance'] = blockAppearance.toString();
    out['block_interface'] = blockInterface.toString();
    out['block_data'] = blockData.toString();
    out['block_control'] = blockControl.toString();
    out['block_permissions'] = blockPermissions.toString();
    out['shift_enabled'] = shiftEnabled.toString();
    out['mutex_routines'] = mutexRoutines.toString();
    out['mutex_slots'] = mutexSlots.toString();
    out['map_scale'] = mapScale.toString();
    out['mutex_shift'] = mutexShift.toString();
    out['k_block_gap'] = kBlockGap.toStringAsFixed(4);
    out['k_frame_pad'] = kFramePad.toStringAsFixed(4);
    out['k_number_small'] = kNumberSmall.toStringAsFixed(4);
    out['k_radius'] = kRadius.toStringAsFixed(4);
    out['k_stroke'] = kStroke.toStringAsFixed(4);
    out['k_block_pad_h'] = blockPadH.toStringAsFixed(2);
    out['k_block_pad_v'] = blockPadV.toStringAsFixed(2);
    out['sheen_start'] = sheenStart.toStringAsFixed(2);
    out['sheen_end'] = sheenEnd.toStringAsFixed(2);
    out['sheen_signal_start'] = sheenSignalStart.toStringAsFixed(2);
    out['sheen_signal_end'] = sheenSignalEnd.toStringAsFixed(2);
    out['sheen_disabled_start'] = sheenDisabledStart.toStringAsFixed(2);
    out['sheen_disabled_end'] = sheenDisabledEnd.toStringAsFixed(2);
    return out;
  }

  static const Map<String, String> settingTypes = {
    'theme_custom': 'bool',
    'theme_night': 'bool',
    'theme_auto': 'bool',
    'scale': 'string',
    'lang': 'string',
    'main_screen': 'string',
    'labels_buttons': 'bool',
    'haptics': 'bool',
    'right_handed': 'bool',
    'serial_photo': 'bool',
    'serial_video': 'bool',
    'notifications_enabled': 'bool',
    'camera_enabled': 'bool',
    'microphone_enabled': 'bool',
    'geolocation_enabled': 'bool',
    'mutex_routines': 'bool',
    'mutex_slots': 'bool',
    'mutex_shift': 'bool',
    'shift_enabled': 'bool',
    'map_scale': 'string',
    'k_block_gap': 'string',
    'k_frame_pad': 'string',
    'k_number_small': 'string',
    'k_radius': 'string',
    'k_stroke': 'string',
    'k_block_pad_h': 'string',
    'k_block_pad_v': 'string',
    'sheen_start': 'string',
    'sheen_end': 'string',
    'sheen_signal_start': 'string',
    'sheen_signal_end': 'string',
    'sheen_disabled_start': 'string',
    'sheen_disabled_end': 'string',
  };

  static const Set<String> readOnlyKeys = {};
}
