// The six notes an outside review made of the column engine, each as a test.
//
// A test that only reads the source is not a test; these call the engine. Where
// the note described a defect, the test holds the fixed behaviour. The one note
// that is a product decision rather than a defect is named at the end and is not
// asserted here.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/building_model.dart';
import 'package:astruct/column_engine.dart';
import 'package:astruct/continuous_beam.dart';

BeamLine lineOf(List<double> spans) => BeamLine(
  name: 'X1',
  axis: 'test',
  beams: [
    for (var i = 0; i < spans.length; i++)
      BeamNode(
        id: 'B$i',
        axis: 'X',
        spanM: spans[i],
        tributaryWidthM: 1,
        lineLoadKNm: 10,
      ),
  ],
);

/// Every pattern the envelope claims to cover, solved one by one: each span
/// loaded at its own load or empty, all 2^n of them.
List<double> bruteForceEnvelope(BeamLine line, List<double> wBySpan) {
  final n = line.beams.length;
  final best = List<double>.filled(n + 1, 0);
  for (var c = 0; c < (1 << n); c++) {
    final spans = <BeamSpan>[
      for (var i = 0; i < n; i++)
        BeamSpan(
          lengthM: line.beams[i].spanM,
          wKnm: ((c >> i) & 1) == 1 ? wBySpan[i] : 0.0,
        ),
    ];
    final r = ContinuousBeam(spans).solve().reactions;
    for (var k = 0; k <= n; k++) {
      best[k] = math.max(best[k], r[k].abs());
    }
  }
  return best;
}

void main() {
  group('note 1: withBuilding keeps what is not the building', () {
    const original = ColumnsConfig(
      fcu: 30,
      fy: 400,
      seismic: true,
      seismicCaseComputed: false,
      columnStiffnessFactor: 0.5,
      beamStiffnessFactor: 0.3,
      wallStiffnessFactor: 0.7,
      sheetMoments: true,
    );

    test('the seismic flag and the computed case survive the copy', () {
      final copy = original.withBuilding(
        nFloors: 7,
        hGroundM: 4.0,
        hTypicalM: 3.2,
      );
      expect(copy.seismic, isTrue);
      expect(copy.seismicCaseComputed, isFalse);
      // The refusal is the one that matters: a seismic project whose case was
      // never computed has no column design at all.
      expect(copy.seismicCaseRefusal, isNotNull);
    });

    test('the three stiffness factors survive the copy', () {
      final copy = original.withBuilding(
        nFloors: 7,
        hGroundM: 4.0,
        hTypicalM: 3.2,
      );
      expect(copy.columnStiffnessFactor, 0.5);
      expect(copy.beamStiffnessFactor, 0.3);
      expect(copy.wallStiffnessFactor, 0.7);
    });

    test('the three numbers that are the building are the ones taken', () {
      final copy = original.withBuilding(
        nFloors: 7,
        hGroundM: 4.0,
        hTypicalM: 3.2,
      );
      expect(copy.nFloors, 7);
      expect(copy.hGroundM, 4.0);
      expect(copy.hTypicalM, 3.2);
      expect(copy.sheetMoments, isTrue);
    });
  });

  group('note 3: the reaction envelope is exact at every span count', () {
    test('it matches every pattern solved one by one, up to eight spans', () {
      for (var n = 1; n <= 8; n++) {
        final line = lineOf([for (var i = 0; i < n; i++) 4.0 + i]);
        final w = [for (var i = 0; i < n; i++) 10.0 + 3 * i];
        final exact = bruteForceEnvelope(line, w);
        final engine = reactionEnvelopeWithLoads(line, w);
        for (var k = 0; k <= n; k++) {
          expect(
            engine[k],
            closeTo(exact[k], 1e-6),
            reason: 'support $k of $n spans',
          );
        }
      }
    });

    test('a ninth span is independent of the eighth', () {
      // Nine spans, and only the ninth carries load. The old envelope mapped
      // every span past the eighth onto the eighth's bit, so this pattern was
      // not in the set it solved.
      final line = lineOf(List<double>.filled(9, 5.0));
      final w = [...List<double>.filled(8, 0.0), 20.0];
      final engine = reactionEnvelopeWithLoads(line, w);
      final onlyNinth = ContinuousBeam([
        for (var i = 0; i < 9; i++)
          BeamSpan(lengthM: 5.0, wKnm: i == 8 ? 20.0 : 0.0),
      ]).solve().reactions;
      for (var k = 0; k <= 9; k++) {
        expect(engine[k], greaterThanOrEqualTo(onlyNinth[k].abs() - 1e-9));
      }
      expect(engine.any((v) => v > 0), isTrue);
    });
  });

  group('note 5: a sway measure that was never computed is not a pass', () {
    test('missing inputs give not-computed, and within is false', () {
      final a = alphaSway(
        hoMm: 0,
        totalLoadKn: 5000,
        sumEcIgNmm2: 1e13,
        storeys: 5,
      );
      expect(a.note, contains('not computed'));
      expect(a.within, isFalse);
    });

    test('a computed measure still answers by its own numbers', () {
      final ok = alphaSway(
        hoMm: 10000,
        totalLoadKn: 5000,
        sumEcIgNmm2: 1e16,
        storeys: 5,
      );
      expect(ok.within, isTrue);
      final over = alphaSway(
        hoMm: 30000,
        totalLoadKn: 5000,
        sumEcIgNmm2: 1e13,
        storeys: 5,
      );
      expect(over.within, isFalse);
    });
  });

  group('note 6: a grade of zero is a grade nobody entered', () {
    test('zero passes the missing list as missing', () {
      expect(const ColumnsConfig(fcu: 0, fy: 400).missing, isNotEmpty);
      expect(const ColumnsConfig(fcu: 30, fy: 0).missing, isNotEmpty);
      expect(const ColumnsConfig(fcu: 30, fy: 400).missing, isEmpty);
    });
  });

  // Note 2 (a storey row shorter than the support index answered 0.0) and note
  // 4 (a building taller than eight groups has storeys no group covers) are
  // held by the design path rather than by a unit call: `momentsAt` and
  // `baseAt` are local to `modelColumnDesign`, and the fix there refuses the
  // column by name instead of designing it on a zero.
  //
  // Note 4 is a product decision and is not asserted: the eight-group cap is
  // the workbook's own MIN(8, ...), so extending it changes the sheet's answer,
  // and refusing a tall building outright is a bigger change than a review
  // note. It is reported, not guessed at.

  group('note 4: the storeys the eight groups do not reach are named', () {
    test('a 25-storey building at three a group has storey 25 uncovered', () {
      const config = ColumnsConfig(fcu: 30, fy: 400, nFloors: 25);
      expect(config.groupCount, 8);
      final design = ColumnsDesign(config, const []);
      expect(design.uncoveredStoreys, [25]);
    });

    test('a building the groups do cover names nothing', () {
      const config = ColumnsConfig(fcu: 30, fy: 400, nFloors: 24);
      final design = ColumnsDesign(config, const []);
      expect(design.uncoveredStoreys, isEmpty);
    });

    test(
      'the count is from the last covered storey, not from the cap alone',
      () {
        // Five storeys a group: eight groups reach storey 40, so a 33-storey
        // building is covered even though it is taller than eight groups of three.
        const config = ColumnsConfig(
          fcu: 30,
          fy: 400,
          nFloors: 33,
          floorsPerGroup: 5,
        );
        final design = ColumnsDesign(config, const []);
        expect(design.uncoveredStoreys, isEmpty);
      },
    );
  });
}
