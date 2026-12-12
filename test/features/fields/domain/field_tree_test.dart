// test/features/fields/domain/field_tree_test.dart
// Unit tests for FieldTree: link reciprocity, cycle rejection, and
// descendant search over a multi-parent DAG. FieldTree is pure (no
// Flutter, no journal, no layer), so every case builds a node map by
// hand and asserts on it directly.

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/features/fields/domain/field_node.dart';
import 'package:polyrutina/features/fields/domain/field_tree.dart';

/// Builds a map of nodes with the given ids and (child -> parents)
/// topology. Children lists are filled from parents to keep the map
/// reciprocal, matching what FieldLayer maintains at runtime.
Map<int, FieldNode> _graph(Map<int, List<int>> parentsByChild) {
  final out = <int, FieldNode>{};
  for (final id in parentsByChild.keys) {
    out[id] = FieldNode(id: id);
  }
  for (final entry in parentsByChild.entries) {
    for (final parentId in entry.value) {
      out.putIfAbsent(parentId, () => FieldNode(id: parentId));
    }
  }
  for (final entry in parentsByChild.entries) {
    for (final parentId in entry.value) {
      out[entry.key]!.parents.add(parentId);
      if (!out[parentId]!.children.contains(entry.key)) {
        out[parentId]!.children.add(entry.key);
      }
    }
  }
  return out;
}

void main() {
  group('isDescendant', () {
    test('a child is a descendant of its parent', () {
      final g = _graph({
        1: [],
        2: [1],
      });
      expect(FieldTree.isDescendant(g, 2, 1), isTrue);
    });

    test('a parent is not a descendant of its child', () {
      final g = _graph({
        1: [],
        2: [1],
      });
      expect(FieldTree.isDescendant(g, 1, 2), isFalse);
    });

    test('a node is not its own descendant', () {
      // With no cycle, isDescendant(n, n) is false because the ancestor
      // is never reached from the parent chain before returning to n.
      // The check is "does ancestor appear among n's ancestors", and a
      // node cannot be its own ancestor in a well-formed DAG.
      final g = _graph({
        1: [],
        2: [1],
      });
      expect(FieldTree.isDescendant(g, 1, 1), isFalse);
    });

    test('transitive descendants are found through many levels', () {
      final g = _graph({
        1: [],
        2: [1],
        3: [2],
        4: [3],
      });
      expect(FieldTree.isDescendant(g, 4, 1), isTrue);
      expect(FieldTree.isDescendant(g, 3, 1), isTrue);
      expect(FieldTree.isDescendant(g, 1, 4), isFalse);
    });

    test('a shared ancestor is found through any parent chain', () {
      // 4 has parents 2 and 3; both descend from 1.
      final g = _graph({
        1: [],
        2: [1],
        3: [1],
        4: [2, 3],
      });
      expect(FieldTree.isDescendant(g, 4, 1), isTrue);
    });

    test('a broken parent chain (missing node) does not throw', () {
      // 3 references a parent 99 that is not in the map. The traversal
      // should skip it rather than throw.
      final g = _graph({
        1: [],
        3: [99],
      });
      expect(FieldTree.isDescendant(g, 3, 1), isFalse);
    });
  });

  group('canAttach', () {
    test('allows a new edge that does not close a cycle', () {
      final g = _graph({1: [], 2: []});
      expect(FieldTree.canAttach(g, 2, 1), isTrue);
    });

    test('rejects attaching a node to itself', () {
      // Child == parent is a one-cycle; a node cannot be its own ancestor.
      final g = _graph({1: []});
      expect(FieldTree.canAttach(g, 1, 1), isFalse);
    });

    test('rejects an edge that would form a cycle', () {
      // 1 -> 2 -> 3; trying to make 1 a child of 3 closes the cycle.
      final g = _graph({
        1: [],
        2: [1],
        3: [2],
      });
      expect(FieldTree.canAttach(g, 1, 3), isFalse);
    });

    test('rejects a duplicate edge', () {
      final g = _graph({
        1: [],
        2: [1],
      });
      expect(FieldTree.canAttach(g, 2, 1), isFalse);
    });

    test('rejects an edge involving a missing node', () {
      final g = _graph({1: []});
      expect(FieldTree.canAttach(g, 2, 1), isFalse);
      expect(FieldTree.canAttach(g, 1, 99), isFalse);
    });

    test('allows a second parent when no cycle results', () {
      // 3 has parent 2; adding 1 as a second parent is fine.
      final g = _graph({
        1: [],
        2: [1],
        3: [2],
      });
      expect(FieldTree.canAttach(g, 3, 1), isTrue);
    });
  });

  group('attach', () {
    test('adds a reciprocal edge on success', () {
      final g = _graph({1: [], 2: []});
      final ok = FieldTree.attach(g, 2, 1);
      expect(ok, isTrue);
      expect(g[2]!.parents, contains(1));
      expect(g[1]!.children, contains(2));
    });

    test('returns false and leaves the map untouched on a rejected edge', () {
      final g = _graph({
        1: [],
        2: [1],
        3: [2],
      });
      final ok = FieldTree.attach(g, 1, 3);
      expect(ok, isFalse);
      expect(g[1]!.parents, isEmpty);
      expect(g[3]!.children, isNot(contains(1)));
    });
  });

  group('detach', () {
    test('removes a reciprocal edge', () {
      final g = _graph({
        1: [],
        2: [1],
      });
      final ok = FieldTree.detach(g, 2, 1);
      expect(ok, isTrue);
      expect(g[2]!.parents, isNot(contains(1)));
      expect(g[1]!.children, isNot(contains(2)));
    });

    test('returns false when the edge does not exist', () {
      final g = _graph({1: [], 2: []});
      final ok = FieldTree.detach(g, 2, 1);
      expect(ok, isFalse);
    });

    test('returns false when either endpoint is missing', () {
      final g = _graph({1: []});
      expect(FieldTree.detach(g, 2, 1), isFalse);
      expect(FieldTree.detach(g, 1, 99), isFalse);
    });

    test('only removes the one parent, leaving others intact', () {
      final g = _graph({
        1: [],
        2: [],
        3: [1, 2],
      });
      final ok = FieldTree.detach(g, 3, 1);
      expect(ok, isTrue);
      expect(g[3]!.parents, [2]);
      expect(g[1]!.children, isEmpty);
      expect(g[2]!.children, contains(3));
    });
  });

  group('remove', () {
    test('removes the node and its incoming and outgoing edges', () {
      // 1 -> 2 -> 3; removing 2 leaves 1 and 3 with no link.
      final g = _graph({
        1: [],
        2: [1],
        3: [2],
      });
      final removed = FieldTree.remove(g, 2);
      expect(removed, isNotNull);
      expect(removed!.id, 2);
      expect(g.containsKey(2), isFalse);
      expect(g[1]!.children, isEmpty);
      expect(g[3]!.parents, isEmpty);
    });

    test('returns null for a missing node', () {
      final g = _graph({1: []});
      expect(FieldTree.remove(g, 99), isNull);
    });

    test('preserves unrelated links', () {
      // Diamond: 4 has parents 2 and 3; both from 1. Removing 2 must
      // leave 3's link to 4 and both links to 1 untouched.
      final g = _graph({
        1: [],
        2: [1],
        3: [1],
        4: [2, 3],
      });
      FieldTree.remove(g, 2);
      expect(g[1]!.children, [3]);
      expect(g[3]!.children, contains(4));
      expect(g[4]!.parents, [3]);
    });
  });
}
