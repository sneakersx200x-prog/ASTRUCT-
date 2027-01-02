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

  // The stronger rule, as a ratchet on the KEYS rather than on a count.
  //
  // A count says a file may write five storage keys; it does not say which. A
  // file that drops one and adds a different one keeps the count and slips a
  // new hand-written key past the guard. So the baseline records the set of
  // keys each file writes, and the rule is: the set may only shrink. A key the
  // file did not already write is a failure on the day it is added.
  //
  // Three rules, and the ceiling is the third of them:
  //
  //   1. a file in the baseline may keep the keys it has, and lose keys - never
  //      gain one;
  //   2. a file NOT in the baseline may write none at all: a new fixture calls
  //      the app's writer, or it is the defect;
  //   3. the total may only go down. 1226 keys across 164 files, recorded on
  //      `73a483581` on 2 January 2027, is the ceiling, and one key over it
  //      fails this test.
  //
  // The number is meant to fall. It is regenerated only when a legitimate key
  // arrives that has no writer to call - and the commit says which key and
  // why. A regeneration without that sentence is the guard being reset, which
  // is the same as the guard being deleted.
  //
  // The end state is that test/ holds no storage key at all: a test calls the
  // same save the screen calls, and a key with no save function is a key with
  // no legitimate writer - the defect is there, not in the test.
  //
  // Whoever touches a file that builds a fixture by hand converts it to the
  // app's writer in the same commit. Not a campaign over 164 files: every touch
  // pays its own debt.
  test('no file writes a storage key it did not already write', () {
    final File baseline = File('test/engine/direct_storage_writes_baseline.json');
    expect(baseline.existsSync(), isTrue);
    final Map<String, dynamic> recorded =
        (jsonDecode(baseline.readAsStringSync()) as Map<String, dynamic>);
    // The header is what makes the ceiling readable: which head it was measured
    // on and when. A baseline without them is a number nobody can check.
    expect(recorded['head'], isA<String>());
    expect(recorded['recorded_on'], isA<String>());
    final Map<String, dynamic> files = recorded['files'] as Map<String, dynamic>;

    final RegExp write =
        RegExp(r"""(?:setValue|writeValue)\(\s*'([^']+)'\s*,\s*'([^']+)'""");
    final List<String> added = <String>[];
    int total = 0;
    for (final FileSystemEntity e
        in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final Set<String> now = <String>{
        for (final RegExpMatch m in write.allMatches(e.readAsStringSync()))
          '${m.group(1)}/${m.group(2)}',
      };
      if (now.isEmpty) continue;
      total += now.length;
      final List<String> before = <String>[
        for (final dynamic k in (files[e.path] as List<dynamic>? ?? <dynamic>[]))
          k as String,
      ];
      for (final String key in now) {
        if (!before.contains(key)) {
          added.add(before.isEmpty
              ? '${e.path} writes $key, and it is not in the baseline at all: a '
                  'new fixture writes no key by hand, it calls the app writer'
              : '${e.path} writes $key, which it did not write before');
        }
      }
    }
    expect(added, isEmpty, reason: added.join('\n'));
    expect(total, lessThanOrEqualTo((recorded['keys_total'] as num).toInt()),
        reason: 'the debt only goes down: ${recorded['keys_total']} on '
            '${recorded['head']}, $total now. A key added to the baseline needs '
            'a sentence in the commit naming it and why it has no writer to '
            'call; without one this is a reset, not a fix');
  });
}
