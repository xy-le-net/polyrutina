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
import 'package:polyrutina/features/settings/domain/bort_time.dart';
import 'package:polyrutina/core/application/ticker.dart';
import 'package:polyrutina/shared/presentation/widgets/bort_field.dart';
import 'package:polyrutina/shared/presentation/widgets/confirm_dialog.dart';
import 'package:polyrutina/shared/presentation/control_row.dart';
import 'package:polyrutina/shared/presentation/widgets/dialog_frame.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_sheet.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';
import 'package:polyrutina/features/routines/presentation/routine_plate.dart';
import 'package:polyrutina/features/settings/presentation/shift_row.dart';

typedef _RoutineSectionBuilder =
    Widget Function(BuildContext context, int index);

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
    return sections[low].itemBuilder(context, index - start);
  }
}

// Five display groups plus the deleted tombstones. Ordering is fixed:
// active, today-scheduled, overdue, other, done, deleted. Empty groups
// collapse; a divider separates each non-empty boundary.
class _RoutineGroups {
  final List<Routine> active = [];
  final List<Routine> today = [];
  final List<Routine> overdue = [];
  final List<Routine> other = [];
  final List<Routine> done = [];
  final List<Routine> deleted = [];

  bool get isEmpty =>
      active.isEmpty &&
      today.isEmpty &&
      overdue.isEmpty &&
      other.isEmpty &&
      done.isEmpty &&
      deleted.isEmpty;

  int get total =>
      active.length +
      today.length +
      overdue.length +
      other.length +
      done.length +
      deleted.length;

  // Number of dividers that precede this group in the visible order,
  // given a set of non-empty groups.
  int dividersBefore(List<_RoutineGroups> nonEmpty, _RoutineGroups self) {
    final index = nonEmpty.indexOf(self);
    if (index <= 0) return 0;
    return 1;
  }
}

class _FieldTreePlan {
  const _FieldTreePlan({
    required this.node,
    required this.depth,
    required this.expanded,
    required this.hasChildren,
    required this.groups,
    required this.doneExpanded,
    required this.traceCount,
    required this.children,
    required this.childEnds,
    required this.itemCount,
    required this.groupItems,
  });

  final FieldNode node;
  final int depth;
  final bool expanded;
  final bool hasChildren;
  final _RoutineGroups groups;
  final bool doneExpanded;
  final int traceCount;
  final List<_FieldTreePlan> children;
  final List<int> childEnds;
  final int itemCount;
  // Ordered list of what to render inside the expanded node, one entry
  // per row: a divider, a routine, or a "trace list" button.
  final List<_NodeRow> groupItems;
}

// One visible row inside a field node plan.
sealed class _NodeRow {}

class _DividerRow extends _NodeRow {}

class _RoutineRow extends _NodeRow {
  _RoutineRow(this.routine);
  final Routine routine;
}

class _TraceListRow extends _NodeRow {}

class RoutinesTab extends ConsumerStatefulWidget {
  const RoutinesTab({super.key});

  @override
  ConsumerState<RoutinesTab> createState() => _RoutinesTabState();
}

class _RoutinesTabState extends ConsumerState<RoutinesTab> {
  AppTicker? _ticker;

  final Set<int> _expanded = {};
  // Nodes absent from this set keep completed routines collapsed.
  final Set<int> _expandedDone = {};
  final Set<int> _expandedAllFields = {};
  final Set<int> _knownAllRoots = {};
  bool _orphansExpanded = true;
  bool _orphansDoneExpanded = false;
  bool _activeExpanded = false;
  bool _allDoneExpanded = false;
  bool _onlyRunning = false;
  // Display filters. Routines that do not match stay hidden.
  bool _showCompleted = true;
  bool _showScheduled = true;
  bool _showDeleted = false;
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

