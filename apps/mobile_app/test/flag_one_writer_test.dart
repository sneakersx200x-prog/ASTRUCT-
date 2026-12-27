// Every key that carries a flag has one writer, and no screen writes it.
//
// The exposure class taught this the hard way. `model/exposureClass` had two
// writers - the cover card and the chips on the aggregate screen - and only the
// cover card cleared `model/exposureNeedsReview` afterwards. The flag is not a
// label on a card: it puts the value in the cover readiness's unset list, which
// the column design, the beam list and the bar schedules all read. So a class
// chosen on the screen that prints جدول 2-21 wrote the class and left the app
// saying the project had no class at all, and only the cover card could take
// that back.
//
// A guard for that one key would have caught that one key. The rule is general,
// so the guard is too, and it is checked in three directions:
//
//   1. No file under lib/ writes a declared key except its one writer. The
//      state layer is allowed: it owns the migration that creates a flagged
//      project, and the setters a screen calls instead of writing a key.
//   2. Every declared key is actually written by the file named for it, so the
//      table cannot rot into a list of keys nobody writes.
//   3. Every flag key in the tree is declared. A new `*Confirmed`, `*NeedsReview`,
//      `*Stale`, `*Dirty` or `*Unconfirmed` cannot arrive without its writer
//      being named here, which is the point: the next one will not be found by
//      a person reading a diff at two in the morning.
//
// The scan reads whole files, not lines: a call split across three lines is the
// shape that hid `layout/appliedBoundary` from a line-by-line sweep, and a
// guard that only sees one-line calls is a guard with a door in it.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// module/key -> the one file under lib/ allowed to write it.
///
/// A key is here because it carries a flag. The flag is written with the value,
/// by the same file, in the same edit: a value that moves without its flag is
/// the defect this table exists to stop.
const Map<String, String> kOneWriter = {
  'model/exposureClass': 'cover_writer.dart',
  'model/exposureNeedsReview': 'cover_writer.dart',
  'aggregate/nominalMaxMm': 'aggregate_writer.dart',
  'aggregate/sizeConfirmed': 'aggregate_writer.dart',
  'aggregate/kind': 'aggregate_writer.dart',
  'aggregate/kindConfirmed': 'aggregate_writer.dart',
};

/// The state layer. It owns the migration that creates a flagged project, and
/// the setters a screen calls so that no screen writes a key itself.
const String kStateLayer = 'app_state.dart';

/// The write calls a screen or a store has to go through.
const String kWriteCalls = 'touch|touchAll|setValue|clear|clearInput';

/// `key` used as a storage key, with its module, in any write call.
///
/// Whitespace is matched across newlines on purpose: the call may be spread
/// over several lines, and a scan that misses those is a scan with a hole.
RegExp writesOf(String module, String key) => RegExp(
  "(?:$kWriteCalls)\\s*\\(\\s*'${RegExp.escape(module)}'\\s*,\\s*'${RegExp.escape(key)}'",
);

/// A flag's own name: the suffixes this codebase gives a key that says "this
/// value is not settled yet".
final RegExp _flagKey = RegExp(
  r"'([A-Za-z0-9_]+)'\s*,\s*'([A-Za-z0-9_]*(?:NeedsReview|Confirmed|Unconfirmed|Stale|Dirty))'",
);

class _Source {
  _Source(this.path, this.text);
  final String path;
  final String text;

  String get name => path.split(Platform.pathSeparator).last;

  /// The line a character offset sits on, 1-based, for a message a person can
  /// open.
  int lineOf(int offset) => '\n'.allMatches(text.substring(0, offset)).length + 1;

  String excerptAt(int offset) {
    final start = offset;
    var end = text.indexOf('\n', start);
    if (end < 0) end = text.length;
    final from = text.lastIndexOf('\n', start) + 1;
    return text.substring(from, end).trim();
  }
}

List<_Source> _lib() => [
  for (final f in Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart')))
    _Source(f.path, f.readAsStringSync()),
];

/// Read once, on the first test that asks. The tree is read inside a test, not
/// while the file is being loaded: a guard that throws on import reports as a
/// broken file instead of as a failing check.
late final List<_Source> sources = _lib();

void main() {

  test('no file writes a flagged key but its one writer', () {
    final offenders = <String>[];
    for (final s in sources) {
      if (s.name == kStateLayer) continue;
      for (final entry in kOneWriter.entries) {
        final parts = entry.key.split('/');
        if (s.name == entry.value) continue;
        for (final m in writesOf(parts[0], parts[1]).allMatches(s.text)) {
          offenders.add(
            '${s.path}:${s.lineOf(m.start)}: ${s.excerptAt(m.start)} '
            '(${entry.key}, owned by ${entry.value})',
          );
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'a key with a flag is written by its one writer only. A second '
          'writer is a second place the flag has to be cleared, and the one '
          'that forgets is the one nobody sees: ${offenders.join(' | ')}',
    );
  });

  test('every declared key is written by the file named for it', () {
    final missing = <String>[];
    for (final entry in kOneWriter.entries) {
      final parts = entry.key.split('/');
      final owner = sources.where((s) => s.name == entry.value);
      if (owner.isEmpty) {
        missing.add('${entry.key}: ${entry.value} is not under lib/');
        continue;
      }
      if (!owner.any((s) => writesOf(parts[0], parts[1]).hasMatch(s.text))) {
        missing.add('${entry.key}: ${entry.value} never writes it');
      }
    }
    expect(
      missing,
      isEmpty,
      reason:
          'the table names a writer per key, and a key nobody writes is a row '
          'that stopped meaning anything: ${missing.join(' | ')}',
    );
  });

  test('every flag key in the tree is declared', () {
    final undeclared = <String>[];
    for (final s in sources) {
      for (final m in _flagKey.allMatches(s.text)) {
        final key = '${m.group(1)}/${m.group(2)}';
        if (!kOneWriter.containsKey(key)) {
          undeclared.add('${s.path}:${s.lineOf(m.start)}: $key');
        }
      }
    }
    expect(
      undeclared,
      isEmpty,
      reason:
          'a key that carries a flag needs one writer, named in kOneWriter, '
          'and the flag cleared with the value. Declare it before it ships: '
          '${undeclared.join(' | ')}',
    );
  });
}
