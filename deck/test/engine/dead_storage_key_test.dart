// A test may not write a storage key that nothing writes any more.
//
// Three numbers moved house on 28-29 Dec 2026: the allowable bearing capacity,
// the founding depth and the soil unit weight lived on the footings card and
// live in the soil card now. Every one of them was a bug of the same shape - the
// number on the screen was not the number in the design - and each time a test
// kept writing the old key, which kept the old key alive and made the old read
// path look necessary.
//
// A test that writes a storage key by hand also pins the shape of storage: the
// day the key moves, the test is what says the move is wrong. So the rule is a
// list, not a principle: the keys below have no writer in the app, and a write
// to one of them from a test is a failure that names the file and the line.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Storage keys the app no longer writes. Adding one here is a decision: it
/// means the key is dead in `lib/` and nothing may revive it from `test/`.
const Map<String, String> _deadKeys = <String, String>{
  'qAllow':
      'the bearing capacity lives in soil/bearing; footings/qAllow is moved at '
          'load by Project._migrate and written by nothing',
  'soilDensity':
      'the soil unit weight lives in soil/unitWeight; footings/soilDensity is '
          'moved at load and written by nothing',
};

/// `setValue('module', 'key'` and `writeValue('module', 'key'` in one source.
final RegExp _write = RegExp(
  r"""(?:setValue|writeValue)\(\s*'([^']+)'\s*,\s*'([^']+)'""",
);

void main() {
  test('no test writes a storage key the app no longer writes', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        for (final RegExpMatch m in _write.allMatches(lines[i])) {
          final String module = m.group(1)!;
          final String key = m.group(2)!;
          if (module == 'footings' && _deadKeys.containsKey(key)) {
            offenders.add('${e.path}:${i + 1} writes $module/$key - '
                '${_deadKeys[key]}');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('the app itself does not write them either', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        for (final RegExpMatch m in _write.allMatches(lines[i])) {
          if (m.group(1) == 'footings' && _deadKeys.containsKey(m.group(2))) {
            offenders.add('${e.path}:${i + 1} writes ${m.group(1)}/${m.group(2)}');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('and the keys are really dead: nothing in the app reads them either', () {
    // The read path was removed once the tests stopped writing the old keys.
    // If a read comes back without a writer, this is the test that says so.
    final List<String> offenders = <String>[];
    final RegExp read = RegExp(
      r"""(?:maybeNumber|value<[^>]*>)\(\s*'footings'\s*,\s*'([^']+)'""",
    );
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        for (final RegExpMatch m in read.allMatches(lines[i])) {
          if (_deadKeys.containsKey(m.group(1))) {
            offenders.add('${e.path}:${i + 1} reads footings/${m.group(1)}');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  // The stronger rule, as a ratchet: a test may not write a storage key by
  // hand at all. It should call the same save the screen calls, and a key with
  // no save function is a key with no legitimate writer - that is the defect,
  // not the test.
  //
  // There are 723 such calls across 95 files today. A blind sweep of them is a
  // different job from this one, so the rule lands as a ratchet: every file may
  // hold no more than the count recorded in the baseline, the total only goes
  // down, and a new file with a direct write fails on the day it is added. The
  // number is the debt, and it is visible.
  test('no file writes more storage keys by hand than it did yesterday', () {
    final File baseline = File('test/engine/direct_storage_writes_baseline.json');
    expect(baseline.existsSync(), isTrue);
    final Map<String, dynamic> recorded =
        (jsonDecode(baseline.readAsStringSync()) as Map<String, dynamic>);
    final Map<String, dynamic> counts = recorded['files'] as Map<String, dynamic>;

    final RegExp write = RegExp(r'(?:setValue|writeValue)\(');
    final List<String> worse = <String>[];
    int total = 0;
    for (final FileSystemEntity e
        in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final int now = write.allMatches(e.readAsStringSync()).length;
      if (now == 0) continue;
      total += now;
      final int? before = (counts[e.path] as num?)?.toInt();
      if (before == null) {
        worse.add('${e.path}: $now direct writes, and it is not in the baseline');
      } else if (now > before) {
        worse.add('${e.path}: $now, was $before');
      }
    }
    expect(worse, isEmpty, reason: worse.join('\n'));
    expect(total, lessThanOrEqualTo((recorded['total'] as num).toInt()),
        reason: 'the debt only goes down');
  });
}
