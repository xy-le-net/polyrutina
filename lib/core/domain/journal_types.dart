// lib/core/domain/journal_types.dart
// Persisted event IDs and flags shared by journal writers and readers.

/// Stable event IDs stored in the journal; do not renumber existing values.
class JournalType {
  static const int trace = 0;
  static const int routine = 1;
  static const int actor = 3;
  static const int fieldNode = 5;
  static const int template = 6;
  static const int importResolution = 7;

  /// `timer = 2` and `bort = 4` are reserved but have no projection.
  static const List<int> active = [trace, routine, actor, fieldNode, template];

  static const List<int> all = [
    trace,
    routine,
    actor,
    fieldNode,
    template,
    importResolution,
  ];
}

/// Bit flags persisted with journal entries and object state.
///
/// Routine priority flags, object marks, and journal-row marks share one
/// integer namespace: the priority flags live in routine bodies, while
/// row marks sit in the journal row's flags column. Bits are ordered so
/// object marks and row marks do not interleave.
class JournalFlag {
  // Routine priority flags (stored in the routine body, not the row).
  static const int urgent = 1 << 0;
  static const int emergency = 1 << 1;
  static const int important = 1 << 2;

  // Object operational attention: the tool requires servicing or repair,
  // the material is substandard or needs replenishment, or "continue" in
  // the sense of widening the horizon of options. Displayed as U+2692.
  static const int busted = 1 << 3;

  // Routine complexity (was complexOp).
  static const int complex = 1 << 4;

  // Journal-row marks (stored in the journal row flags column).
  // The row content is probably invalid (unreadable body or projection
  // threw); the row is skipped, the cursor advances, nothing blocks.
  // Displayed on the entity and recursively on its ancestors as
  // U+26A0 U+FE0E.
  static const int disputable = 1 << 5;

  // Server-confirmed: safe to delete. Merged from the former `synced` and
  // `fromServer` bits; not displayed.
  static const int anchored = 1 << 6;

  // The entry corrects or resolves something that existed before: trace
  // body correction, manual timer edit, import-conflict resolution.
  static const int correction = 1 << 7;

  // Synthetic historical timestamp supplied by a replay harness; not
  // displayed in the UI.
  static const int nightscribe = 1 << 8;

  static const List<int> all = [
    urgent,
    emergency,
    important,
    busted,
    complex,
    disputable,
    anchored,
    correction,
    nightscribe,
  ];
}

const int kJournalOverhead = 24;
