// One rule for the clear spacing, and the 25 mm that was not in it.
//
// cl. 7-3-3-1, printed p.7-6 (recorded page reads at 600 and 900 dpi in
// docs/clause-readings.md:296 and aggregate_engine.dart:25-33): the clear
// spacing between single bars is the greater of the bar's own diameter and one
// and a half times the nominal maximum aggregate. The clause prints no 25 mm
// and no 30 mm. 25 mm was this app's practice, and it sat in four places as if
// the clause had asked for it.
//
// These tests hold the rule in one place: the factor is one constant, the
// answer is one function, a missing aggregate has no answer rather than a
// borrowed one, and the aggregate design's "two thirds of the clear spacing"
// limit is the same statement read backwards.

import 'package:astruct/engine/design/beam/panelled_beams.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/tools/spacing_requirement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the clause, read one way', () {
    test('a 12 mm bar at a 10 mm aggregate asks for 15 mm, not 25', () {
      final SpacingRequirement r = spacingRequirement(
        barDiaMm: 12,
        nominalMaxAggMm: 10,
      );
      expect(r.byAggregateMm, 15);
      expect(r.requiredMm, 15);
    });

    test('a 12 mm bar at a 20 mm aggregate asks for 30 mm', () {
      final SpacingRequirement r = spacingRequirement(
        barDiaMm: 12,
        nominalMaxAggMm: 20,
      );
      expect(r.requiredMm, 30);
    });

    test('the bar governs when it is the bigger term', () {
      final SpacingRequirement r = spacingRequirement(
        barDiaMm: 32,
        nominalMaxAggMm: 20,
      );
      expect(r.requiredMm, 32);
      expect(r.governing, contains('32'));
    });

    test('the factor is one constant, and two thirds is its inverse', () {
      expect(kAggregateSpacingFactor, 1.5);
      expect(1 / kAggregateSpacingFactor, closeTo(2 / 3, 1e-12));
    });
  });

  group('a missing aggregate has no answer', () {
    test('null is not a number', () {
      expect(
        spacingRequirementOrNull(barDiaMm: 16, nominalMaxAggMm: null),
        isNull,
      );
    });

    test('zero is not an aggregate either', () {
      expect(
        spacingRequirementOrNull(barDiaMm: 16, nominalMaxAggMm: 0),
        isNull,
      );
    });

    test('an entered aggregate gives the clause answer', () {
      final SpacingRequirement? r = spacingRequirementOrNull(
        barDiaMm: 16,
        nominalMaxAggMm: 20,
      );
      expect(r, isNotNull);
      expect(r!.requiredMm, 30);
    });
  });

  group('the beam layout follows the same rule', () {
    test('no 25 mm floor: 12 mm bar at a 10 mm aggregate is 15 mm clear', () {
      expect(clearGapMm(12, 10), 15);
    });

    test('the aggregate governs over the bar when it is bigger', () {
      expect(clearGapMm(12, 20), 30);
    });

    test('the bar governs when it is the bigger term', () {
      expect(clearGapMm(32, 20), 32);
    });

    test('without an aggregate there is no gap to take, and no placeholder', () {
      // The clause has no answer and this app does not invent one: 25 mm is
      // under the clause at a 20 mm aggregate, so a placeholder would detail
      // the section tighter than the code allows. The callers refuse first and
      // name the field; getting here without one is a programming error.
      expect(() => clearGapMm(16, 0), throwsArgumentError);
      expect(() => clearGapMm(16, -1), throwsArgumentError);
    });
  });

  group('the schedule counts layers at the clause gap', () {
    // A 200 mm web, 40 mm cover, 8 mm link leaves 104 mm clear. Five 16 mm
    // bars: at a 10 mm aggregate the gap is 15 and three fit a layer, at a
    // 20 mm aggregate the gap is 30 and only two do. Under the old 25 mm floor
    // both counts were the same, so the aggregate never reached the schedule.
    int? layers(double? agg) => layersInWeb(
      widthMm: 200,
      coverMm: 40,
      stirrupMm: 8,
      groups: <(int, double)>[(5, 16)],
      nominalMaxAggMm: agg,
    );

    test('a 10 mm aggregate fits three to a layer', () {
      expect(layers(10), 2);
    });

    test('a 20 mm aggregate needs three layers', () {
      expect(layers(20), 3);
    });

    test('no aggregate means the count is not made', () {
      expect(layers(null), isNull);
    });
  });
}
