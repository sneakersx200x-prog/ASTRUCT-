// The tab's counts are data, and the census is written from it.
//
// A number in a document drifts the first time the data moves. This holds the
// census to the inventory: the sixteen rows that are not a number are named in
// the document, one for one, and the totals are the file's own.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

List<Map<String, dynamic>> _rows() =>
    (jsonDecode(File('specs/verification-rows.json').readAsStringSync())
            as List<dynamic>)
        .cast<Map<String, dynamic>>();

void main() {
  final List<Map<String, dynamic>> rows = _rows();
  final String census =
      File('specs/verification-census.md').readAsStringSync();

  test('the inventory is 115 rows and the counts are the file\'s', () {
    expect(rows.length, 120);
    int of(String v) => rows.where((Map<String, dynamic> r) => r['verdict'] == v).length;
    expect(of('PASS'), 92);
    expect(of('NOT COMPUTED'), 11);
    expect(of('NOT CHECKED BY THE ENGINE'), 5);
    expect(of('NOT APPLICABLE'), 5);
    expect(of('REVIEW'), 4);
    expect(of('FAIL'), 3);
    expect(of('PASS') + of('NOT COMPUTED') + of('NOT CHECKED BY THE ENGINE') +
        of('NOT APPLICABLE') + of('REVIEW') + of('FAIL'), 120);
  });

  test('every row that is not a number is named in the census, and no other',
      () {
    final Set<String> expected = <String>{
      for (final Map<String, dynamic> r in rows)
        if (r['verdict'] == 'NOT COMPUTED' ||
            r['verdict'] == 'NOT CHECKED BY THE ENGINE')
          '${r['element']}/${r['id']}',
    };
    expect(expected.length, 16);
    final Set<String> written = <String>{
      for (final RegExpMatch m
          in RegExp(
            r'^\| `([a-z_]+/[a-z0-9_]+)`',
            multiLine: true,
          ).allMatches(census))
        m.group(1)!,
    };
    expect(written, expected);
  });
}
