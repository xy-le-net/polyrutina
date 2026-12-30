// Routine list from RoutineLayer and FieldLayer, with tree and filter controls.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/shared/application/app_actions.dart';
import 'package:polyrutina/shared/application/provider_read.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/traces/application/providers.dart';
import 'package:polyrutina/features/fields/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/features/routines/application/providers.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/core/application/ticker.dart';
import 'package:polyrutina/shared/presentation/widgets/bort_field.dart';
import 'package:polyrutina/shared/presentation/control_row.dart';
import 'package:polyrutina/shared/presentation/widgets/action_row.dart';
import 'package:polyrutina/shared/presentation/widgets/dialog_frame.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_sheet.dart';
import 'package:polyrutina/shared/presentation/widgets/link_path.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';
import 'package:polyrutina/features/routines/presentation/routine_plate.dart';
import 'package:polyrutina/features/settings/presentation/shift_row.dart';

typedef _RoutineSectionBuilder =
    Widget Function(BuildContext context, int localIndex, int globalIndex);

class _RoutineListSection {
  const _RoutineListSection({
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;
  final _RoutineSectionBuilder itemBuilder;
}

class _RoutineListModel {
  _RoutineListModel(List<_RoutineListSection> sections)
    : sections = List.unmodifiable(sections),
      _sectionEnds = [] {
    var count = 0;
    for (final section in this.sections) {
      count += section.itemCount;
      _sectionEnds.add(count);
    }
    itemCount = count;
  }

  final List<_RoutineListSection> sections;
  final List<int> _sectionEnds;
  late final int itemCount;

  Widget itemAt(BuildContext context, int index) {
    if (index < 0 || index >= itemCount) {
      throw RangeError.index(index, sections);
    }

    var low = 0;
    var high = _sectionEnds.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (index < _sectionEnds[middle]) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }

    final start = low == 0 ? 0 : _sectionEnds[low - 1];
    return sections[low].itemBuilder(context, index - start, index);
  }
}

// Visible buckets for one field node. Categories are independent
// filter buckets: each routine is classified into exactly one bucket,
// and the flag selects which buckets show.
class _RoutineGroups {
  final List<Routine> running = [];
  final List<Routine> open = [];
  final List<Routine> scheduled = [];
  final List<Routine> completed = [];

  bool get isEmpty =>
      running.isEmpty && open.isEmpty && scheduled.isEmpty && completed.isEmpty;
}

class _FieldTreePlan {
  const _FieldTreePlan({
    required this.node,
    required this.depth,
    required this.expanded,
    required this.hasChildren,
    required this.groups,
    required this.traceCount,
    required this.children,
    required this.childEnds,
    required this.itemCount,
    required this.groupItems,
  });

  final Field node;
  final int depth;
  final bool expanded;
  final bool hasChildren;
  final _RoutineGroups groups;
  final int traceCount;
  final List<_FieldTreePlan> children;
  final List<int> childEnds;
  final int itemCount;
  final List<_NodeRow> groupItems;
}

sealed class _NodeRow {}

class _DividerRow extends _NodeRow {}

class _RoutineRow extends _NodeRow {
  _RoutineRow(this.routine);
  final Routine routine;
}

class RoutinesTab extends ConsumerStatefulWidget {
  const RoutinesTab({super.key});

  @override
  ConsumerState<RoutinesTab> createState() => _RoutinesTabState();
}

class _RoutinesTabState extends ConsumerState<RoutinesTab> {
  AppTicker? _ticker;

  // Keys of the built routine rows, in display order: the first row
  // whose top is at or above the viewport top (the first visible one)
  // determines the path shown under the control row.
  final List<GlobalKey> _routineRowKeys = [];
  int? _firstVisibleRoutineId;
  final ScrollController _listScroll = ScrollController();

  final Set<int> _expanded = {};
  final Set<int> _expandedDone = {};
  final Set<int> _expandedAllFields = {};
  final Set<int> _knownAllRoots = {};
  bool _orphansExpanded = true;
  bool _orphansDoneExpanded = false;
  bool _activeExpanded = false;
  bool _allDoneExpanded = false;
  bool _initializedTreeState = false;

  int _lastMinute = 0;
  int _lastSecond = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ticker = ref.read(tickerProvider);
    _ticker?.removeListener(_onTick);
    _ticker = ticker;
    _ticker?.addListener(_onTick);
    final now = DateTime.now();
    _lastMinute = now.millisecondsSinceEpoch ~/ 60000;
    _lastSecond = now.millisecondsSinceEpoch ~/ 1000;

    final fieldLayer = ref.read(fieldLayerProvider);
    if (!_initializedTreeState) {
      _initializedTreeState = true;
      final bort = ref.read(operationalLayerProvider);
      _expanded.addAll(bort.routineTreeExpanded);
      _expandedDone.addAll(bort.routineTreeDoneExpanded);
      _expandedAllFields.addAll(bort.routineTreeAllFieldsExpanded);
      _orphansExpanded = bort.routineTreeOrphansExpanded;
      _orphansDoneExpanded = bort.routineTreeOrphansDoneExpanded;
      _activeExpanded = bort.routineTreeExpandedAll;
      _allDoneExpanded = bort.routineTreeDoneExpandedAll;
      if (!bort.routineTreeStateSaved &&
          _expanded.isEmpty &&
          fieldLayer.activeFieldId != null) {
        _expanded.add(fieldLayer.activeFieldId!);
      }
    }
  }

  void _saveTreeState() {
    ref
        .read(operationalLayerProvider)
        .setRoutineTreeState(
          expanded: _expanded,
          doneExpanded: _expandedDone,
          allFieldsExpanded: _expandedAllFields,
          orphansExpanded: _orphansExpanded,
          orphansDoneExpanded: _orphansDoneExpanded,
          expandedAll: _activeExpanded,
          doneExpandedAll: _allDoneExpanded,
        );
  }

  void _onTick() {
    if (!mounted) return;
    final routineLayer = ref.read(routineLayerProvider);
    final bort = ref.read(operationalLayerProvider);

    final shiftRunning = bort.shiftEnabled && bort.onShift(0);

    final anyRunning = routineLayer.anyRunning || shiftRunning;
    if (!anyRunning) return;

    final sec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final min = sec ~/ 60;

    var subMinute = false;
    for (final r in routineLayer.routines) {
      final b = r.runningBlock;
      if (b != null && b.secondsNowAt(sec) < 60) {
        subMinute = true;
        break;
      }
    }
    if (shiftRunning && bort.shiftSecondsNow(0) < 60) {
      subMinute = true;
    }

    if (subMinute) {
      if (sec != _lastSecond) {
        _lastSecond = sec;
        setState(() {});
      }
      return;
    }
    if (min != _lastMinute) {
      _lastMinute = min;
      _lastSecond = sec;
      setState(() {});
    }
  }

