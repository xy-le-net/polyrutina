// Loads and projects field events; manages the graph and active selection.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/fields/application/field_repository.dart';
import 'package:polyrutina/features/fields/application/field_access.dart';
import 'package:polyrutina/features/fields/domain/field_node.dart';
import 'package:polyrutina/features/fields/domain/field_tree.dart';

export 'package:polyrutina/features/fields/domain/field_node.dart';

/// Loads the field graph from cache/journal and tracks its active selection.
///
/// Atomicity rule: operations write the journal first and then change
/// in-memory state. Inside a journal transaction the published graph is not
/// touched; operations work on a copy-on-write draft (cloned nodes plus
/// root/active bookkeeping) that is committed when the transaction commits
/// (the pump then applies the written entries to the published graph) and
/// dropped on rollback. Listeners are notified only outside transactions.
class FieldLayer extends ChangeNotifier implements FieldAccess {
  FieldLayer(this._repository);

  final FieldRepository _repository;
  @override
  final Map<int, Field> nodes = {};
  @override
  int? rootId;
  int? activeFieldId;

  // Copy-on-write draft active while a journal transaction is open. The
  // published graph (nodes, rootId, activeFieldId) stays untouched.
  bool _draftActive = false;
  final Map<int, Field> _draftNodes = {};
  int? _draftRootId;
  int? _draftActiveFieldId;

  Timer? _saveTimer;
  int _lastJournalId = 0;
  JournalLayer? _journal;

