// A list of shared names that nobody re-reads is a list that rots.
//
// `tool/name_collisions.md` says which names two engines own and where each of
// them sits. Line numbers move, fields get renamed, and the file goes on
// sending a reader to a line that no longer holds the name - with confidence,
// which is the part that costs. So the file is held to the code here: every
// entry must still find its name at the line it names, and every name listed
// must still have at least two owners.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

class _Entry {
  _Entry(this.path, this.line, this.name);
  final String path;
  final int line;
  final String name;
}

List<_Entry> _read() {
  final file = File('tool/name_collisions.md');
  expect(file.existsSync(), isTrue,
      reason: 'tool/name_collisions.md is the list this test holds to the code');
  final entries = <_Entry>[];
  String? name;
  for (final raw in file.readAsLinesSync()) {
    final heading = RegExp(r'^## `([^`]+)`').firstMatch(raw);
    if (heading != null) {
      name = heading.group(1);
      continue;
    }
    final bullet = RegExp(r'^- `(lib/[^`]+\.dart):(\d+)`').firstMatch(raw);
    if (bullet != null && name != null) {
      entries.add(_Entry(bullet.group(1)!, int.parse(bullet.group(2)!), name));
    }
  }
  return entries;
}

void main() {
  test('every listed line still carries the name it is listed under', () {
    final entries = _read();
    expect(entries, isNotEmpty,
        reason: 'the list parsed to nothing, so this test proves nothing');
    final misses = <String>[];
    for (final e in entries) {
      final file = File(e.path);
      if (!file.existsSync()) {
        misses.add('${e.path}:${e.line} — the file is gone');
        continue;
      }
      final lines = file.readAsLinesSync();
      if (e.line > lines.length) {
        misses.add('${e.path}:${e.line} — the file has ${lines.length} lines');
        continue;
      }
      if (!lines[e.line - 1].contains(e.name)) {
        misses.add('${e.path}:${e.line} — reads '
            '"${lines[e.line - 1].trim()}", not ${e.name}');
      }
    }
    expect(misses, isEmpty, reason: misses.join('\n'));
  });

  test('every listed name still has at least two owners', () {
    final byName = <String, List<_Entry>>{};
    for (final e in _read()) {
      byName.putIfAbsent(e.name, () => []).add(e);
    }
    final single = byName.entries
        .where((e) => e.value.length < 2)
        .map((e) => '${e.key}: ${e.value.length} owner(s)')
        .toList();
    expect(single, isEmpty,
        reason: 'a name with one owner is not a collision any more; take it '
            'out of the file rather than leaving a claim that is not true:\n'
            '${single.join('\n')}');
  });

  test('each name is listed in its own section', () {
    final source = File('tool/name_collisions.md').readAsStringSync();
    final sections = RegExp(r'^## `([^`]+)`', multiLine: true)
        .allMatches(source)
        .map((m) => m.group(1))
        .toList();
    expect(sections.toSet().length, sections.length,
        reason: 'the same name has two sections, so a reader gets two answers');
  });
}
