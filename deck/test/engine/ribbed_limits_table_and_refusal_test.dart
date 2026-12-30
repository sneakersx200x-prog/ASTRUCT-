// The ribbed panel against the three things it was missing: the dimensional
// limits of 6-2-2 refuse the panel, Table (4-10) row (ب) p.4-65 holds its depth,
// and the bay's ratio is stated instead of assumed.
//
// Every case here names its clause and its page, because a number without one is
// a number nobody can check:
//
//   6-2-2-1 p.6-14  e <= 700 mm; b >= max(100, t/3); ts >= max(50, e/10)
//   Table (4-10) p.4-65, row (ب)  ln/t: 20 simply supported, 23 one end
//                   continuous, 24 both, 8 cantilever - ribbed slabs and buried
//                   beams in one row, not the solid slab's 25/28/31/10
//   cl. 4-3-1-3 para (ب)          the values are divided by 0.40 + fy/700,
//                   Eq [4-81], for a grade other than 420
//   cl. 4-3-1-3 para (د)          the table stops above 6 m, above a 2 m
//                   cantilever, and for heavy or non-uniform loading
//   6-2-1-2 p.6-4                 a panel is two-way when its long side is no
//                   more than twice its short side
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/ribbed_slab.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

RibbedPanelDesign design({
  double e = 500,
  double ribWidth = 120,
  double topping = 60,
  double depth = 300,
  double shortSpan = 4.0,
  double longSpan = 9.0,
  double wu = 12,
  double live = 4,
  double fy = 420,
  RibbedSupportState support = RibbedSupportState.simplySupported,
  bool oneWay = true,
  // cl 4-3-2's two declarations. The table is applied only where the finishes
  // tolerate the deflection and the use is ordinary, and the engine answers an
  // absent declaration with "not applied" - which is what the last test in the
  // table group checks.
  bool? ordinaryUse = true,
  bool? finishesTolerate = true,
}) =>
    ribbedPanelDesign(
      dimensions: RibbedDimensions(
        kind: RibbedKind.ribbed,
        ribSpacingMm: e,
        ribWidthMm: ribWidth,
        toppingMm: topping,
        depthMm: depth,
      ),
      shortSpanM: shortSpan,
      longSpanM: longSpan,
      wuKnm2: wu,
      liveLoadKnm2: live,
      flangeComplete: true,
      toppingMm: topping,
      coverMm: 25,
      barMm: 12,
      fcu: 30,
      fy: fy,
      oneWay: oneWay,
      support: support,
      ordinaryUse: ordinaryUse,
      finishesTolerate: finishesTolerate,
    );

Project _project({num? type}) {
  final p = Project(name: 'بلاطة');
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 420);
  p.put(StorageKey.coverSlab, 25);
  p.put(StorageKey.slabBarDia, 12);
  p.put(StorageKey.slabThickness, 140);
  p.put(StorageKey.coverSlab, 25);
  if (type != null) p.put(StorageKey.slabType, type);
  return p;
}

BuildingModel _model(Project p) => BuildingModel.forTests(
      xSpans: const <double>[4],
      ySpans: const <double>[5],
      floors: 1,
      slabThicknessM: 0.14,
      loads: const LoadModel(
        slabThicknessM: 0.14,
        concreteKnm3: 25,
        sdlKnm2: 2.0,
        liveKnm2: 2.0,
        deadFactor: 1.4,
        liveFactor: 1.6,
        wallKnm2: 0,
        wallHeightM: 0,
      ),
      inputs: ProjectInputs(project: p),
    );