  @override
  void dispose() {
    _ticker?.removeListener(_onTick);
    super.dispose();
  }

  Future<void> _create(BuildContext context) async {
    final routineLayer = ref.read(routineLayerProvider);
    final journal = readProvider(context, journalLayerProvider);
    final openRoutine = appActionsOf(context).openRoutine;
    final r = await routineLayer.createRoutine(journal);
    if (context.mounted) {
      await openRoutine(r.id, autofocusName: true);
    }
  }

  void _toggleExpand(int id) {
    setState(() {
      _activeExpanded = false;
      if (_expanded.contains(id)) {
        _expanded.remove(id);
      } else {
        _expanded.add(id);
      }
    });
    _saveTreeState();
  }

  void _toggleAllField(int id) {
    setState(() {
      _activeExpanded = false;
      if (_expandedAllFields.contains(id)) {
        _expandedAllFields.remove(id);
      } else {
        _expandedAllFields.add(id);
      }
    });
    _saveTreeState();
  }

  void _setActiveExpanded(bool expanded) {
    final fieldLayer = ref.read(fieldLayerProvider);
    setState(() {
      _activeExpanded = expanded;
      if (expanded) {
        _expanded.addAll(fieldLayer.nodes.keys);
        _expandedAllFields.addAll(
          fieldLayer.nodes.values
              .where((node) => node.isRoot && node.id != fieldLayer.rootId)
              .map((node) => node.id),
        );
      } else {
        _expanded.clear();
        _expandedAllFields.clear();
      }
      _orphansExpanded = expanded;
    });
    _saveTreeState();
  }

  Set<int> _routineFieldPathIds(Routine routine) {
    final nodes = ref.read(fieldLayerProvider).nodes;
    final selected = <int>{};
    void addPath(int id) {
      if (!selected.add(id)) return;
      for (final parentId in nodes[id]?.parents ?? const <int>[]) {
        addPath(parentId);
      }
    }

    for (final parentId in routine.fieldParents) {
      addPath(parentId);
    }
    return selected;
  }

  double _indent(int depth) => depth <= 1 ? 0.0 : (depth - 1) * 20.0;

  void _collectNodeSubs(
    int nodeId,
    int depth,
    List<PultSpec> out, {
    int? excludeId,
    bool excludeDescendants = false,
    Set<int>? selectedIds,
    required void Function(Field) onTap,
    IconData? rootIcon,
    IconData? childIcon,
  }) {
    if (nodeId == excludeId) return;
    if (excludeDescendants &&
        excludeId != null &&
        ref.read(fieldLayerProvider).isDescendant(nodeId, excludeId)) {
      return;
    }
    final node = ref.read(fieldLayerProvider).nodes[nodeId];
    if (node == null) return;

    final rightHanded = ref.read(operationalLayerProvider).rightHanded;

    out.add(
      PultSpec(
        id: 'node_${node.id}',
        icon: node.isRoot
            ? (rootIcon ?? Icons.layers)
            : (childIcon ??
                  (rightHanded
                      ? Icons.subdirectory_arrow_left
                      : Icons.subdirectory_arrow_right)),
        label: node.name.isEmpty ? '—' : node.name,
        alwaysLabel: true,
        selected: selectedIds?.contains(node.id) ?? false,
        indent: depth * 20.0,
        onTap: () => onTap(node),
      ),
    );

    for (final c in node.children) {
      _collectNodeSubs(
        c,
        depth + 1,
        out,
        excludeId: excludeId,
        excludeDescendants: excludeDescendants,
        selectedIds: selectedIds,
        onTap: onTap,
        rootIcon: rootIcon,
        childIcon: childIcon,
      );
    }
  }

  void _collectAllRootsSubs(
    List<PultSpec> out, {
    int? excludeId,
    bool excludeDescendants = false,
    Set<int>? selectedIds,
    required void Function(Field) onTap,
  }) {
    final fieldLayer = ref.read(fieldLayerProvider);
    final roots = fieldLayer.nodes.values.where((n) => n.isRoot).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    for (final r in roots) {
      _collectNodeSubs(
        r.id,
        0,
        out,
        excludeId: excludeId,
        excludeDescendants: excludeDescendants,
        selectedIds: selectedIds,
        onTap: onTap,
      );
    }
  }

  void _showRoutineActions(Routine r) {
    final i18n = readProvider(context, i18nProvider)!;
    final journal = readProvider(context, journalLayerProvider);
    final routines = readProvider(context, routineLayerProvider);
    final fields = readProvider(context, fieldLayerProvider);
    final bort = readProvider(context, operationalLayerProvider);
    final running = r.runningBlock != null;
    final rootId = fields.rootId;
    final onlyInRoot =
        rootId != null &&
        r.fieldParents.length == 1 &&
        r.fieldParents.first == rootId;
    final subs = <PultSpec>[
      PultSpec(
        id: 'dup_${r.id}',
        icon: Icons.copy,
        label: i18n.t('bort.duplicate'),
        onTap: () async {
          await routines.duplicateRoutine(
            journal,
            r.id,
            copyPrefix: i18n.t('routine.copy_prefix'),
          );
          if (mounted) setState(() {});
        },
      ),
      PultSpec(
        id: 'move_${r.id}',
        icon: Icons.drive_file_move,
        label: i18n.t('field.move_routine'),
        onTap: () => _moveRoutine(r),
      ),
      if (r.fieldParents.isNotEmpty && !onlyInRoot)
        PultSpec(
          id: 'detach_${r.id}',
          icon: Icons.link_off,
          label: i18n.t('field.detach_routine'),
          onTap: () async {
            await journal.transaction(() async {
              final root = fields.rootId;
              for (final pId in List<int>.from(r.fieldParents)) {
                await routines.detachFromField(journal, r.id, pId);
              }
              if (root != null) {
                await routines.attachToField(journal, r.id, root);
              }
            });
          },
        ),
    ];
    if (!r.completed && !running && !r.deleted) {
      subs.add(
        PultSpec(
          id: 'complete_${r.id}',
          icon: Icons.check_circle_outline,
          label: i18n.t('routine.mark_completed'),
          confirm: true,
          onTap: () {
            readProvider(context, routineLayerProvider).setCompleted(
              readProvider(context, journalLayerProvider),
              r.id,
              true,
            );
          },
        ),
      );
    }
    subs.add(
      PultSpec(
        id: 'del_${r.id}',
        icon: Icons.delete_outline,
        label: i18n.t('bort.delete'),
        confirm: true,
        confirmTitle: i18n.t('bort.delete'),
        onTap: () async {
          await readProvider(
            context,
            routineLayerProvider,
          ).deleteRoutine(readProvider(context, journalLayerProvider), r.id);
          if (mounted) setState(() {});
        },
      ),
    );
    showPultSheet(
      context: context,
      subs: subs,
      fg: bort.fg,
      bg: bort.bg,
      signal: bort.fgsignal,
      side: PultScope.of(context).smallSide,
      rightHanded: bort.rightHanded,
    );
  }

