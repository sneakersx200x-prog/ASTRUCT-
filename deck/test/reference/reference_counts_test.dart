// The reference file is the gate, and a document that quotes a count the file
// no longer has is a document nobody can audit: `README.md` said 18 models and
// 204 quantities while the JSON carried 19 and 222, and the case document said
// "fourteen cases" and "The 12 reject cases" in a file holding nineteen and
// thirteen. Every one of those numbers was written when it was true and then
// left behind, which is exactly the failure mode the reference exists to catch.
//
// This test reads the numbers out of the documents and out of the JSON and
// refuses to let them drift. It is not a test of engineering: it is a test that
// the file people quote is the file the engine is held to.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json() {
  final File f = File('test/reference/structural-cases.json');
  expect(f.existsSync(), isTrue, reason: 'the reference file is in the tree');
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

String _read(String path) {
  final File f = File(path);
  expect(f.existsSync(), isTrue, reason: '$path is in the tree');
  return f.readAsStringSync();
}

void main() {
  late Map<String, dynamic> ref;
  late List<dynamic> cases;
  late List<dynamic> rejects;
  late int quantities;
  late int crossChecks;
  late String doc;
  late String readme;

  setUpAll(() {
    ref = _json();
    cases = ref['cases'] as List<dynamic>;
    rejects = ref['reject_cases'] as List<dynamic>;
    quantities = cases.fold<int>(
        0, (int sum, dynamic c) => sum + ((c as Map<String, dynamic>)['quantities'] as List<dynamic>).length);
    crossChecks = cases.fold<int>(0, (int sum, dynamic raw) {
      final List<dynamic> qs = (raw as Map<String, dynamic>)['quantities'] as List<dynamic>;
      return sum +
          qs.where((dynamic q) {
            final String name = (q as Map<String, dynamic>)['name'] as String;
            return name.contains('closed_form') || name.startsWith('integral_');
          }).length;
    });
    doc = _read('test/reference/ASTRUCT-structural-reference-cases.md');
    readme = _read('test/reference/README.md');
  });

  test('the JSON is internally consistent', () {
    // No fixed total here on purpose. A hard-coded 222 has to be edited by hand
    // the moment a row is added or removed, and a number edited by hand is a
    // number nobody is measuring: the test would then agree with itself while
    // the file said something else. What is checked is the shape, and the
    // documents are checked against the count that comes out of the file.
    final Set<String> caseIds = <String>{};
    final Set<String> rejectIds = <String>{};
    for (final dynamic raw in cases) {
      final Map<String, dynamic> c = raw as Map<String, dynamic>;
      expect(caseIds.add(c['id'] as String), isTrue,
          reason: 'duplicate case id ${c['id']}');
      expect(c['quantities'], isA<List<dynamic>>());
      final Set<String> names = <String>{};
      for (final dynamic q in c['quantities'] as List<dynamic>) {
        final Map<String, dynamic> row = q as Map<String, dynamic>;
        expect(names.add(row['name'] as String), isTrue,
            reason: '${c['id']} carries ${row['name']} twice: one of the two is '
                'not being measured');
        expect(row['unit'], isA<String>());
        expect(row['value'], isA<num>());
        expect(row['tol'], isA<num>());
      }
    }
    for (final dynamic raw in rejects) {
      expect(rejectIds.add((raw as Map<String, dynamic>)['id'] as String), isTrue);
    }
    expect(quantities, greaterThan(0));
  });

  test('every case in the JSON has a section in the case document', () {
    for (final dynamic raw in cases) {
      final Map<String, dynamic> c = raw as Map<String, dynamic>;
      final int n = int.parse((c['id'] as String).substring(1));
      expect(doc.contains('## Case $n '), isTrue,
          reason: '${c['id']} (${c['name']}) has no "## Case $n" section');
      expect(doc.contains(c['name'] as String), isTrue,
          reason: '${c['id']} is named differently in the document than in the JSON');
    }
    final int sections = RegExp(r'^## Case \d+ ', multiLine: true)
        .allMatches(doc)
        .length;
    expect(sections, cases.length,
        reason: 'the document has $sections case sections and the JSON has '
            '${cases.length} cases');
  });

  test('every rejection in the JSON has a row in the rejection table', () {
    for (final dynamic raw in rejects) {
      final String id = (raw as Map<String, dynamic>)['id'] as String;
      expect(RegExp('^\\| $id \\|', multiLine: true).hasMatch(doc), isTrue,
          reason: '$id is in the JSON and has no row in the document');
    }
    final int rows =
        RegExp(r'^\| R\d\d \|', multiLine: true).allMatches(doc).length;
    expect(rows, rejects.length,
        reason: 'the document lists $rows rejection rows and the JSON carries '
            '${rejects.length}');
  });

  test('the numbers the documents state are the numbers the JSON holds', () {
    // The case document counts in words, the README in digits. Both are read,
    // because a count stated in two places is a count that can disagree with
    // itself.
    expect(doc.contains('للحالات المرجعية التسعتاشر'), isTrue,
        reason: 'the case document no longer says nineteen cases');
    expect(doc.contains('للحالات المرجعية الأربعتاشر'), isFalse,
        reason: 'the case document still says fourteen cases');
    expect(doc.contains('The ${rejects.length} reject cases the JSON carries'),
        isTrue,
        reason: 'the rejection table header does not match the JSON');
    expect(doc.contains('The same $quantities quantities are exported'), isTrue,
        reason: 'the automated-tests section quotes a quantity count the JSON '
            'does not have');
    expect(doc.contains('reports $quantities quantities, $quantities passed'),
        isTrue,
        reason: 'the selftest line quotes a quantity count the JSON does not '
            'have');
    expect(doc.contains('plus $crossChecks independent cross-checks'), isTrue,
        reason: 'the cross-check count does not match the rows in the JSON');
    expect(readme.contains('${cases.length} models ($quantities quantities)'),
        isTrue,
        reason: 'the README quotes a model or quantity count the JSON does not '
            'have');
  });

  test('no document carries a count the file has left behind', () {
    // The stale numbers are named, so a document that drifts back to one of
    // them fails here instead of in a reader's head.
    for (final String stale in <String>[
      '204 quantities',
      '18 models',
      '185 quantities',
      'The 12 reject cases',
      'للحالات المرجعية الأربعتاشر',
    ]) {
      expect(doc.contains(stale) || readme.contains(stale), isFalse,
          reason: '"$stale" is a count the file no longer has');
    }
  });
}