  Future<void> init(JournalLayer journal) async {
    _journal = journal;
    final cache = await _repository.load();
    _lastJournalId = cache.needsJournalReplay ? 0 : cache.lastJournalId;
    activeFieldId = cache.activeFieldId;
    for (final node in cache.nodes) {
      nodes[node.id] = node;
      if (node.isRoot && rootId == null) rootId = node.id;
    }

    journal.register(
      name: 'field',
      types: [JournalType.field],
      apply: _applyEntry,
      reset: _resetMemory,
      initialLastId: _lastJournalId,
      onProgress: (id) {
        _lastJournalId = id;
        _scheduleSave();
      },
    );
    if (cache.needsJournalReplay) {
      journal.clearMark('field');
      await journal.pump();
    }

    notifyListeners();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------- draft

  void _ensureDraft(JournalLayer journal) {
    if (_draftActive) return;
    if (!journal.inTransaction) return;
    _draftActive = true;
    _draftNodes.clear();
    _draftRootId = rootId;
    _draftActiveFieldId = activeFieldId;
    journal.afterTransaction(_commitDraft, onRollback: _dropDraft);
  }

  Future<void> _commitDraft() async {
    _draftActive = false;
    _draftNodes.clear();
    _draftRootId = null;
    _draftActiveFieldId = null;
    _scheduleSave();
    notifyListeners();
  }

  Future<void> _dropDraft() async {
    _draftActive = false;
    _draftNodes.clear();
    _draftRootId = null;
    _draftActiveFieldId = null;
    notifyListeners();
  }

  /// Published node by id, bypassing the draft; used by `_applyEntry`.
  Field? _publishedNode(int id) => nodes[id];

  /// Returns the published graph view for read-only traversal.
  Map<int, Field> get _readNodes =>
      _draftActive ? _mergedNodes() : nodes;

  /// Merges the draft over the published graph for reads inside a
  /// transaction: draft clones win, untouched published nodes are kept.
  Map<int, Field> _mergedNodes() {
    if (_draftNodes.isEmpty) return nodes;
    final merged = Map<int, Field>.of(nodes);
    merged.addAll(_draftNodes);
    return merged;
  }

  /// Returns a writable node: inside a transaction this is the draft clone
  /// (created on first touch from the published node); outside it is the
  /// published node itself.
  Field? _writable(JournalLayer journal, int id) {
    if (!journal.inTransaction) return nodes[id];
    _ensureDraft(journal);
    final draft = _draftNodes[id];
    if (draft != null) return draft;
    final published = nodes[id];
    if (published == null) return null;
    final copy = Field.fromJson(published.toJson());
    _draftNodes[id] = copy;
    return copy;
  }

  /// Graph view for graph operations (attach/detach/remove): inside a
  /// transaction the merged draft, outside the published graph.
  Map<int, Field> _writableGraph(JournalLayer journal) {
    if (!journal.inTransaction) return nodes;
    _ensureDraft(journal);
    // Ensure every node touched by graph algorithms is a draft clone so
    // mutations never leak into the published graph.
    for (final id in nodes.keys) {
      if (!_draftNodes.containsKey(id)) {
        _draftNodes[id] = Field.fromJson(nodes[id]!.toJson());
      }
    }
    return _draftNodes;
  }

  int? get _effectiveRootId =>
      _draftActive ? _draftRootId : rootId;

  void _afterMutation(JournalLayer journal) {
    if (journal.inTransaction) return;
    _scheduleSave();
    notifyListeners();
  }

  // ------------------------------------------------------------- storage

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 200), _saveToFile);
  }

  Future<void> _saveToFile() async {
    await _repository.save(
      activeFieldId: activeFieldId,
      nodes: nodes.values.toList(),
      lastJournalId: _lastJournalId,
    );
  }

  Future<void> saveNow() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _saveToFile();
  }

  void setActiveField(int id) {
    if (activeFieldId == id) return;
    activeFieldId = id;
    _scheduleSave();
    notifyListeners();
  }

  // ------------------------------------------------------------ projection

  void _applyEntry(JournalEntry e) {
    final data = jsonDecode(e.body) as Map<String, dynamic>;
    final action = data['action'] as String?;

    switch (action) {
      case 'reset':
        nodes.clear();
        rootId = null;
        activeFieldId = null;
        break;
      case 'create':
        final bodyId = (data['id'] as num?)?.toInt();
        final id = bodyId ?? e.id;
        final name = data['name'] as String? ?? '';
        final parents =
            (data['parents'] as List?)
                ?.map((x) => (x as num).toInt())
                .toList() ??
            [];
        final isRoot = data['is_root'] as bool? ?? false;

        if (!nodes.containsKey(id)) {
          nodes[id] = Field(
            id: id,
            name: name,
            parents: parents,
            isRoot: isRoot,
          );
          for (final pId in parents) {
            nodes[pId]?.children.add(id);
          }
        }
        if (isRoot && rootId == null) {
          rootId = id;
          activeFieldId ??= id;
        }
        break;
      case 'rename':
        final id = (data['id'] as num).toInt();
        _publishedNode(id)?.name = data['name'] as String? ?? '';
        break;
      case 'attach':
        final childId = (data['id'] as num).toInt();
        final parentId = (data['parent'] as num).toInt();
        final child = _publishedNode(childId);
        final parent = _publishedNode(parentId);
        if (child != null && parent != null) {
          if (!child.parents.contains(parentId)) child.parents.add(parentId);
          if (!parent.children.contains(childId)) {
            parent.children.add(childId);
          }
        }
        break;
      case 'detach':
        final childId = (data['id'] as num).toInt();
        final parentId = (data['parent'] as num).toInt();
        final child = _publishedNode(childId);
        final parent = _publishedNode(parentId);
        if (child != null && parent != null) {
          child.parents.remove(parentId);
          parent.children.remove(childId);
        }
        break;
      case 'delete':
        final id = (data['id'] as num).toInt();
        final node = nodes.remove(id);
        if (node != null) {
          for (final pId in node.parents) {
            nodes[pId]?.children.remove(id);
          }
          for (final cId in node.children) {
            nodes[cId]?.parents.remove(id);
          }
          if (activeFieldId == id) {
            activeFieldId = rootId;
          }
        }
        break;
      default:
        // Unknown field actions are recorded as a noop diagnostic and
        // skipped, matching the unified lenient policy of all projections.
        // A damaged body still throws; the pump marks the row disputable.
        _journal?.reportNoop(e, 'field', action ?? '');
        return;
    }
    if (activeFieldId == null || !nodes.containsKey(activeFieldId)) {
      activeFieldId = (rootId != null && nodes.containsKey(rootId))
          ? rootId
          : null;
    }
    notifyListeners();
  }

  void _resetMemory() {
    nodes.clear();
    rootId = null;
    activeFieldId = null;
    notifyListeners();
  }

  // ----------------------------------------------------------- operations

  Future<Field> createRootIfNeeded(
    JournalLayer journal, {
    String name = 'Field',
    int? at,
  }) async {
    final root = _effectiveRootId;
    final rootNode = _draftActive
        ? _mergedNodes()[root]
        : (root != null ? nodes[root] : null);
    if (root != null && rootNode != null) {
      if (!_draftActive) activeFieldId ??= root;
      return rootNode;
    }

    final id = await journal.log(
      type: JournalType.field,
      body: jsonEncode({'action': 'create', 'name': name, 'is_root': true}),
      time: at,
    );
    if (journal.inTransaction) {
      _ensureDraft(journal);
      final node = Field(
        id: id,
        name: name,
        parents: const [],
        isRoot: true,
      );
      _draftNodes[id] = node;
      _draftRootId ??= id;
      _draftActiveFieldId ??= id;
      return node;
    }
    final existing = nodes[id];
    if (existing != null) {
      _afterMutation(journal);
      return existing;
    }
    throw StateError('Field $id was not projected after create.');
  }

  Future<Field> createField(
    JournalLayer journal,
    String name, {
    int? at,
  }) async {
    final id = await journal.log(
      type: JournalType.field,
      body: jsonEncode({'action': 'create', 'name': name, 'is_root': true}),
      time: at,
    );
    if (journal.inTransaction) {
      _ensureDraft(journal);
      final node = Field(
        id: id,
        name: name,
        parents: const [],
        isRoot: true,
      );
      _draftNodes[id] = node;
      _draftRootId ??= id;
      _draftActiveFieldId ??= id;
      return node;
    }
    final existing = nodes[id];
    if (existing != null) {
      _afterMutation(journal);
      return existing;
    }
    throw StateError('Field $id was not projected after create.');
  }

  Future<Field> createNode(
    JournalLayer journal, {
    required String name,
    required int parentId,
    int? at,
  }) async {
    final id = await journal.log(
      type: JournalType.field,
      body: jsonEncode({
        'action': 'create',
        'name': name,
        'parents': [parentId],
      }),
      time: at,
    );
    if (journal.inTransaction) {
      _ensureDraft(journal);
      final node = Field(
        id: id,
        name: name,
        parents: [parentId],
        isRoot: false,
      );
      _draftNodes[id] = node;
      final parent = _writable(journal, parentId);
      if (parent != null && !parent.children.contains(id)) {
        parent.children.add(id);
      }
      return node;
    }
    final existing = nodes[id];
    if (existing != null) {
      _afterMutation(journal);
      return existing;
    }
    throw StateError('Field $id was not projected after create.');
  }

  Future<void> renameNode(
    JournalLayer journal,
    int id,
    String name, {
    int? at,
  }) async {
    final n = findNode(id);
    if (n == null) return;
    await journal.log(
      type: JournalType.field,
      body: jsonEncode({'action': 'rename', 'id': id, 'name': name}),
      time: at,
    );
    if (journal.inTransaction) {
      final w = _writable(journal, id);
      if (w != null) w.name = name;
    }
    _afterMutation(journal);
  }

  Future<void> attachNode(
    JournalLayer journal,
    int childId,
    int parentId, {
    int? at,
  }) async {
    final graph = _writableGraph(journal);
    final child = graph[childId];
    final parent = graph[parentId];
    if (child == null || parent == null) return;
    if (!_canAttach(graph, childId, parentId)) return;
    await journal.log(
      type: JournalType.field,
      body: jsonEncode({'action': 'attach', 'id': childId, 'parent': parentId}),
      time: at,
    );
    if (journal.inTransaction) {
      if (!child.parents.contains(parentId)) child.parents.add(parentId);
      if (!parent.children.contains(childId)) parent.children.add(childId);
    }
    _afterMutation(journal);
  }

  Future<void> detachNode(
    JournalLayer journal,
    int childId,
    int parentId, {
    int? at,
  }) async {
    final graph = _writableGraph(journal);
    final child = graph[childId];
    final parent = graph[parentId];
    if (child == null || parent == null) return;
    if (!child.parents.contains(parentId)) return;
    await journal.log(
      type: JournalType.field,
      body: jsonEncode({'action': 'detach', 'id': childId, 'parent': parentId}),
      time: at,
    );
    if (journal.inTransaction) {
      child.parents.remove(parentId);
      parent.children.remove(childId);
    }
    _afterMutation(journal);
  }

  bool _canAttach(Map<int, Field> graph, int childId, int parentId) {
    if (childId == parentId) return false;
    if (!graph.containsKey(childId) || !graph.containsKey(parentId)) {
      return false;
    }
    // A cycle would appear if the child is already an ancestor of the
    // parent; walk the parent's ancestry through the supplied graph.
    final stack = <int>[parentId];
    final seen = <int>{};
    while (stack.isNotEmpty) {
      final current = stack.removeLast();
      if (current == childId) return false;
      if (!seen.add(current)) continue;
      final node = graph[current];
      if (node == null) continue;
      stack.addAll(node.parents);
    }
    return true;
  }

  bool isDescendant(int potentialDescendant, int ancestor) {
    return FieldTree.isDescendant(_readNodes, potentialDescendant, ancestor);
  }

  Future<void> deleteNode(
    JournalLayer journal,
    int id, {
    bool burn = false,
    int? at,
  }) async {
    final node = findNode(id);
    if (node == null) return;
    // The default root is protected; other roots can be deleted.
    final root = _effectiveRootId;
    if (node.isRoot && node.id == root) return;

    await journal.transaction(() async {
      _ensureDraft(journal);
      final graph = _writableGraph(journal);
      final current = graph[id];
      if (current == null) return;

      if (burn) {
        final children = List<int>.from(current.children);
        for (final cId in children) {
          await deleteNode(journal, cId, burn: true, at: at);
        }
      } else {
        // Reattach children to the default root before removing this node.
        final target = _effectiveRootId;
        if (target != null && target != id) {
          for (final cId in List<int>.from(current.children)) {
            await attachNode(journal, cId, target, at: at);
          }
        }
      }

      final graphNow = _draftNodes;
      final removed = graphNow.remove(id);
      if (removed != null) {
        for (final pId in removed.parents) {
          graphNow[pId]?.children.remove(id);
        }
        for (final cId in removed.children) {
          graphNow[cId]?.parents.remove(id);
        }
      }
      if (_draftActiveFieldId == id) {
        _draftActiveFieldId = _draftRootId;
      }

      await journal.log(
        type: JournalType.field,
        body: jsonEncode({'action': 'delete', 'id': id}),
        time: at,
      );
    });

    _afterMutation(journal);
  }

  // ---------------------------------------------------------------- reads

  /// Returns the node by id: the draft clone inside a transaction, the
  /// published node otherwise.
  Field? findNode(int id) {
    if (_draftActive) {
      final draft = _draftNodes[id];
      if (draft != null) return draft;
    }
    return nodes[id];
  }
}