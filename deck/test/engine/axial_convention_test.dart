// The sign of an axial force, held against the reference file's own numbers.
//
// Two conventions meet here: the engine reports N positive in compression, the
// reference states it positive in tension. One function converts -
// axialForReference - and this test proves it against C08, the truss whose ties
// and struts the file names, so a comparison written later cannot quietly negate
// the number at its own call site.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/axial_convention.dart';

Map<String, dynamic> _load() =>
    jsonDecode(File('test/reference/structural-cases.json').readAsStringSync())
        as Map<String, dynamic>;

double? _quantity(String caseId, String name) {
  for (final dynamic raw in _load()['cases'] as List<dynamic>) {
    final Map<String, dynamic> c = raw as Map<String, dynamic>;
    if (c['id'] != caseId) continue;
    for (final dynamic q in c['quantities'] as List<dynamic>) {
      final Map<String, dynamic> m = q as Map<String, dynamic>;
      if (m['name'] == name) return (m['value'] as num).toDouble();
    }
  }
  return null;
}

void main() {
  test('the reference states its axial convention', () {
    // It is stated in one of the two places a reader looks: the JSON's own
    // conventions block, or the table at the top of the markdown. The owner's
    // regenerated file keeps it in the markdown («Axial N | tension positive»),
    // which is why this reads both - a test that insisted on the JSON alone
    // would fail every time the file is regenerated from the owner's source,
    // and a convention that lives only in a test is no convention at all.
    final Map<String, dynamic> conventions =
        _load()['conventions'] as Map<String, dynamic>;
    final String fromJson = (conventions['axial'] as String?) ?? '';
    final String fromMd = File('test/reference/ASTRUCT-structural-reference-cases.md')
        .readAsLinesSync()
        .firstWhere((String l) => l.contains('Axial N'), orElse: () => '');
    expect(
      '$fromJson $fromMd'.toUpperCase(),
      contains('TENSION'),
      reason: 'a file of force values that does not say which way they point is '
          'four cases waiting to be read backwards',
    );
    // The engine's side of it, in the one place the sign flips.
    expect(axialFromReference(1).isNegative, isTrue);
    expect(axialForReference(-1), greaterThan(0));
  });

  test('a strut and a tie, the way the reference file states them', () {
    // C08 is the Warren truss: the bottom chord is a tie, the top chord a strut.
    final double tie = _quantity('C08', 'N_B1B2')!;
    final double strut = _quantity('C08', 'N_T1T2')!;
    expect(tie, greaterThan(0), reason: 'the reference reads a tie positive');
    expect(strut, lessThan(0), reason: 'the reference reads a strut negative');

    // The same member in the engine: compression positive, so the signs swap.
    expect(axialFromReference(tie), lessThan(0));
    expect(axialFromReference(strut), greaterThan(0));
    expect(axialFromReference(strut), closeTo(40.0, 1e-9));
    expect(axialFromReference(tie), closeTo(-20.0, 1e-9));

    // And back, so a comparison can be written in either direction.
    expect(axialForReference(axialFromReference(tie)), closeTo(tie, 1e-12));
    expect(axialForReference(axialFromReference(strut)), closeTo(strut, 1e-12));
  });
}