  void _toggleDone(int id) {
    setState(() {
      _activeExpanded = false;
      _allDoneExpanded = false;
      if (_expandedDone.contains(id)) {
        _expandedDone.remove(id);
      } else {
        _expandedDone.add(id);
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

  void _setAllDoneExpanded(bool expanded) {
    final fields = ref.read(fieldLayerProvider);
    setState(() {
      _expandedDone
        ..clear()
        ..addAll(expanded ? fields.nodes.keys : const <int>{});
      _orphansDoneExpanded = expanded;
      _allDoneExpanded = expanded;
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

  double _indent(int depth) => depth <= 1 ? 4.0 : 4.0 + (depth - 1) * 20.0;

  void _collectNodeSubs(
    int nodeId,
    int depth,
    List<PultSpec> out, {
    int? excludeId,
    bool excludeDescendants = false,
    Set<int>? selectedIds,
    required void Function(FieldNode) onTap,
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

    out.add(
      PultSpec(
        id: 'node_${node.id}',
        icon: node.isRoot
            ? (rootIcon ?? Icons.layers)
            : (childIcon ??
                  (Directionality.of(context) == TextDirection.rtl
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
    required void Function(FieldNode) onTap,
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
        onTap: () {
          readProvider(
            context,
            routineLayerProvider,
          ).deleteRoutine(readProvider(context, journalLayerProvider), r.id);
        },
      ),
    );
    showPultSheet(
      context: context,
      subs: subs,
      fg: readProvider(context, operationalLayerProvider).fg,
      bg: readProvider(context, operationalLayerProvider).bg,
      signal: readProvider(context, operationalLayerProvider).fgsignal,
      side: PultScope.of(context).smallSide,
    );
  }

  void _moveRoutine(Routine r) {
    final i18n = readProvider(context, i18nProvider)!;
    final journal = readProvider(context, journalLayerProvider);
    final fieldLayer = readProvider(context, fieldLayerProvider);
    final routineLayer = readProvider(context, routineLayerProvider);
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
      fg: readProvider(context, operationalLayerProvider).fg,
      bg: readProvider(context, operationalLayerProvider).bg,
      signal: readProvider(context, operationalLayerProvider).fgsignal,
      side: PultScope.of(context).smallSide,
    );
  }

  void _showNodeActions(int id) {
    final i18n = readProvider(context, i18nProvider)!;
    final fieldLayer = readProvider(context, fieldLayerProvider);
    final node = fieldLayer.nodes[id];
    if (node == null) return;

    // The first entry is "new routine on this branch", so the user can
    // create a routine directly at the branch under the finger.
    final subs = <PultSpec>[
      PultSpec(
        id: 'new_routine_$id',
        icon: Icons.add,
        label: i18n.t('routine.new_on_branch'),
        onTap: () => _createRoutineOnBranch(id),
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
        icon: Icons.add_box_outlined,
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

    if (node.id != readProvider(context, fieldLayerProvider).rootId) {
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
          icon: Icons.alt_route,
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
          onTap: () async {
            final journal = readProvider(context, journalLayerProvider);
            final fields = readProvider(context, fieldLayerProvider);
            final ok = await showConfirm(
              context,
              title: i18n.t('field.burn_confirm'),
              confirmLabel: i18n.t('bort.delete'),
              cancelLabel: i18n.t('common.cancel'),
            );
            if (!ok || !mounted) return;
            await fields.deleteNode(journal, id, burn: true);
          },
        ),
      );
    }

    showPultSheet(
      context: context,
      subs: subs,
      fg: readProvider(context, operationalLayerProvider).fg,
      bg: readProvider(context, operationalLayerProvider).bg,
      signal: readProvider(context, operationalLayerProvider).fgsignal,
      side: PultScope.of(context).smallSide,
    );
  }

  // Create a routine directly on the given field branch, then open it.
  Future<void> _createRoutineOnBranch(int nodeId) async {
    final journal = readProvider(context, journalLayerProvider);
    final routines = readProvider(context, routineLayerProvider);
    final openRoutine = appActionsOf(context).openRoutine;
    final r = await routines.createRoutine(journal, fieldParents: [nodeId]);
    if (mounted) {
      setState(() => _expanded.add(nodeId));
      _saveTreeState();
      await openRoutine(r.id, autofocusName: true);
    }
  }

  // Reattach direct routine and trace links to the default root.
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

  // Journal IDs remain stable when neighboring fields are deleted.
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
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  LinkText(
                    text: i18n.t('common.cancel'),
                    fontSize: metrics.actionFontSize,
                    padding: metrics.actionPadding,
                    onTap: () => Navigator.of(ctx).pop(),
                  ),
                  LinkText(
                    text: i18n.t('common.ok'),
                    fontSize: metrics.actionFontSize,
                    padding: metrics.actionPadding,
                    onTap: confirm,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _attachRoutine(int nodeId) {
    final i18n = readProvider(context, i18nProvider)!;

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
      fg: readProvider(context, operationalLayerProvider).fg,
      bg: readProvider(context, operationalLayerProvider).bg,
      signal: readProvider(context, operationalLayerProvider).fgsignal,
      side: PultScope.of(context).smallSide,
    );
  }

  void _pickNodeForBranch(int nodeId, int? currentParentId) {
    final journal = readProvider(context, journalLayerProvider);
    final fields = readProvider(context, fieldLayerProvider);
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
      fg: readProvider(context, operationalLayerProvider).fg,
      bg: readProvider(context, operationalLayerProvider).bg,
      signal: readProvider(context, operationalLayerProvider).fgsignal,
      side: PultScope.of(context).smallSide,
    );
  }

  void _showTraceList(int nodeId) {
    final traces = readProvider(
      context,
      traceLayerProvider,
    ).attachedToField(nodeId);
    if (traces.isEmpty) return;
    showPultSheet(
      context: context,
      subs: [
        for (final t in traces)
          PultSpec(
            id: 'trace_${t.id}',
            icon: Icons.text_snippet,
            label: t.text.isEmpty
                ? readProvider(context, i18nProvider)!.t('type.trace')
                : t.text,
          ),
      ],
      fg: readProvider(context, operationalLayerProvider).fg,
      bg: readProvider(context, operationalLayerProvider).bg,
      signal: readProvider(context, operationalLayerProvider).fgsignal,
      side: PultScope.of(context).smallSide,
    );
  }

  void _openFieldSwitcher(int currentId) {
    final i18n = readProvider(context, i18nProvider)!;
    final journal = readProvider(context, journalLayerProvider);
    final fieldLayer = readProvider(context, fieldLayerProvider);
    final roots = fieldLayer.nodes.values.where((n) => n.isRoot).toList()
      ..sort((a, b) {
        // The default root ("all") sorts first; the rest by id.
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
        PultSpec(
          id: 'new_field',
          icon: Icons.add,
          label: i18n.t('field.new_field'),
          onTap: () async {
            final f = await fieldLayer.createField(journal, '');
            await fieldLayer.renameNode(journal, f.id, _autoName(f.id));
            fieldLayer.setActiveField(f.id);
            if (mounted) {
              _renameNodeDialog(f.id, '');
            }
          },
        ),
      ],
      fg: readProvider(context, operationalLayerProvider).fg,
      bg: readProvider(context, operationalLayerProvider).bg,
      signal: readProvider(context, operationalLayerProvider).fgsignal,
      side: PultScope.of(context).smallSide,
    );
  }

  // Five fixed groups: active, today, overdue, other, done. Deleted
  // tombstones form a sixth group only when the deleted filter is on.
  _RoutineGroups _splitRoutines(
    List<Routine> routines,
    int now, {
    Set<int> excludedIds = const {},
    bool sortRunningByLastAction = false,
  }) {
    final groups = _RoutineGroups();
    final dayStart = BortTime().dayStartBefore(DateTime.now());
    final dayEnd = dayStart + Duration.secondsPerDay;

    int sortPulse(Routine r) => r.lastPulseAt ?? r.lastActionAt;
    int scheduleDistance(Routine r) => (r.scheduledAt! - now).abs();

    for (final r in routines) {
      if (excludedIds.contains(r.id)) continue;
      if (r.deleted) {
        if (_showDeleted) groups.deleted.add(r);
        continue;
      }
      if (r.completed) {
        if (_showCompleted) groups.done.add(r);
        continue;
      }
      final scheduled = r.scheduledAt;
      if (scheduled != null &&
          _showScheduled &&
          scheduled >= dayStart &&
          scheduled < dayEnd) {
        groups.today.add(r);
        continue;
      }
      if (r.isOverdueAt(now)) {
        groups.overdue.add(r);
      } else {
        final running = r.runningBlock != null;
        if (running || (scheduled != null && scheduled >= dayEnd)) {
          groups.active.add(r);
        } else {
          groups.other.add(r);
        }
      }
    }

    void sortActive(List<Routine> list) {
      list.sort((a, b) {
        final aRun = a.runningBlock != null;
        final bRun = b.runningBlock != null;
        if (aRun && !bRun) return -1;
        if (!aRun && bRun) return 1;
        if (aRun && bRun) {
          if (sortRunningByLastAction) {
            return b.lastActionAt.compareTo(a.lastActionAt);
          }
          final at = a.runningBlock?.startedAt ?? 0;
          final bt = b.runningBlock?.startedAt ?? 0;
          return bt.compareTo(at);
        }
        final aSchedule = a.scheduledAt;
        final bSchedule = b.scheduledAt;
        if (aSchedule != null && bSchedule != null) {
          final byDistance = scheduleDistance(a).compareTo(scheduleDistance(b));
          if (byDistance != 0) return byDistance;
        } else if (aSchedule != null) {
          return -1;
        } else if (bSchedule != null) {
          return 1;
        }
        return sortPulse(b).compareTo(sortPulse(a));
      });
    }

    sortActive(groups.active);
    groups.today.sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    sortActive(groups.overdue);
    sortActive(groups.other);
    groups.done.sort((a, b) {
      final aCompleted = a.completedAt ?? sortPulse(a);
      final bCompleted = b.completedAt ?? sortPulse(b);
      return bCompleted.compareTo(aCompleted);
    });
    groups.deleted.sort((a, b) => b.id.compareTo(a.id));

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

  // Walk the groups in their fixed order, collecting visible rows:
  // dividers between non-empty boundaries, then the routine rows. The
  // "done" group is headed by its own divider, which is itself
  // collapsible; the "deleted" group likewise.
  void _collectGroupRows(
    _RoutineGroups groups,
    int nodeId,
    double plateIndent,
    List<_NodeRow> out, {
    required bool doneExpanded,
    bool isRoot = false,
  }) {
    void appendGroup(List<Routine> list) {
      for (final r in list) {
        out.add(_RoutineRow(r));
      }
    }

    var added = false;
    bool addDividerBetween() {
      if (!added) {
        added = true;
        return false;
      }
      out.add(_DividerRow());
      return true;
    }

    if (groups.active.isNotEmpty) {
      addDividerBetween();
      appendGroup(groups.active);
    }
    if (groups.today.isNotEmpty) {
      addDividerBetween();
      appendGroup(groups.today);
    }
    if (groups.overdue.isNotEmpty) {
      addDividerBetween();
      appendGroup(groups.overdue);
    }
    if (groups.other.isNotEmpty) {
      addDividerBetween();
      appendGroup(groups.other);
    }
    if (groups.done.isNotEmpty && _showCompleted) {
      addDividerBetween();
      out.add(_DoneHeaderRow(groups.done.length, doneExpanded, nodeId));
      if (doneExpanded) appendGroup(groups.done);
    }
    if (groups.deleted.isNotEmpty && _showDeleted) {
      addDividerBetween();
      appendGroup(groups.deleted);
    }
    // plateIndent is kept for future use when a group needs its own
    // inset; unused today.
    assert(plateIndent >= 0);
    assert(!isRoot || nodeId >= 0);
  }

  _FieldTreePlan? _buildFieldTreePlan({
    required int nodeId,
    required int depth,
    required Set<int> visited,
    required FieldLayer fieldLayer,
    required RoutineLayer routineLayer,
    required TraceLayer traceLayer,
    required int now,
    required Set<int> excludedRoutineIds,
    required bool includeOrphans,
    required List<Routine> orphans,
    Set<int>? includedRoutineIds,
    Set<int>? visibleFieldIds,
  }) {
    final node = fieldLayer.nodes[nodeId];
    if (node == null || !visited.add(nodeId)) return null;

    final nodeRoutines = routineLayer
        .routinesForNode(nodeId)
        .where(
          (routine) =>
              includedRoutineIds == null ||
              includedRoutineIds.contains(routine.id),
        )
        .toList();
    if (includeOrphans && nodeId == fieldLayer.rootId) {
      nodeRoutines.addAll(
        orphans.where(
          (routine) =>
              includedRoutineIds == null ||
              includedRoutineIds.contains(routine.id),
        ),
      );
    }

    final traceCount = includedRoutineIds == null
        ? traceLayer.traceCountForField(nodeId)
        : 0;
    final expanded = visibleFieldIds != null
        ? visibleFieldIds.contains(nodeId) || node.isRoot
        : _expanded.contains(nodeId) || node.isRoot;
    final groups = expanded
        ? _splitRoutines(
            nodeRoutines,
            now,
            excludedIds: excludedRoutineIds,
            sortRunningByLastAction: includedRoutineIds != null,
          )
        : _RoutineGroups();
    final doneExpanded = _expandedDone.contains(nodeId);
    final hasVisibleChildren = visibleFieldIds == null
        ? node.children.isNotEmpty
        : node.children.any(visibleFieldIds.contains);

    final children = <_FieldTreePlan>[];
    if (expanded) {
      for (final childId in node.children) {
        if (visibleFieldIds != null && !visibleFieldIds.contains(childId)) {
          continue;
        }
        final child = _buildFieldTreePlan(
          nodeId: childId,
          depth: depth + 1,
          visited: visited,
          fieldLayer: fieldLayer,
          routineLayer: routineLayer,
          traceLayer: traceLayer,
          now: now,
          excludedRoutineIds: excludedRoutineIds,
          includeOrphans: includeOrphans,
          orphans: orphans,
          includedRoutineIds: includedRoutineIds,
          visibleFieldIds: visibleFieldIds,
        );
        if (child != null) children.add(child);
      }
    }
    visited.remove(nodeId);

    final groupItems = <_NodeRow>[];
    if (expanded) {
      _collectGroupRows(
        groups,
        nodeId,
        _indent(depth + 1),
        groupItems,
        doneExpanded: doneExpanded,
        isRoot: node.isRoot,
      );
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
      doneExpanded: doneExpanded,
      traceCount: traceCount,
      children: children,
      childEnds: childEnds,
      itemCount: itemCount,
      groupItems: groupItems,
    );
  }

  Widget _treeItemAt(BuildContext context, _FieldTreePlan plan, int itemIndex) {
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
          child: _FieldPlate(
            title: node.name,
            expanded: plan.expanded,
            hasChildren: plan.hasChildren,
            onTap: () => _toggleExpand(node.id),
            onLongPress: () => _showNodeActions(node.id),
          ),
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
      child: _routinePlate(routine),
    );

    if (index < plan.groupItems.length) {
      final row = plan.groupItems[index];
      return switch (row) {
        _DividerRow() => _bareDivider(plateIndent),
        _RoutineRow(routine: final r) => routineRow(r),
        _DoneHeaderRow() => _doneDivider(
          plateIndent,
          count: (row as _DoneHeaderRow).count,
          expanded: (row as _DoneHeaderRow).expanded,
          onTap: () => _toggleDone((row as _DoneHeaderRow).nodeId),
        ),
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
                icon: Icons.text_snippet,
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
      return _treeItemAt(context, plan.children[low], index - start);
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
        itemBuilder: (context, _) => itemBuilder(context),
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
        itemBuilder: (context, index) => Padding(
          padding: EdgeInsetsDirectional.only(
            start: indent,
            top: 4,
            bottom: 4,
            end: 4,
          ),
          child: _routinePlate(routines[index]),
        ),
      ),
    );
  }

  void _appendAllFieldSections(
    List<_RoutineListSection> sections, {
    required FieldLayer fieldLayer,
    required RoutineLayer routineLayer,
    required TraceLayer traceLayer,
    required int now,
    required Set<int> excludedRoutineIds,
    Set<int>? includedRoutineIds,
    Set<int>? visibleFieldIds,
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
    final orphans = routines
        .where(
          (r) =>
              r.fieldParents.isEmpty &&
              (includedRoutineIds == null || includedRoutineIds.contains(r.id)),
        )
        .toList();
    final i18n = ref.read(i18nProvider)!;
    if (orphans.isNotEmpty) {
      _addSingleSection(
        sections,
        (_) => _doneDivider(
          _indent(1),
          title: i18n.t('field.orphans'),
          count: orphans.length,
          expanded: _onlyRunning || _orphansExpanded,
          onTap: () {
            if (_onlyRunning) return;
            setState(() {
              _activeExpanded = false;
              _orphansExpanded = !_orphansExpanded;
            });
            _saveTreeState();
          },
        ),
      );
      if (_orphansExpanded) {
        final groups = _splitRoutines(
          orphans,
          now,
          excludedIds: excludedRoutineIds,
          sortRunningByLastAction: includedRoutineIds != null,
        );
        final rows = <_NodeRow>[];
        _collectGroupRows(groups, 0, _indent(1), rows, doneExpanded: false);
        for (final row in rows) {
          switch (row) {
            case _DividerRow():
              _addSingleSection(sections, (_) => _bareDivider(_indent(1)));
            case _RoutineRow(routine: final r):
              _addRoutineRows(sections, [r], indent: _indent(1));
            case _DoneHeaderRow():
              _addSingleSection(
                sections,
                (_) => _doneDivider(
                  _indent(1),
                  count: (row as _DoneHeaderRow).count,
                  expanded: _orphansDoneExpanded,
                  onTap: () {
                    setState(() {
                      _activeExpanded = false;
                      _orphansDoneExpanded = !_orphansDoneExpanded;
                      _allDoneExpanded = false;
                    });
                    _saveTreeState();
                  },
                ),
              );
              if (_orphansDoneExpanded) {
                _addRoutineRows(sections, groups.done, indent: _indent(1));
              }
          }
        }
      }
    }

    for (final root in roots) {
      if (visibleFieldIds != null && !visibleFieldIds.contains(root.id)) {
        continue;
      }
      final expanded =
          visibleFieldIds != null ||
          root.id == fieldLayer.rootId ||
          _expandedAllFields.contains(root.id);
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
        now: now,
        excludedRoutineIds: excludedRoutineIds,
        includeOrphans: false,
        orphans: const [],
        includedRoutineIds: includedRoutineIds,
        visibleFieldIds: visibleFieldIds,
      );
      if (plan == null || plan.itemCount == 0) continue;
      sections.add(
        _RoutineListSection(
          itemCount: plan.itemCount,
          itemBuilder: (context, index) => _treeItemAt(context, plan, index),
        ),
      );
    }
  }

  Widget _routinePlate(Routine r) {
    return RoutinePlate(
      routine: r,
      onTap: () => appActionsOf(context).openRoutine(r.id),
      onLongPress: () {
        FocusManager.instance.primaryFocus?.unfocus();
        _showRoutineActions(r);
      },
      onChanged: () => setState(() {}),
    );
  }

  List<Routine> _runningRoutinesForCurrentField(
    FieldLayer fieldLayer,
    RoutineLayer routineLayer,
  ) {
    final activeId = fieldLayer.activeFieldId;
    if (activeId == null) return const [];

    final fieldIds = <int>{};
    final pending = <int>[activeId];
    while (pending.isNotEmpty) {
      final id = pending.removeLast();
      if (!fieldIds.add(id)) continue;
      pending.addAll(fieldLayer.nodes[id]?.children ?? const <int>[]);
    }

    final isAllFields = activeId == fieldLayer.rootId;
    final running = routineLayer.routines.where((routine) {
      if (routine.deleted) return false;
      if (routine.runningBlock == null) return false;
      if (routine.fieldParents.isEmpty) return isAllFields;
      return routine.fieldParents.any(fieldIds.contains);
    }).toList();
    running.sort((a, b) {
      final byAction = b.lastActionAt.compareTo(a.lastActionAt);
      return byAction != 0 ? byAction : b.id.compareTo(a.id);
    });
    return running;
  }

  // Half-size filter pult: mid when unselected, signal when selected,
  // with a small padding, matching the pults placed in routine slots.
  Widget _filterPult({
    required String id,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    required Color fg,
    required Color bg,
    required Color signal,
    required double side,
  }) {
    return Padding(
      padding: EdgeInsets.all(side * 0.05),
      child: Pult(
        spec: PultSpec(id: id, icon: icon, selected: selected, onTap: onTap),
        fg: selected ? signal : fg,
        bg: bg,
        signal: signal,
        overrideSize: side * 0.5,
      ),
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
    final side = PultScope.of(context).smallSide;

    final fieldLayer = ref.read(fieldLayerProvider);
    final routineLayer = ref.read(routineLayerProvider);
    final traceLayer = ref.read(traceLayerProvider);
    final activeFieldId = fieldLayer.activeFieldId;
    final runningRoutines = _runningRoutinesForCurrentField(
      fieldLayer,
      routineLayer,
    );
    final runningIds = runningRoutines.map((routine) => routine.id).toSet();
    final runningFieldIds = <int>{};
    if (_onlyRunning) {
      for (final routine in runningRoutines) {
        runningFieldIds.addAll(_routineFieldPathIds(routine));
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sections = <_RoutineListSection>[];
    if (runningRoutines.isNotEmpty && !_onlyRunning) {
      _addSingleSection(
        sections,
        (context) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Text(
            '${i18n.t('routine.in_work')} (${runningRoutines.length})',
            style: TextStyle(
              color: dim,
              fontSize: BortMetrics.of(context).textSize(BortTextRole.caption),
            ),
          ),
        ),
      );
      sections.add(
        _RoutineListSection(
          itemCount: runningRoutines.length,
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: _routinePlate(runningRoutines[index]),
          ),
        ),
      );
    }
    if (activeFieldId != null && activeFieldId == fieldLayer.rootId) {
      _appendAllFieldSections(
        sections,
        fieldLayer: fieldLayer,
        routineLayer: routineLayer,
        traceLayer: traceLayer,
        now: now,
        excludedRoutineIds: _onlyRunning ? const <int>{} : runningIds,
        includedRoutineIds: _onlyRunning ? runningIds : null,
        visibleFieldIds: _onlyRunning ? runningFieldIds : null,
      );
    } else if (activeFieldId != null) {
      final orphans = routineLayer.routines
          .where(
            (routine) =>
                routine.fieldParents.isEmpty &&
                (!_onlyRunning || runningIds.contains(routine.id)),
          )
          .toList();
      final plan = _buildFieldTreePlan(
        nodeId: activeFieldId,
        depth: 0,
        visited: {},
        fieldLayer: fieldLayer,
        routineLayer: routineLayer,
        traceLayer: traceLayer,
        now: now,
        excludedRoutineIds: _onlyRunning ? const <int>{} : runningIds,
        includeOrphans: true,
        orphans: orphans,
        includedRoutineIds: _onlyRunning ? runningIds : null,
        visibleFieldIds: _onlyRunning ? runningFieldIds : null,
      );
      if (plan != null && plan.itemCount > 0) {
        sections.add(
          _RoutineListSection(
            itemCount: plan.itemCount,
            itemBuilder: (context, index) => _treeItemAt(context, plan, index),
          ),
        );
      }
    }
    final listModel = _RoutineListModel(sections);

    return LayoutBuilder(
      builder: (context, constraints) {
        Widget body;
        if (listModel.itemCount == 0) {
          body = Center(
            child: Text(i18n.t('routine.none'), style: TextStyle(color: dim)),
          );
        } else {
          body = ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
            itemCount: listModel.itemCount,
            itemBuilder: listModel.itemAt,
          );
        }
        body = Center(child: body);

        final activeNode = activeFieldId != null
            ? fieldLayer.nodes[activeFieldId]
            : null;
        final fieldName = activeFieldId == fieldLayer.rootId
            ? i18n.t('field.root')
            : activeNode?.name ?? '';

        return Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 8, end: 12),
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
                Expanded(child: body),
              ],
            ),
            PositionedDirectional(
              start: 12,
              bottom: 12,
              // Create and expand pults stay horizontal, side by side.
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Pult(
                    spec: PultSpec(
                      id: 'create_routine',
                      icon: Icons.add,
                      onTap: () => _create(context),
                    ),
                    fg: fg,
                    bg: bg,
                    signal: signal,
                    overrideSize: side,
                  ),
                  SizedBox(width: side * 0.25),
                  Pult(
                    spec: PultSpec(
                      id: 'expand_active_routines',
                      icon: _activeExpanded
                          ? Icons.unfold_less
                          : Icons.unfold_more,
                      onTap: () => _setActiveExpanded(!_activeExpanded),
                    ),
                    fg: fg,
                    bg: bg,
                    signal: signal,
                    overrideSize: side,
                  ),
                  SizedBox(width: side * 0.25),
                  Pult(
                    spec: PultSpec(
                      id: 'expand_all_done',
                      icon: _allDoneExpanded
                          ? Icons.unfold_less
                          : Icons.unfold_more,
                      onTap: () => _setAllDoneExpanded(!_allDoneExpanded),
                    ),
                    fg: fg,
                    bg: bg,
                    signal: signal,
                    overrideSize: side,
                  ),
                ],
              ),
            ),
            PositionedDirectional(
              end: 12,
              bottom: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (runningRoutines.isNotEmpty || _onlyRunning)
                    _filterPult(
                      id: 'filter_running_routines',
                      icon: Icons.filter_alt,
                      selected: _onlyRunning,
                      onTap: () => setState(() => _onlyRunning = !_onlyRunning),
                      fg: fg,
                      bg: bg,
                      signal: signal,
                      side: side,
                    ),
                  _filterPult(
                    id: 'filter_completed',
                    icon: Icons.check_box_outlined,
                    selected: _showCompleted,
                    onTap: () =>
                        setState(() => _showCompleted = !_showCompleted),
                    fg: fg,
                    bg: bg,
                    signal: signal,
                    side: side,
                  ),
                  _filterPult(
                    id: 'filter_scheduled',
                    icon: Icons.event_outlined,
                    selected: _showScheduled,
                    onTap: () =>
                        setState(() => _showScheduled = !_showScheduled),
                    fg: fg,
                    bg: bg,
                    signal: signal,
                    side: side,
                  ),
                  _filterPult(
                    id: 'filter_deleted',
                    icon: Icons.delete_outline,
                    selected: _showDeleted,
                    onTap: () => setState(() => _showDeleted = !_showDeleted),
                    fg: fg,
                    bg: bg,
                    signal: signal,
                    side: side,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// One collapsible "done" boundary inside a node plan.
class _DoneHeaderRow extends _NodeRow {
  _DoneHeaderRow(this.count, this.expanded, this.nodeId);
  final int count;
  final bool expanded;
  final int nodeId;
}

class _FieldPlate extends ConsumerWidget {
  final String title;
  final bool expanded;
  final bool hasChildren;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _FieldPlate({
    required this.title,
    required this.expanded,
    required this.hasChildren,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final side = PultScope.of(context).smallSide;
    final strokeW = side * bort.kStroke;
    final radius = side * bort.kRadius;
    final pad = side * bort.kFramePad * 0.6;
    final signal = bort.fgsignal;
    final mid = bort.mid;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: bort.bg,
          border: Border.all(color: mid, width: strokeW),
          borderRadius: BorderRadius.circular(radius),
        ),
        padding: EdgeInsets.all(pad),
        child: Row(
          children: [
            Container(
              color: mid,
              child: hasChildren
                  ? Icon(
                      expanded
                          ? Icons.expand_more
                          : Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_left
                          : Icons.chevron_right,
                      color: signal,
                      size: side * 0.5,
                    )
                  : SizedBox(width: side * 0.5, height: side * 0.5),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: bort.fg,
                  fontSize: BortMetrics.of(
                    context,
                  ).textSize(BortTextRole.header),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
