// The contract the kernel's equivalence tests read.
//
// The numbers in `structural-cases.json` are the reference every analysis
// engine is held to: eighteen cases, each solved twice - the classical formula
// and a separate stiffness solver - and ten cases that must be REFUSED rather
// than solved. This test holds the file itself: the shape a Dart test can read,
// the ids it prints on a failure, and the tolerance rule written once in the
// file's own meta rather than in each test.
//
// What it does not do, and cannot yet: compare an engine's numbers. There is no
// kernel to compare. When there is, its test reads this same file and prints
// `C01.R_A`, not `failed` - the shape below is what makes that possible.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _load() {
  final File f = File('test/reference/structural-cases.json');
  expect(f.existsSync(), isTrue, reason: 'the reference file is in the tree');
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  group('the reference file is a contract a test can read', () {
    test('eighteen cases, and every one has an id, a name and a method', () {
      final Map<String, dynamic> d = _load();
      final List<dynamic> cases = d['cases'] as List<dynamic>;
      expect(cases.length, 18);
      for (final dynamic raw in cases) {
        final Map<String, dynamic> c = raw as Map<String, dynamic>;
        expect(c['id'], isA<String>(), reason: 'every case is named');
        expect((c['id'] as String), matches(RegExp(r'^C\d\d$')));
        expect((c['name'] as String).trim(), isNotEmpty);
        expect(c['inputs'], isA<Map<String, dynamic>>());
        expect(c['quantities'], isA<List<dynamic>>());
      }
    });

    test('every quantity carries its own value and tolerance', () {
      final Map<String, dynamic> d = _load();
      int n = 0;
      for (final dynamic raw in d['cases'] as List<dynamic>) {
        final Map<String, dynamic> c = raw as Map<String, dynamic>;
        for (final dynamic q in c['quantities'] as List<dynamic>) {
          final Map<String, dynamic> m = q as Map<String, dynamic>;
          expect((m['name'] as String).trim(), isNotEmpty,
              reason: '${c['id']} has a quantity with no name');
          expect(m['value'], isA<num>(), reason: '${c['id']}.${m['name']}');
          expect(m['unit'], isA<String>(), reason: '${c['id']}.${m['name']}');
          final num tol = m['tol'] as num;
          expect(tol, greaterThan(0), reason: '${c['id']}.${m['name']}');
          n++;
        }
      }
      expect(n, greaterThan(100), reason: 'the file compares a lot of numbers');
    });

    test('the tolerance rule is stated once, in the file', () {
      final Map<String, dynamic> meta = _load()['meta'] as Map<String, dynamic>;
      expect(
        meta['tolerance_rule'],
        'abs(actual-ref) <= tol*max(1,abs(ref))',
        reason: 'the rule is the file\'s, not each test\'s own idea of close',
      );
      expect((meta['default_tol'] as num).toDouble(), 1e-9);
    });

    test('the cases that must be refused are named, and R01 is first', () {
      final Map<String, dynamic> d = _load();
      final List<dynamic> rejects = d['reject_cases'] as List<dynamic>;
      expect(rejects.length, 10);
      final List<String> ids = <String>[
        for (final dynamic r in rejects) (r as Map<String, dynamic>)['id'] as String,
      ];
      expect(ids.toSet().length, ids.length, reason: 'no id twice');
      expect(ids.first, 'R01',
          reason: 'a duplicate member in a truss doubles its stiffness and '
              'moves every force in the frame in silence - the worst row in '
              'the list, so it is the one a reader meets first');
    });
  });
}
