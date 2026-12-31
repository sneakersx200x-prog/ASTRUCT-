// The contract the kernel's equivalence tests read.
//
// The numbers in `structural-cases.json` are the reference every analysis
// engine is held to: nineteen cases, each solved twice - the classical formula
// and a separate stiffness solver - and thirteen cases that must be REFUSED rather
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
    test('nineteen cases, and every one has an id, a name and a method', () {
      final Map<String, dynamic> d = _load();
      final List<dynamic> cases = d['cases'] as List<dynamic>;
      expect(cases.length, 19);
      for (final dynamic raw in cases) {
        final Map<String, dynamic> c = raw as Map<String, dynamic>;
        expect(c['id'], isA<String>(), reason: 'every case is named');
        expect((c['id'] as String), matches(RegExp(r'^C\d\d$')));
        expect((c['name'] as String).trim(), isNotEmpty);
        expect(c['inputs'], isA<Map<String, dynamic>>());
        expect(c['quantities'], isA<List<dynamic>>());
      }
    });

    test('the count the file holds is the count the document quotes', () {
      // The number is read, not remembered. It used to be written here by hand
      // and went stale the first time a quantity left the file: a test that
      // names 222 while the file holds 221 fails on the file it is meant to
      // guard. The document is the second source, so a drift between the two
      // is named rather than guessed.
      final Map<String, dynamic> d = _load();
      final int n = (d['cases'] as List<dynamic>).fold<int>(
        0,
        (int a, dynamic c) =>
            a + ((c as Map<String, dynamic>)['quantities'] as List<dynamic>).length,
      );
      final String doc =
          File('test/reference/ASTRUCT-structural-reference-cases.md').readAsStringSync();
      final RegExpMatch? quoted =
          RegExp(r'The same (\d+) quantities').firstMatch(doc);
      expect(quoted, isNotNull,
          reason: 'the case document quotes the count in its own words');
      final int said = int.parse(quoted!.group(1)!);
      expect(n, said,
          reason: 'the file holds $n quantities and the document says $said: '
              'the count is the contract, and a quantity that leaves the file '
              'is a comparison nobody makes any more');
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
      final int measured = (d['cases'] as List<dynamic>).fold<int>(
        0,
        (int a, dynamic c) =>
            a + ((c as Map<String, dynamic>)['quantities'] as List<dynamic>).length,
      );
      expect(n, measured,
          reason: 'every quantity in the reference is a row a test will compare');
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
      // Thirteen: the twelve the engine was solving in silence, plus the one
      // that was still missing from both the JSON and Appendix A - a
      // transverse load on a truss member, which has no bending stiffness to
      // carry it. The count is the contract, so it moves only when the list
      // does.
      expect(rejects.length, 13);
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

  // The cheapest and strongest test in the file: the reactions of a case have
  // to add up to the load on it. A number with its sign flipped, or a reaction
  // missing from the list, passes every per-quantity comparison that reads only
  // the value - and this catches it. The table is the same one `audit.py`
  // holds; it is written here because the CI is Dart and the audit is Python.
  group('every case balances', () {
    const Map<String, (List<String>, double)> statics =
        <String, (List<String>, double)>{
      'C01': (<String>['R_A', 'R_B'], 50.0),
      'C02': (<String>['R_A', 'R_B'], 60.0),
      'C06': (<String>['R_A', 'R_B', 'R_C'], 120.0),
      'C07': (<String>['R_A', 'R_B'], 60.0),
      'C15': (<String>['R_A', 'R_B', 'R_C'], 150.0),
      'C16': (<String>['R_Ay', 'R_Dy'], 144.0),
      'C12': (<String>['combined_R_Ay', 'combined_R_Ey'], 120.0),
    };
    // Read at declaration time, so no expect here: the file's existence is
    // asserted inside a test below.
    final Map<String, dynamic> data =
        jsonDecode(File('test/reference/structural-cases.json').readAsStringSync())
            as Map<String, dynamic>;
    final Map<String, Map<String, double>> byCase =
        <String, Map<String, double>>{
      for (final dynamic raw in data['cases'] as List<dynamic>)
        (raw as Map<String, dynamic>)['id'] as String: <String, double>{
          for (final dynamic q in raw['quantities'] as List<dynamic>)
            (q as Map<String, dynamic>)['name'] as String:
                ((q)['value'] as num).toDouble(),
        },
    };

    for (final MapEntry<String, (List<String>, double)> e in statics.entries) {
      test('${e.key}: the reactions add up to the load', () {
        final Map<String, double> q = byCase[e.key]!;
        double sum = 0;
        for (final String name in e.value.$1) {
          expect(q.containsKey(name), isTrue,
              reason: '${e.key} has no $name: a reaction missing from the '
                  'reference is the case that does not balance');
          sum += q[name]!;
        }
        final double total = e.value.$2;
        expect((sum - total).abs(), lessThanOrEqualTo(1e-9 * (total.abs() < 1 ? 1 : total.abs())),
            reason: '${e.key}: sum of ${e.value.$1.join(' + ')} = $sum, '
                'load = $total');
      });
    }
  });
}