void main() {
  group('the dimensions of 6-2-2 refuse the panel', () {
    test('a clear space over 700 mm is refused, and the clause is named', () {
      final d = design(e: 750, topping: 80);
      expect(d.limitFailures, isNotEmpty);
      expect(d.refused, isTrue);
      expect(d.refusalReason, contains('6-2-2-1'));
      expect(d.refusalReason, contains('700'));
    });

    test('a rib narrower than max(100, t/3) is refused', () {
      // t = 300: t/3 = 100, so 90 mm is short by 10.
      final d = design(ribWidth: 90, depth: 300);
      expect(d.refused, isTrue);
      expect(d.refusalReason, contains('rib width'));
      expect(d.refusalReason, contains('6-2-2-1'));
    });

    test('a topping under max(50, e/10) is refused', () {
      // e = 700: e/10 = 70, so 60 mm is short.
      final d = design(e: 700, topping: 60, ribWidth: 120);
      expect(d.refused, isTrue);
      expect(d.refusalReason, contains('topping'));
      expect(d.refusalReason, contains('6-2-2-1'));
    });

    test('a panel inside every dimension is not refused by them', () {
      final d = design(e: 500, ribWidth: 120, topping: 60, depth: 300);
      expect(d.limitFailures, isEmpty);
      expect(d.refusalReason, isNot(contains('6-2-2-1')));
    });
  });

  group('Table (4-10) row (ب) p.4-65 holds the depth', () {
    test('simply supported: 4.0 m over 20 x 0.80 asks for 250 mm', () {
      final d = design(shortSpan: 4.0, depth: 300);
      expect(d.thicknessWaiver.applies, isTrue);
      // Item هـ: C = 0.80, the strict end of the 0.80 to 1.00 on b/B.
      expect(d.thicknessWaiver.ratio, closeTo(16, 1e-9));
      expect(d.thicknessWaiver.requiredMm, closeTo(250, 1e-6));
      expect(d.thicknessWaiver.met, isTrue);
      expect(d.refused, isFalse);
    });

    test('the same span at 180 mm is refused by the table, not by a pass', () {
      final d = design(shortSpan: 4.0, depth: 180);
      expect(d.thicknessWaiver.fails, isTrue);
      expect(d.refused, isTrue);
      expect(d.refusalReason, contains('4-10'));
      expect(d.refusalReason, contains('250'));
    });

    test('one end continuous is 23 and both ends 24, not the solid row', () {
      final one = design(shortSpan: 3.68, support: RibbedSupportState.endSpan);
      final both = design(shortSpan: 3.84, support: RibbedSupportState.continuous);
      expect(one.thicknessWaiver.ratio, closeTo(23 * 0.80, 1e-9));
      expect(one.thicknessWaiver.requiredMm, closeTo(200, 1e-6));
      expect(both.thicknessWaiver.ratio, closeTo(24 * 0.80, 1e-9));
      expect(both.thicknessWaiver.requiredMm, closeTo(200, 1e-6));
    });

    test('fy 500 divides the ratio by 0.40 + fy/700, Eq [4-81]', () {
      final d = design(shortSpan: 4.0, depth: 300, fy: 500);
      expect(d.thicknessWaiver.ratio,
          closeTo(20 / (0.40 + 500 / 700) * 0.80, 1e-9));
      expect(d.thicknessWaiver.requiredMm, closeTo(278.57, 0.02));
      expect(d.thicknessWaiver.fyCorrectionPending, isTrue);
    });

    test('a clear span over 6 m is outside the table and says so', () {
      final d = design(shortSpan: 6.5, depth: 300);
      expect(d.thicknessWaiver.applies, isFalse);
      expect(d.thicknessWaiver.met, isFalse);
      expect(d.thicknessWaiver.caveat, contains('4-10'));
      expect(d.thicknessWaiver.caveat, contains('not applied'));
      // The panel is not refused by a table that does not reach it, and the
      // caveat says the exemption was not claimed.
      expect(d.refusalReason, isNot(contains('4-10')));
    });
  });

  group('item هـ: the coefficient of Fig (4-32) on b/B', () {
    test('b/B at or below 0.30 is the flat 0.80 leg', () {
      // 120 / 500 = 0.24.
      final d = design(e: 500, ribWidth: 120);
      expect(d.thicknessWaiver.ratio, closeTo(20 * 0.80, 1e-9));
      expect(d.thicknessWaiver.requiredMm, closeTo(250, 1e-6));
    });

    test('b/B between 0.30 and 1.00 follows the line, not the flat leg', () {
      // 120 / 240 = 0.50: 0.80 + (2/7)(0.20) = 0.857142857.
      final d = design(e: 240, ribWidth: 120);
      expect(d.thicknessWaiver.ratio, closeTo(20 * (0.80 + 2 / 7 * 0.20), 1e-9));
      expect(d.thicknessWaiver.requiredMm, closeTo(4000 / (20 * 0.857142857), 0.02));
    });

    test('b/B at 1.00 is the rectangular section, and the depth is the table\'s',
        () {
      final d = design(e: 120, ribWidth: 120);
      expect(d.thicknessWaiver.ratio, closeTo(20, 1e-9));
      expect(d.thicknessWaiver.requiredMm, closeTo(200, 1e-6));
    });

    test('the curve is the figure\'s, and the flat 0.80 is its left leg only',
        () {
      expect(teeFactorFromRibRatio(null), 0.80);
      expect(teeFactorFromRibRatio(0.10), 0.80);
      expect(teeFactorFromRibRatio(0.30), 0.80);
      expect(teeFactorFromRibRatio(0.65), closeTo(0.80 + 2 / 7 * 0.35, 1e-12));
      expect(teeFactorFromRibRatio(1.00), 1.00);
      expect(teeFactorFromRibRatio(1.40), 1.00);
    });
  });

  test('a panel nobody declared ordinary is not given the table', () {
    // The wiring defect this test was written for: the two declarations were
    // not passed into the waiver at all, so it answered applies: false and
    // requiredMm: 0 on every ribbed panel, and a zero read as "no requirement".
    final d = design(shortSpan: 4.0, ordinaryUse: null, finishesTolerate: null);
    expect(d.thicknessWaiver.applies, isFalse);
    expect(d.thicknessWaiver.requiredMm, 0);
    expect(d.thicknessWaiver.reason, contains('4-3-2'));
    expect(d.thicknessWaiver.met, isFalse);
  });

  group('the direction is the bay ratio of 6-2-1-2 p.6-4', () {
    test('a 5 m by 4 m bay is two-way by ratio and the panel says so', () {
      final d = design(shortSpan: 4.0, longSpan: 5.0);
      expect(d.bayRatio, closeTo(1.25, 1e-9));
      expect(d.twoWayByRatio, isTrue);
      expect(d.oneWay, isTrue);
      expect(d.caveats.any((String c) => c.contains('6-2-1-2')), isTrue);
    });

    test('a 9 m by 4 m bay is one-way by ratio and carries no such sentence',
        () {
      final d = design(shortSpan: 4.0, longSpan: 9.0);
      expect(d.twoWayByRatio, isFalse);
      expect(d.caveats.any((String c) => c.contains('6-2-1-2')), isFalse);
    });
  });

  group('the solid engine refuses a ribbed project by name', () {
    test('slab.type = 1 designs no solid panel and names the type', () {
      final panels = slabPanelsForModel(_model(_project(type: 1)));
      expect(panels.panels, isEmpty);
      expect(panels.refused, isNotEmpty);
      expect(panels.refused.first, contains('ribbed (hordi)'));
      expect(panels.refused.first, contains('slab.type = 1'));
      expect(panels.refused.first, contains('6-2-2'));
    });

    test('slab.type = 2 is refused as a waffle, not as a ribbed slab', () {
      final panels = slabPanelsForModel(_model(_project(type: 2)));
      expect(panels.panels, isEmpty);
      expect(panels.refused.first, contains('waffle'));
    });

    test('slab.type = 0 is designed the way it always was', () {
      final panels = slabPanelsForModel(_model(_project(type: 0)));
      expect(panels.panels, isNotEmpty);
      expect(panels.refused, isEmpty);
    });
  });
}
