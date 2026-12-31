// A storey row with a number missing is a gap, not a zero.
//
// `heightM: _d(row[0]) ?? 0` read an unentered dead load as 0 kN, and 0 kN is
// not a light floor - it is a floor that does not exist. The weight and the
// base shear came out short with nothing on the page saying so, and the base
// shear is the one number that moves every element at once. A row that says 0
// in so many words is a stated zero and still passes.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';

Map<String, dynamic> project({required List<Object?> storeys}) => {
  'place': 'القاهرة',
  'type': 'type1',
  'soil': 'c',
  'importance': 'iii',
  'use': 'residential',
  'system': 'simpleFramesRcShearFrames',
  'ductility': 'adequate',
  'storeys': storeys,
  'planL': 20,
  'planB': 15,
  'regularPlan': true,
  'regularElevation': true,
  'detailingSatisfied': true,
  'periodSource': 'codeFormula',
};

/// The sentence with the bidi isolates taken out: `\u2066` and `\u2069` wrap
/// a number so it renders left-to-right inside an Arabic sentence, and they are
/// not part of what the sentence says. Without this every row below reads as if
/// the number had gone missing.
String _plain(String? s) => (s ?? '').replaceAll(RegExp('[\u2066-\u2069]'), '');

void main() {
  test('a row with no dead load is a gap, and the base shear is not computed', () {
    final i = decodeSeismicInput(
      jsonEncode(
        project(
          storeys: [
            [3, 1000, 0],
            [3, null, 0],
          ],
        ),
      ),
    )!;
    expect(i.storeyRowsGap, isNotNull);
    expect(_plain(i.storeyRowsGap), contains('صف 2'));
    expect(i.storeyRowsGap, contains('الحمل الميت'));
    final r = SeismicRun.run(i);
    expect(r.status, SeismicStatus.incomplete);
    expect(
      r.gates.map((g) => _plain(g.message)),
      anyElement(contains('صف 2: الحمل الميت مش مدخل')),
    );
    // The complete row is still read, so the screen can show what is there.
    expect(i.storeys, hasLength(1));
  });

  test('a written zero is a stated zero and passes', () {
    final i = decodeSeismicInput(
      jsonEncode(
        project(
          storeys: [
            [3, 1000, 0, 0.0018],
            [3, 800, 0, 0.0018],
          ],
        ),
      ),
    )!;
    expect(i.storeyRowsGap, isNull);
    expect(i.storeys, hasLength(2));
    final r = SeismicRun.run(i);
    expect(r.status, SeismicStatus.computed, reason: r.gates.join('\n'));
  });

  test('a row too short to hold the three numbers is a gap too', () {
    final i = decodeSeismicInput(
      jsonEncode(
        project(
          storeys: [
            [3, 1000, 0],
            [3],
          ],
        ),
      ),
    )!;
    expect(_plain(i.storeyRowsGap), contains('صف 2'));
    expect(i.storeys, hasLength(1));
  });

  test('a save keeps the half row and the gap it causes', () {
    final first = decodeSeismicInput(
      jsonEncode(
        project(
          storeys: [
            [3, 1000, 0],
            [3, null, 0],
          ],
        ),
      ),
    )!;
    final saved = encodeSeismicInput(first);
    final again = decodeSeismicInput(saved)!;
    expect(again.storeyRowsGap, isNotNull);
    expect(again.storeysDropped, hasLength(1));
    expect(again.storeysDropped.single[0], 3);
    expect(again.storeysDropped.single[1], isNull);
    expect(SeismicRun.run(again).status, SeismicStatus.incomplete);
  });

  test('a gap says which numbers are missing, one row at a time', () {
    final i = decodeSeismicInput(
      jsonEncode(
        project(
          storeys: [
            [null, 1000, 0],
            [3, 1000, null],
          ],
        ),
      ),
    )!;
    expect(_plain(i.storeyRowsGap), contains('صف 1: المنسوب مش مدخل'));
    expect(_plain(i.storeyRowsGap), contains('صف 2: الحمل الحي مش مدخل'));
  });
}
