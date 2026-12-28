// Rubka technical panel: a debug-only diagnostic list refreshed on
// rebuild. Labels stay Latin on purpose — this block is for the
// developer and is not localized.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/features/fields/application/providers.dart';
import 'package:polyrutina/features/routines/application/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/traces/application/providers.dart';
import 'package:polyrutina/features/traces/domain/trace.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/widgets/bort_field.dart';
import 'package:polyrutina/shared/presentation/widgets/block.dart';
import 'package:polyrutina/features/settings/presentation/rubka_columns.dart';

class RubkaTech extends ConsumerStatefulWidget {
  final int parity;

  const RubkaTech({super.key, this.parity = 5});

  @override
  ConsumerState<RubkaTech> createState() => _RubkaTechState();
}

class _RubkaTechState extends ConsumerState<RubkaTech> {
  bool _open = false;

  String _date(int unixSec) {
    final d = DateTime.fromMillisecondsSinceEpoch(unixSec * 1000);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final bort = ref.watch(operationalLayerProvider);
    final journal = ref.watch(journalLayerProvider);
    final routines = ref.watch(routineLayerProvider);
    final fields = ref.watch(fieldLayerProvider);
    final traces = ref.watch(traceLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final side = PultScope.of(context).smallSide;
    final metrics = BortMetrics.of(context, compact: true);
    final titleSize = metrics.textSize(
      _open ? BortTextRole.caption : BortTextRole.header,
    );
    final markSize = metrics.textSize(BortTextRole.caption);
    final pad = side * bort.kFramePad;
    final gap = side * bort.kBlockGap;
    final strokeW = side * bort.kStroke;
    final radiusW = side * bort.kRadius;

    final allRoutines = routines.routines;
    final liveRoutines = allRoutines.where((r) => !r.deleted).length;
    final doneRoutines = allRoutines.where((r) => r.completed).length;
    final repeatRoutines = allRoutines.where((r) => r.hasRepeat).length;
    final deletedRoutines = allRoutines.where((r) => r.deleted).length;
    final overdueRoutines = allRoutines
        .where((r) => !r.deleted && !r.completed && r.isOverdue)
        .length;

    final allFields = fields.nodes.values;
    final rootFields = allFields.where((f) => f.isRoot).length;
    final orphanFields = allFields
        .where((f) => !f.isRoot && f.parents.isEmpty)
        .length;

    final allTraces = traces.traces.values;
    final textTraces = allTraces
        .where((t) => t.kind == TraceKind.text && !t.deleted)
        .length;
    final checklistTraces = allTraces
        .where((t) => t.kind == TraceKind.checklist && !t.deleted)
        .length;
    final withFiles = allTraces
        .where((t) => !t.deleted && t.files.isNotEmpty)
        .length;
    final deletedTraces = allTraces.where((t) => t.deleted).length;

    final media = <String, int>{};
    for (final t in allTraces) {
      if (t.deleted) continue;
      for (final f in t.files) {
        media[f.kind] = (media[f.kind] ?? 0) + 1;
      }
    }
    final mediaTotal = media.values.fold<int>(0, (s, v) => s + v);

    final device = bort.deviceId.length > 8
        ? bort.deviceId.substring(0, 8)
        : bort.deviceId;

    final rows = <(String, String)>[
      ('disputable', '${journal.disputableCount}'),
      ('noop', '${journal.noopCount}'),
      ('affected', '${journal.affectedByDisputable.length}'),
      ('routines', '${allRoutines.length}'),
      ('routines.live', '$liveRoutines'),
      ('routines.done', '$doneRoutines'),
      ('routines.repeat', '$repeatRoutines'),
      ('routines.deleted', '$deletedRoutines'),
      ('routines.overdue', '$overdueRoutines'),
      ('fields', '${fields.nodes.length}'),
      ('fields.roots', '$rootFields'),
      ('fields.orphans', '$orphanFields'),
      ('traces', '${allTraces.length}'),
      ('traces.text', '$textTraces'),
      ('traces.checklist', '$checklistTraces'),
      ('traces.withfiles', '$withFiles'),
      ('traces.deleted', '$deletedTraces'),
      ('media', '$mediaTotal'),
      for (final kind in MediaKind.all)
        ('media.$kind', '${media[kind] ?? 0}'),
      ('device', device),
      ('first_run', _date(bort.firstRunUnixSec)),
    ];

    final sheenFields = <Widget>[
      for (final key in const [
        'sheen_start',
        'sheen_end',
        'sheen_signal_start',
        'sheen_signal_end',
        'sheen_disabled_start',
        'sheen_disabled_end',
      ])
        Padding(
          padding: EdgeInsets.symmetric(vertical: side * 0.06),
          child: Row(
            children: [
              SizedBox(
                width: side * 5,
                child: Text(
                  key,
                  style: TextStyle(
                    color: bort.mid,
                    fontFamily: 'monospace',
                    fontSize: metrics.smallFontSize,
                  ),
                ),
              ),
              Expanded(
                child: BortField(
                  initial: bort.allAsStrings[key] ?? '',
                  fg: bort.fg,
                  readOnly: false,
                  onCommit: (v) async => bort.set(key, v),
                ),
              ),
            ],
          ),
        ),
    ];

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Temporary: live-tunable sheen insets come first.
        ...sheenFields,
        RubkaSectionDivider(
          title: const SizedBox.shrink(),
          side: side,
          color: bort.mid,
          lineWidth: metrics.stroke,
          parity: widget.parity,
          rightHanded: bort.rightHanded,
        ),
        for (final row in rows)
          Padding(
            padding: EdgeInsets.symmetric(vertical: side * 0.03),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: side * 5,
                  child: Text(
                    row.$1,
                    style: TextStyle(
                      color: bort.mid,
                      fontFamily: 'monospace',
                      fontSize: metrics.smallFontSize,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    row.$2,
                    style: TextStyle(
                      color: bort.fg,
                      fontFamily: 'monospace',
                      fontSize: metrics.smallFontSize,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    return Block(
      title: i18n.t('block.tech'),
      collapsed: !_open,
      onToggleCollapsed: () => setState(() => _open = !_open),
      bg: bort.bg,
      dim: bort.mid,
      fg: bort.fg,
      signal: bort.fgsignal,
      titleColor: bort.fgsignal,
      titleSize: titleSize,
      expandMarkSize: markSize,
      pad: pad,
      gap: gap,
      strokeW: strokeW,
      radiusW: radiusW,
      parity: widget.parity,
      sheen: true,
      child: body,
    );
  }
}