  void _moveRoutine(Routine r) {
    final i18n = readProvider(context, i18nProvider)!;
    final journal = readProvider(context, journalLayerProvider);
    final fieldLayer = readProvider(context, fieldLayerProvider);
    final routineLayer = readProvider(context, routineLayerProvider);
    final bort = readProvider(context, operationalLayerProvider);
    final rootId = fieldLayer.rootId;
    final onlyInRoot =
        rootId != null &&
        r.fieldParents.length == 1 &&
        r.fieldParents.first == rootId;
    final selectedFields = _routineFieldPathIds(r);

    final subs = <PultSpec>[
      if (r.fieldParents.isNotEmpty && !onlyInRoot)
        PultSpec(
          id: 'detach_${r.id}',
          icon: Icons.link_off,
          label: i18n.t('field.detach_routine'),
          onTap: () async {
            await journal.transaction(() async {
              final root = fieldLayer.rootId;
              for (final pId in List<int>.from(r.fieldParents)) {
                await routineLayer.detachFromField(journal, r.id, pId);
              }
              if (root != null) {
                await routineLayer.attachToField(journal, r.id, root);
              }
            });
          },
        ),
    ];

    _collectAllRootsSubs(
      subs,
      selectedIds: selectedFields,
      onTap: (n) async {
        final journal = readProvider(context, journalLayerProvider);
        final routines = readProvider(context, routineLayerProvider);
        await journal.transaction(() async {
          for (final pId in List<int>.from(r.fieldParents)) {
            await routines.detachFromField(journal, r.id, pId);
          }
          await routines.attachToField(journal, r.id, n.id);
        });
        if (mounted) {
          setState(() => _expanded.add(n.id));
          _saveTreeState();
        }
      },
    );

    if (subs.isEmpty) return;
    showPultSheet(
      context: context,
      subs: subs,
      fg: bort.fg,
      bg: bort.bg,
      signal: bort.fgsignal,
      side: PultScope.of(context).smallSide,
      rightHanded: bort.rightHanded,
    );
  }

