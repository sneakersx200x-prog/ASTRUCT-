import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// waits on: todo-01MATGQN3BKM0VVXSNATDM8SXR - «قيمة إدخال واحدة = بيت واحد
// وكاتب واحد»: a value with no reader is the same defect as a value with two homes.
//
// Every number the engine computes has a reader, or it says why not.
//
// The defect this closes came back three times in one night: a value is
// computed, a decision is taken beside it, and the decision does not read the
// value - so the element reports a state that is not the state of its own
// arithmetic. The beam's torsion, the slab's flexure, the footing's contact.
// Each was found by hand, one element at a time, which is not a way to run a
// project.
//
// The rule, in one line: a field of an engine result class must be read by a
// file other than the one that defines it, or be listed in
// tool/unread_fields.txt with its reason. A new field is red until one of the
// two is true.
//
// What this does not catch: a field read only inside its own file by something
// that is not the decision. That is the next refinement, and it needs a type
// the scanner can follow; this test is the floor, not the ceiling.

const _classes = {
  'BeamDesign': 'lib/beam_design.dart',
  'BeamResult': 'lib/beam_engine.dart',
  'PanelResult': 'lib/slab_engine.dart',
  'TwoWayDesign': 'lib/slab_two_way.dart',
  'ColumnGroupResult': 'lib/column_engine.dart',
  'FootingResult': 'lib/footing_engine.dart',
};

/// The allowlist: `Class.field  kind=…  reason`.
Set<String> _allowlist() {
  final out = <String>{};
  for (final line in File('tool/unread_fields.txt').readAsLinesSync()) {
    final t = line.trim();
    if (t.isEmpty || t.startsWith('#')) continue;
    final parts = t.split(RegExp(r'\s+'));
    if (parts.length < 3) continue;
    out.add(parts.first);
  }
  return out;
}

Set<String> _fieldsOf(String path, String cls) {
  final src = File(path).readAsStringSync();
  final start = src.indexOf('class $cls');
  expect(start, greaterThanOrEqualTo(0), reason: '$cls is not in $path');
  // The class body: from the declaration to the first closing brace in column
  // one, which is how every class in this tree ends.
  final end = src.indexOf('\n}', start);
  final body = src.substring(start, end < 0 ? src.length : end);
  return {
    for (final m in RegExp(
      r'^\s{2}final\s+[\w<>?,\. ]+\s+(\w+)\s*;',
      multiLine: true,
    ).allMatches(body))
      m.group(1)!,
  };
}

void main() {
  test('every engine field has a reader, or a reason in the allowlist', () {
    final allow = _allowlist();
    final texts = <String, String>{
      for (final f in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')))
        f.path: f.readAsStringSync(),
    };
    final missing = <String>[];
    var scanned = 0;
    var read = 0;
    for (final e in _classes.entries) {
      final own = e.value;
      for (final field in _fieldsOf(own, e.key)) {
        scanned++;
        final readers = texts.entries
            .where(
              (t) =>
                  t.key != own &&
                  RegExp('\\.$field\\b').hasMatch(t.value),
            )
            .map((t) => t.key)
            .toList();
        if (readers.isNotEmpty) {
          read++;
          continue;
        }
        if (allow.contains('${e.key}.$field')) continue;
        missing.add('${e.key}.$field');
      }
    }
    expect(
      missing,
      isEmpty,
      reason:
          'these fields are computed and read by no other file, and are not in '
          'tool/unread_fields.txt with a reason: ${missing.join(', ')}. A number '
          'with no reader is either shown or deleted.',
    );
    // The count is the point of the test as much as the assertion: it is the
    // number a person asks for when they want to know how much of the engine is
    // talking to itself.
    // ignore: avoid_print
    print('engine fields: $scanned scanned, $read read outside their own file, '
        '${scanned - read} allowlisted with a reason');
  });
}