  void _showNodeActions(int id) {
    final i18n = readProvider(context, i18nProvider)!;
    final fieldLayer = readProvider(context, fieldLayerProvider);
    final node = fieldLayer.nodes[id];
    if (node == null) return;
    final journal = readProvider(context, journalLayerProvider);
    final bort = readProvider(context, operationalLayerProvider);

    final subs = <PultSpec>[
      PultSpec(
        id: 'new_field',
        icon: Icons.add,
        label: i18n.t('field.new_field'),
        onTap: () async {
          final f = await fieldLayer.createField(journal, '');
          if (!mounted) return;
          await fieldLayer.renameNode(journal, f.id, _autoName(f.id));
          fieldLayer.setActiveField(f.id);
          if (mounted) {
            _renameNodeDialog(f.id, '');
          }
        },
      ),
    ];
    if (id != fieldLayer.rootId) {
      subs.add(
        PultSpec(
          id: 'rename_$id',
          icon: Icons.edit,
          label: i18n.t('field.rename'),
          onTap: () {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _renameNodeDialog(id, node.name);
            });
          },
        ),
      );
    }
    subs.addAll([
      PultSpec(
        id: 'add_child_$id',
        icon: Icons.subdirectory_arrow_right,
        label: i18n.t('field.new_node'),
        onTap: () => _createChildNode(id),
      ),
      PultSpec(
        id: 'attach_$id',
        icon: Icons.link,
        label: i18n.t('field.attach_routine'),
        onTap: () => _attachRoutine(id),
      ),
    ]);

    if (node.id != fieldLayer.rootId) {
      final currentParentId = node.parents.isNotEmpty
          ? node.parents.first
          : null;
      subs.add(
        PultSpec(
          id: 'move_branch_$id',
          icon: Icons.drive_file_move,
          label: i18n.t('field.move_branch'),
          onTap: () => _pickNodeForBranch(id, currentParentId),
        ),
      );
      subs.add(
        PultSpec(
          id: 'shake_$id',
          icon: Icons.cleaning_services,
          label: i18n.t('field.shake'),
          confirm: true,
          onTap: () => _shakeNode(id),
        ),
      );
      subs.add(
        PultSpec(
          id: 'burn_$id',
          icon: Icons.local_fire_department,
          label: i18n.t('field.burn'),
          confirm: true,
          confirmTitle: i18n.t('field.burn_confirm'),
          confirmLabel: i18n.t('bort.delete'),
          onTap: () async {
            final journal = readProvider(context, journalLayerProvider);
            final fields = readProvider(context, fieldLayerProvider);
            await fields.deleteNode(journal, id, burn: true);
          },
        ),
      );
    }

    showPultSheet(
      context: context,
      subs: subs,
      fg: bort.fg,
      bg: bort.bg,
      signal: bort.fgsignal,
      side: PultScope.of(context).smallSide,
      rightHanded: bort.rightHanded,
    );
  }

  Future<void> _shakeNode(int id) async {
    final journal = readProvider(context, journalLayerProvider);
    final fields = readProvider(context, fieldLayerProvider);
    final routines = readProvider(context, routineLayerProvider);
    final traces = readProvider(context, traceLayerProvider);
    final root = fields.rootId;
    if (root == null || root == id) return;

    await journal.transaction(() async {
      final affectedRoutines = <int>[];
      for (final r in routines.routines) {
        if (r.fieldParents.contains(id)) affectedRoutines.add(r.id);
      }
      final affectedTraces = <int>[];
      for (final t in traces.traces.values) {
        if (t.deleted) continue;
        if (t.fieldParents.contains(id)) affectedTraces.add(t.id);
      }

      await fields.deleteNode(journal, id, burn: false);

      for (final rId in affectedRoutines) {
        await routines.detachFromField(journal, rId, id);
        await routines.attachToField(journal, rId, root);
      }
      for (final tId in affectedTraces) {
        await traces.detachFromField(journal, tId, id);
        await traces.attachToField(journal, tId, root);
      }
    });
  }

  Future<void> _createChildNode(int parentId) async {
    final journal = readProvider(context, journalLayerProvider);
    final fields = readProvider(context, fieldLayerProvider);
    final node = await fields.createNode(journal, name: '', parentId: parentId);
    await fields.renameNode(journal, node.id, _autoName(node.id));
    if (!mounted) return;
    setState(() => _expanded.add(parentId));
    _saveTreeState();
    _renameNodeDialog(node.id, '');
  }

  String _autoName(int id) {
    final lang = readProvider(context, operationalLayerProvider).lang;
    return lang == 'en' ? 'field #$id' : 'поле №$id';
  }

  void _renameNodeDialog(int id, String currentName) {
    final i18n = readProvider(context, i18nProvider)!;
    final bort = readProvider(context, operationalLayerProvider);
    final journal = readProvider(context, journalLayerProvider);
    final fields = readProvider(context, fieldLayerProvider);
    final metrics = BortMetrics.of(context, compact: true);
    String currentText = currentName;

    showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) {
        Future<void> confirm() async {
          final trimmed = currentText.trim();
          final name = trimmed.isEmpty ? _autoName(id) : currentText;
          Navigator.of(ctx).pop();
          await fields.renameNode(journal, id, name);
          if (mounted) {
            setState(() => _expanded.add(id));
            _saveTreeState();
          }
        }

        return DialogFrame(
          onDismiss: () => Navigator.of(ctx).pop(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DialogTitle(text: i18n.t('field.rename')),
              SizedBox(height: metrics.unit(0.4)),
              BortField(
                initial: currentName,
                fg: bort.fg,
                readOnly: false,
                autofocus: true,
                onChanged: (v) => currentText = v,
                onCommit: (v) async {
                  currentText = v;
                },
                onSubmitted: confirm,
              ),
              SizedBox(height: metrics.unit(0.5)),
              ActionRow(
                near: LinkText(
                  text: i18n.t('common.ok'),
                  fontSize: metrics.actionFontSize,
                  padding: metrics.actionPadding,
                  onTap: confirm,
                ),
                far: LinkText(
                  text: i18n.t('common.cancel'),
                  fontSize: metrics.actionFontSize,
                  padding: metrics.actionPadding,
                  onTap: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _attachRoutine(int nodeId) {
    final i18n = readProvider(context, i18nProvider)!;
    final bort = readProvider(context, operationalLayerProvider);

    final routines = <Routine>[];
    for (final r in readProvider(context, routineLayerProvider).routines) {
      if (r.deleted) continue;
      if (r.fieldParents.contains(nodeId)) continue;
      routines.add(r);
    }
    if (routines.isEmpty) return;

    routines.sort((a, b) {
      if (a.completed != b.completed) return a.completed ? 1 : -1;
      return (b.lastPulseAt ?? b.lastActionAt).compareTo(
        a.lastPulseAt ?? a.lastActionAt,
      );
    });

    showPultSheet(
      context: context,
      subs: [
        for (final r in routines)
          PultSpec(
            id: 'attach_r_${r.id}',
            icon: r.completed
                ? Icons.check_box_outlined
                : (r.runningBlock != null
                      ? Icons.play_circle_outline
                      : Icons.radio_button_unchecked),
            label: r.name.isEmpty ? i18n.t('routine.no_name') : r.name,
            onTap: () =>
                readProvider(context, routineLayerProvider).attachToField(
                  readProvider(context, journalLayerProvider),
                  r.id,
                  nodeId,
                ),
          ),
      ],
      fg: bort.fg,
      bg: bort.bg,
      signal: bort.fgsignal,
      side: PultScope.of(context).smallSide,
      rightHanded: bort.rightHanded,
    );
  }

  void _pickNodeForBranch(int nodeId, int? currentParentId) {
    final journal = readProvider(context, journalLayerProvider);
    final fields = readProvider(context, fieldLayerProvider);
    final bort = readProvider(context, operationalLayerProvider);
    final subs = <PultSpec>[];
    _collectAllRootsSubs(
      subs,
      excludeId: nodeId,
      excludeDescendants: true,
      selectedIds: currentParentId == null ? null : {currentParentId},
      onTap: (n) async {
        if (n.id != currentParentId) {
          await journal.transaction(() async {
            if (currentParentId != null) {
              await fields.detachNode(journal, nodeId, currentParentId);
            }
            await fields.attachNode(journal, nodeId, n.id);
          });
          if (mounted) {
            setState(() => _expanded.add(n.id));
            _saveTreeState();
          }
        }
      },
    );
    if (subs.isEmpty) return;
    showPultSheet(
      context: context,
      subs: subs,
      fg: bort.fg,
      bg: bort.bg,
      signal: bort.fgsignal,
      side: PultScope.of(context).smallSide,
      rightHanded: bort.rightHanded,
    );
  }

  void _showTraceList(int nodeId) {
    final traces = readProvider(
      context,
      traceLayerProvider,
    ).attachedToField(nodeId);
    if (traces.isEmpty) return;
    final bort = readProvider(context, operationalLayerProvider);
    final i18n = readProvider(context, i18nProvider)!;
    showPultSheet(
      context: context,
      subs: [
        for (final t in traces)
          PultSpec(
            id: 'trace_${t.id}',
            icon: Icons.text_snippet,
            label: t.text.isEmpty ? i18n.t('type.trace') : t.text,
          ),
      ],
      fg: bort.fg,
      bg: bort.bg,
      signal: bort.fgsignal,
      side: PultScope.of(context).smallSide,
      rightHanded: bort.rightHanded,
    );
  }

  void _openFieldSwitcher(int currentId) {
    final i18n = readProvider(context, i18nProvider)!;
    final fieldLayer = readProvider(context, fieldLayerProvider);
    final bort = readProvider(context, operationalLayerProvider);
    final roots = fieldLayer.nodes.values.where((n) => n.isRoot).toList()
      ..sort((a, b) {
        final aRoot = a.id == fieldLayer.rootId;
        final bRoot = b.id == fieldLayer.rootId;
        if (aRoot != bRoot) return aRoot ? -1 : 1;
        return a.id.compareTo(b.id);
      });
    showPultSheet(
      context: context,
      subs: [
        for (final f in roots)
          PultSpec(
            id: 'switch_${f.id}',
            icon: Icons.layers,
            label: f.id == fieldLayer.rootId ? i18n.t('field.root') : f.name,
            alwaysLabel: true,
            selected: f.id == currentId,
            onTap: () => fieldLayer.setActiveField(f.id),
          ),
      ],
      fg: bort.fg,
      bg: bort.bg,
      signal: bort.fgsignal,
      side: PultScope.of(context).smallSide,
      rightHanded: bort.rightHanded,
    );
  }

  // Classify routines into the four independent visibility buckets.
  _RoutineGroups _splitRoutines(List<Routine> routines) {
    final groups = _RoutineGroups();
    final bort = ref.read(operationalLayerProvider);

    bool visible(Routine r) {
      if (r.deleted) return false;
      if (r.completed) return bort.routineShowCompleted;
      if (r.runningBlock != null) return bort.routineShowRunning;
      if (r.scheduledAt != null) return bort.routineShowScheduled;
      return bort.routineShowOpen;
    }

    int sortPulse(Routine r) => r.lastPulseAt ?? r.lastActionAt;

    for (final r in routines) {
      if (!visible(r)) continue;
      if (r.completed) {
        groups.completed.add(r);
      } else if (r.runningBlock != null) {
        groups.running.add(r);
      } else if (r.scheduledAt != null) {
        groups.scheduled.add(r);
      } else {
        groups.open.add(r);
      }
    }

    groups.running.sort((a, b) {
      final at = a.runningBlock?.startedAt ?? 0;
      final bt = b.runningBlock?.startedAt ?? 0;
      return bt.compareTo(at);
    });
    groups.open.sort((a, b) => sortPulse(b).compareTo(sortPulse(a)));
    groups.scheduled.sort((a, b) {
      final as = a.scheduledAt ?? 0;
      final bs = b.scheduledAt ?? 0;
      return as.compareTo(bs);
    });
    groups.completed.sort((a, b) {
      final ac = a.completedAt ?? sortPulse(a);
      final bc = b.completedAt ?? sortPulse(b);
      return bc.compareTo(ac);
    });

    return groups;
  }

  Widget _bareDivider(double indent) {
    final bort = ref.read(operationalLayerProvider);
    final side = PultScope.of(context).smallSide;
    final strokeW = side * bort.kStroke;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: indent,
        end: 4,
        top: 6,
        bottom: 6,
      ),
      child: Container(height: strokeW, color: bort.mid),
    );
  }

  Widget _doneDivider(
    double indent, {
    String? title,
    int count = 0,
    bool expanded = false,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
    bool fieldLabel = false,
  }) {
    final bort = ref.read(operationalLayerProvider);
    final i18n = ref.read(i18nProvider)!;
    final side = PultScope.of(context).smallSide;
    final strokeW = side * bort.kStroke;
    final titleText = title ?? i18n.t('routine.completed');
    final label = count > 0 ? '$titleText ($count)' : titleText;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: indent,
          end: 4,
          top: 6,
          bottom: 6,
        ),
        child: Row(
          children: [
            Expanded(
              child: Container(height: strokeW, color: bort.mid),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: side * 0.2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: fieldLabel ? bort.fgsignal : bort.mid,
                      fontSize: BortMetrics.of(
                        context,
                      ).textSize(BortTextRole.caption),
                    ),
                  ),
                  SizedBox(width: side * 0.1),
                  Icon(
                    expanded ? Icons.unfold_less : Icons.unfold_more,
                    color: bort.mid,
                    size: side * bort.kNumberSmall * 1.2,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(height: strokeW, color: bort.mid),
            ),
          ],
        ),
      ),
    );
  }

  // Append routine rows for each group in the fixed display order:
  // running -> open -> scheduled -> completed.
  void _collectGroupRows(_RoutineGroups groups, List<_NodeRow> out) {
    void appendGroup(List<Routine> list) {
      for (final r in list) {
        out.add(_RoutineRow(r));
      }
    }

    var added = false;
    void addDividerBetween() {
      if (added) out.add(_DividerRow());
      added = true;
    }

    if (groups.running.isNotEmpty) {
      addDividerBetween();
      appendGroup(groups.running);
    }
    if (groups.open.isNotEmpty) {
      addDividerBetween();
      appendGroup(groups.open);
    }
    if (groups.scheduled.isNotEmpty) {
      addDividerBetween();
      appendGroup(groups.scheduled);
    }
    if (groups.completed.isNotEmpty) {
      addDividerBetween();
      appendGroup(groups.completed);
    }
  }

  _FieldTreePlan? _buildFieldTreePlan({
    required int nodeId,
    required int depth,
    required Set<int> visited,
    required FieldLayer fieldLayer,
    required RoutineLayer routineLayer,
    required TraceLayer traceLayer,
    required bool includeOrphans,
    required List<Routine> orphans,
  }) {
    final node = fieldLayer.nodes[nodeId];
    if (node == null || !visited.add(nodeId)) return null;

    final nodeRoutines = routineLayer.routinesForNode(nodeId).toList();
    if (includeOrphans && nodeId == fieldLayer.rootId) {
      nodeRoutines.addAll(orphans);
    }

    final traceCount = traceLayer.traceCountForField(nodeId);
    final expanded = node.isRoot || _expanded.contains(nodeId);
    final groups = expanded ? _splitRoutines(nodeRoutines) : _RoutineGroups();
    final hasVisibleChildren = node.children.isNotEmpty;

    final children = <_FieldTreePlan>[];
    if (expanded) {
      for (final childId in node.children) {
        final child = _buildFieldTreePlan(
          nodeId: childId,
          depth: depth + 1,
          visited: visited,
          fieldLayer: fieldLayer,
          routineLayer: routineLayer,
          traceLayer: traceLayer,
          includeOrphans: false,
          orphans: const [],
        );
        if (child != null) children.add(child);
      }
    }
    visited.remove(nodeId);

    final groupItems = <_NodeRow>[];
    if (expanded) {
      _collectGroupRows(groups, groupItems);
    }

    var itemCount = node.isRoot ? 0 : 1;
    final childEnds = <int>[];
    if (expanded) {
      itemCount += groupItems.length;
      if (traceCount > 0) itemCount++;
      for (final child in children) {
        itemCount += child.itemCount;
        childEnds.add(
          (childEnds.isEmpty ? 0 : childEnds.last) + child.itemCount,
        );
      }
    }

    return _FieldTreePlan(
      node: node,
      depth: depth,
      expanded: expanded,
      hasChildren: hasVisibleChildren || !groups.isEmpty || traceCount > 0,
      groups: groups,
      traceCount: traceCount,
      children: children,
      childEnds: childEnds,
      itemCount: itemCount,
      groupItems: groupItems,
    );
  }

  Widget _treeItemAt(
    BuildContext context,
    _FieldTreePlan plan,
    int itemIndex, {
    int parity = 0,
  }) {
    var index = itemIndex;
    final node = plan.node;
    final plateIndent = _indent(plan.depth + 1);

    if (!node.isRoot) {
      if (index == 0) {
        return Padding(
          padding: EdgeInsetsDirectional.only(
            start: _indent(plan.depth),
            top: 4,
            bottom: 4,
            end: 4,
          ),
          child: _branchLink(node, expanded: plan.expanded),
        );
      }
      index--;
    }

    Widget routineRow(Routine routine) => Padding(
      padding: EdgeInsetsDirectional.only(
        start: plateIndent,
        top: 4,
        bottom: 4,
        end: 4,
      ),
      child: _routinePlate(
        routine,
        parity: parity,
        edgeFlush: plateIndent == 0,
      ),
    );

    if (index < plan.groupItems.length) {
      final row = plan.groupItems[index];
      return switch (row) {
        _DividerRow() => _bareDivider(plateIndent),
        _RoutineRow(routine: final r) => routineRow(r),
      };
    }
    index -= plan.groupItems.length;

    if (plan.traceCount > 0) {
      if (index == 0) {
        final bort = ref.read(operationalLayerProvider);
        final side = PultScope.of(context).smallSide;
        return Padding(
          padding: EdgeInsetsDirectional.only(
            start: plateIndent,
            top: 4,
            bottom: 4,
            end: 4,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Pult(
              spec: PultSpec(
                id: 'traces_${node.id}',
                icon: Icons.notes_outlined,
                centerText: '${plan.traceCount}',
                selected: false,
                onTap: () => _showTraceList(node.id),
              ),
              fg: bort.fg,
              bg: bort.bg,
              signal: bort.fgsignal,
              overrideSize: side * 0.5,
            ),
          ),
        );
      }
      index--;
    }

    var low = 0;
    var high = plan.childEnds.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (index < plan.childEnds[middle]) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    if (low < plan.children.length) {
      final start = low == 0 ? 0 : plan.childEnds[low - 1];
      return _treeItemAt(
        context,
        plan.children[low],
        index - start,
        parity: parity,
      );
    }

    throw StateError('No field-tree row at index $itemIndex');
  }

  void _addSingleSection(
    List<_RoutineListSection> sections,
    Widget Function(BuildContext context) itemBuilder,
  ) {
    sections.add(
      _RoutineListSection(
        itemCount: 1,
        itemBuilder: (context, _, __) => itemBuilder(context),
      ),
    );
  }

  void _addRoutineRows(
    List<_RoutineListSection> sections,
    List<Routine> routines, {
    required double indent,
  }) {
    if (routines.isEmpty) return;
    sections.add(
      _RoutineListSection(
        itemCount: routines.length,
        itemBuilder: (context, index, globalIndex) => Padding(
          padding: EdgeInsetsDirectional.only(
            start: indent,
            top: 4,
            bottom: 4,
            end: 4,
          ),
          child: _routinePlate(
            routines[index],
            parity: globalIndex,
            edgeFlush: indent == 0,
          ),
        ),
      ),
    );
  }

  void _appendAllFieldSections(
    List<_RoutineListSection> sections, {
    required FieldLayer fieldLayer,
    required RoutineLayer routineLayer,
    required TraceLayer traceLayer,
  }) {
    final roots = fieldLayer.nodes.values.where((node) => node.isRoot).toList()
      ..sort((a, b) {
        final aRoot = a.id == fieldLayer.rootId;
        final bRoot = b.id == fieldLayer.rootId;
        if (aRoot != bRoot) return aRoot ? -1 : 1;
        return a.id.compareTo(b.id);
      });
    final rootIds = roots.map((node) => node.id).toSet();

    for (final id in rootIds.difference(_knownAllRoots)) {
      _expandedAllFields.add(id);
    }
    _expandedAllFields.removeWhere((id) => !rootIds.contains(id));
    _knownAllRoots
      ..clear()
      ..addAll(rootIds);

    final routines = routineLayer.routines;
    final orphans = routines.where((r) => r.fieldParents.isEmpty).toList();
    final i18n = ref.read(i18nProvider)!;
    final orphanGroups = _splitRoutines(orphans);
    if (!orphanGroups.isEmpty) {
      final visibleCount =
          orphanGroups.running.length +
          orphanGroups.open.length +
          orphanGroups.scheduled.length +
          orphanGroups.completed.length;
      _addSingleSection(
        sections,
        (_) => _doneDivider(
          _indent(1),
          title: i18n.t('field.orphans'),
          count: visibleCount,
          expanded: _orphansExpanded,
          onTap: () {
            setState(() {
              _activeExpanded = false;
              _orphansExpanded = !_orphansExpanded;
            });
            _saveTreeState();
          },
        ),
      );
      if (_orphansExpanded) {
        final rows = <_NodeRow>[];
        _collectGroupRows(orphanGroups, rows);
        for (final row in rows) {
          switch (row) {
            case _DividerRow():
              _addSingleSection(sections, (_) => _bareDivider(_indent(1)));
            case _RoutineRow(routine: final r):
              _addRoutineRows(sections, [r], indent: _indent(1));
          }
        }
      }
    }

    for (final root in roots) {
      final expanded =
          root.id == fieldLayer.rootId || _expandedAllFields.contains(root.id);
      if (root.id != fieldLayer.rootId && root.name != i18n.t('field.root')) {
        _addSingleSection(
          sections,
          (_) => _doneDivider(
            _indent(1),
            title: root.name.isEmpty ? '—' : root.name,
            expanded: expanded,
            onTap: () => _toggleAllField(root.id),
            onLongPress: () => _showNodeActions(root.id),
            fieldLabel: true,
          ),
        );
      }
      if (!expanded) continue;

      final plan = _buildFieldTreePlan(
        nodeId: root.id,
        depth: 0,
        visited: {},
        fieldLayer: fieldLayer,
        routineLayer: routineLayer,
        traceLayer: traceLayer,
        includeOrphans: false,
        orphans: const [],
      );
      if (plan == null || plan.itemCount == 0) continue;
      sections.add(
        _RoutineListSection(
          itemCount: plan.itemCount,
          itemBuilder: (context, index, globalIndex) =>
              _treeItemAt(context, plan, index, parity: globalIndex),
        ),
      );
    }
  }

  // Recomputes the first visible routine from the row keys and the
  // list scroll position. Called on scroll and after layout.
  void _syncFirstVisible() {
    final ctx = context;
    final render = ctx.findRenderObject();
    if (render is! RenderBox) return;
    final listBox = render;
    final listTop = listBox.localToGlobal(Offset.zero).dy;
    final viewportTop = listTop + 96; // the list starts below the control row
    int? visibleId;
    for (var i = 0; i < _routineRowKeys.length; i++) {
      final box = _routineRowKeys[i].currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      if (top + box.size.height > viewportTop) {
        visibleId = i;
        break;
      }
    }
    if (visibleId != _firstVisibleRoutineId) {
      if (mounted) setState(() => _firstVisibleRoutineId = visibleId);
    }
  }

  // The path of the first visible routine, shown under the control row.
  List<({int id, String name})> _firstVisiblePath(
    List<_RoutineListSection> sections,
  ) {
    final routineLayer = ref.read(routineLayerProvider);
    final fieldLayer = ref.read(fieldLayerProvider);

    Routine? first;
    // Walk the tree plans instead of widget builders: collect the same
    // order the sections are built in.
    final visibleIds = <int>[];
    void addGroup(_RoutineGroups g) {
      for (final r in g.running) {
        visibleIds.add(r.id);
      }
      for (final r in g.open) {
        visibleIds.add(r.id);
      }
      for (final r in g.scheduled) {
        visibleIds.add(r.id);
      }
      for (final r in g.completed) {
        visibleIds.add(r.id);
      }
    }

    void walk(int nodeId, int depth, Set<int> visited) {
      final node = fieldLayer.nodes[nodeId];
      if (node == null || !visited.add(nodeId)) return;
      final nodeRoutines = routineLayer.routinesForNode(nodeId);
      if (node.isRoot || _expanded.contains(nodeId)) {
        addGroup(_splitRoutines(nodeRoutines));
      }
      if (node.isRoot || _expanded.contains(nodeId)) {
        for (final childId in node.children) {
          walk(childId, depth + 1, visited);
        }
      }
      visited.remove(nodeId);
    }

    final activeFieldId = fieldLayer.activeFieldId;
    if (activeFieldId != null && activeFieldId == fieldLayer.rootId) {
      final roots = fieldLayer.nodes.values.where((n) => n.isRoot).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      for (final root in roots) {
        walk(root.id, 0, {});
      }
    } else if (activeFieldId != null) {
      walk(activeFieldId, 0, {});
    }

    // The visible routine wins: the first row whose top is at or above
    // the viewport top. Fallback to the first in display order.
    if (_firstVisibleRoutineId != null) {
      first = routineLayer.findRoutine(_firstVisibleRoutineId!);
    }
    if (first == null && visibleIds.isNotEmpty) {
      first = routineLayer.findRoutine(visibleIds.first);
    }
    if (first == null) return const [];

    final chain = <({int id, String name})>[];
    final nodes = fieldLayer.nodes;
    final seen = <int>{};
    int? current = first.fieldParents.isEmpty ? null : first.fieldParents.first;
    while (current != null && seen.add(current)) {
      final node = nodes[current];
      if (node == null) break;
      chain.add((id: node.id, name: node.name.isEmpty ? '—' : node.name));
      current = node.parents.isEmpty ? null : node.parents.first;
    }
    return chain.reversed.toList();
  }

  Widget _pathRow(List<({int id, String name})> path) {
    if (path.isEmpty) return const SizedBox.shrink();
    return LinkPath(
      entries: path,
      onTap: (id) {
        ref.read(fieldLayerProvider).setActiveField(id);
        setState(() {});
      },
      padding: const EdgeInsetsDirectional.only(start: 0, end: 0, bottom: 6),
    );
  }

  Widget _routinePlate(Routine r, {int parity = 0, bool edgeFlush = false}) {
    return RoutinePlate(
      routine: r,
      parity: parity,
      edgeFlush: edgeFlush,
      onTap: () => appActionsOf(context).openRoutine(r.id),
      onLongPress: () {
        FocusManager.instance.primaryFocus?.unfocus();
        _showRoutineActions(r);
      },
      onChanged: () => setState(() {}),
      onEditSchedule: () => appActionsOf(context).openRoutine(r.id),
    );
  }

  // Branch plate: an ordinary LinkText at caption size with a chevron
  // icon; the icon shows the expand/collapse state, the text is the
  // branch name. Long-press opens the node actions.
  Widget _branchLink(Field node, {required bool expanded}) {
    final i18n = ref.read(i18nProvider)!;
    return LinkText(
      text: node.name.isEmpty ? i18n.t('field.root') : node.name,
      fontSize: BortMetrics.of(
        context,
        compact: true,
      ).textSize(BortTextRole.caption),
      icon: expanded ? Icons.expand_more : Icons.chevron_right,
      onTap: () => _toggleExpand(node.id),
      onLongPress: () => _showNodeActions(node.id),
      padding: const EdgeInsets.symmetric(vertical: 4),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(operationalLayerProvider);
    ref.watch(routineLayerProvider);
    ref.watch(traceLayerProvider);
    ref.watch(fieldLayerProvider);
    ref.watch(i18nProvider);
    final bort = ref.read(operationalLayerProvider);
    final i18n = ref.read(i18nProvider)!;
    final fg = bort.fg;
    final bg = bort.bg;
    final signal = bort.fgsignal;
    final dim = bort.mid;
    final pultState = PultScope.of(context);
    final side = pultState.smallSide;

    final fieldLayer = ref.read(fieldLayerProvider);
    final routineLayer = ref.read(routineLayerProvider);
    final traceLayer = ref.read(traceLayerProvider);
    final activeFieldId = fieldLayer.activeFieldId;

    final sections = <_RoutineListSection>[];
    if (activeFieldId != null && activeFieldId == fieldLayer.rootId) {
      _appendAllFieldSections(
        sections,
        fieldLayer: fieldLayer,
        routineLayer: routineLayer,
        traceLayer: traceLayer,
      );
    } else if (activeFieldId != null) {
      final orphans = routineLayer.routines
          .where((routine) => routine.fieldParents.isEmpty)
          .toList();
      final plan = _buildFieldTreePlan(
        nodeId: activeFieldId,
        depth: 0,
        visited: {},
        fieldLayer: fieldLayer,
        routineLayer: routineLayer,
        traceLayer: traceLayer,
        includeOrphans: true,
        orphans: orphans,
      );
      if (plan != null && plan.itemCount > 0) {
        sections.add(
          _RoutineListSection(
            itemCount: plan.itemCount,
            itemBuilder: (context, index, globalIndex) =>
                _treeItemAt(context, plan, index, parity: globalIndex),
          ),
        );
      }
    }
    final listModel = _RoutineListModel(sections);
    final path = _firstVisiblePath(sections);

    final toggleSize = side * 0.75;

    return LayoutBuilder(
      builder: (context, constraints) {
        Widget body;
        if (listModel.itemCount == 0) {
          body = Center(
            child: Text(i18n.t('routine.none'), style: TextStyle(color: dim)),
          );
        } else {
          // Fresh row keys on every build: the list builder creates rows
          // lazily, and the first visible row is computed from them.
          _routineRowKeys
            ..clear()
            ..addAll([
              for (var i = 0; i < listModel.itemCount; i++) GlobalKey(),
            ]);
          body = NotificationListener<ScrollNotification>(
            onNotification: (_) {
              _syncFirstVisible();
              return false;
            },
            child: ListView.builder(
              controller: _listScroll,
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 96),
              itemCount: listModel.itemCount,
              itemBuilder: (context, index) {
                return KeyedSubtree(
                  key: _routineRowKeys[index],
                  child: listModel.itemAt(context, index),
                );
              },
            ),
          );
        }
        body = Center(child: body);

        final activeNode = activeFieldId != null
            ? fieldLayer.nodes[activeFieldId]
            : null;
        final fieldName = activeFieldId == fieldLayer.rootId
            ? i18n.t('field.root')
            : activeNode?.name ?? '';

        final filterToggle = Pult(
          spec: PultSpec(
            id: 'expand_all',
            icon: _activeExpanded ? Icons.unfold_less : Icons.unfold_more,
            onTap: () => _setActiveExpanded(!_activeExpanded),
            onLongPress: () {
              List<PultSpec> buildFilterSubs() => [
                PultSpec(
                  id: 'show_running',
                  icon: bort.routineShowRunning
                      ? Icons.play_circle
                      : Icons.play_circle_outline,
                  label: i18n.t('routine.show_running'),
                  alwaysLabel: true,
                  selected: bort.routineShowRunning,
                  stayOpen: true,
                  onTap: () =>
                      bort.setRoutineShowRunning(!bort.routineShowRunning),
                ),
                PultSpec(
                  id: 'show_open',
                  icon: bort.routineShowOpen
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  label: i18n.t('routine.show_open'),
                  alwaysLabel: true,
                  selected: bort.routineShowOpen,
                  stayOpen: true,
                  onTap: () => bort.setRoutineShowOpen(!bort.routineShowOpen),
                ),
                PultSpec(
                  id: 'show_scheduled',
                  icon: bort.routineShowScheduled
                      ? Icons.event
                      : Icons.event_outlined,
                  label: i18n.t('routine.show_scheduled'),
                  alwaysLabel: true,
                  selected: bort.routineShowScheduled,
                  stayOpen: true,
                  onTap: () =>
                      bort.setRoutineShowScheduled(!bort.routineShowScheduled),
                ),
                PultSpec(
                  id: 'show_completed',
                  icon: bort.routineShowCompleted
                      ? Icons.check_circle
                      : Icons.check_circle_outline,
                  label: i18n.t('routine.show_completed'),
                  alwaysLabel: true,
                  selected: bort.routineShowCompleted,
                  stayOpen: true,
                  onTap: () =>
                      bort.setRoutineShowCompleted(!bort.routineShowCompleted),
                ),
              ];
              showPultSheet(
                context: context,
                subs: buildFilterSubs(),
                subsBuilder: buildFilterSubs,
                rebuildOn: bort,
                fg: fg,
                bg: bg,
                signal: signal,
                side: side,
                rightHanded: bort.rightHanded,
              );
            },
          ),
          fg: fg,
          bg: bg,
          signal: signal,
          overrideSize: toggleSize,
        );

        return Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 8, end: 0),
                  child: ControlRow(
                    rootSide: side,
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: activeFieldId == null
                                ? null
                                : () => _openFieldSwitcher(activeFieldId),
                            onLongPress: activeFieldId == null
                                ? null
                                : () => _showNodeActions(activeFieldId),
                            child: Text(
                              fieldName,
                              style: TextStyle(
                                color: signal,
                                fontSize: BortMetrics.of(
                                  context,
                                ).textSize(BortTextRole.header),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        ShiftRow(
                          onChanged: () {
                            if (mounted) setState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                _pathRow(path),
                Expanded(child: body),
              ],
            ),
            PositionedDirectional(
              start: bort.rightHanded ? 12 : null,
              end: bort.rightHanded ? null : 12,
              bottom: 12,
              child: Pult(
                spec: PultSpec(
                  id: 'create_routine',
                  icon: Icons.add,
                  onTap: () => _create(context),
                ),
                fg: fg,
                bg: bg,
                signal: signal,
                overrideSize: toggleSize,
              ),
            ),
            PositionedDirectional(
              start: bort.rightHanded ? null : 12,
              end: bort.rightHanded ? 12 : null,
              bottom: 12,
              child: filterToggle,
            ),
          ],
        );
      },
    );
  }
}
