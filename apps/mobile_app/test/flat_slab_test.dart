import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/flat_slab.dart';

FlatSlabInput slab({
  double thickness = 200,
  double reaction = 400,
  double fcu = 30,
  bool drop = false,
  double? panelDepth,
  double? panelWidth,
}) => FlatSlabInput(
  spanXM: 6,
  spanYM: 5,
  thicknessMm: thickness,
  coverMm: 25,
  barDiaMm: 12,
  columnXmm: 400,
  columnYmm: 400,
  columnReactionKn: reaction,
  fcu: fcu,
  fy: 400,
  hasDropPanel: drop,
  dropPanelDepthMm: panelDepth,
  dropPanelWidthMm: panelWidth,
);

void main() {
  test(
    'the effective depth and the self weight are the section, not a guess',
    () {
      final r = flatSlabDesign(slab());
      expect(r.effectiveDepthMm, closeTo(200 - 25 - 6, 1e-9));
      expect(r.selfWeightKnm2, closeTo(5.0, 1e-9));
    },
  );

  test('the punching check goes through the shared engine', () {
    final r = flatSlabDesign(slab(reaction: 300));
    final check = r.checks.firstWhere((c) => c.name == 'punching');
    expect(r.punching, isNotNull);
    expect(check.value, closeTo(300, 1e-9));
    expect(check.limit, closeTo(r.punching!.capacityKn, 1e-9));
    // The state follows the ratio the engine computes, whichever way it goes.
    expect(
      check.state,
      r.punching!.ratioConcentric <= 1.0
          ? FlatSlabState.pass
          : FlatSlabState.fail,
    );
  });

  test(
    'a reaction the slab cannot punch through fails, and names the ratio',
    () {
      final r = flatSlabDesign(slab(reaction: 3000));
      final check = r.checks.firstWhere((c) => c.name == 'punching');
      expect(check.state, FlatSlabState.fail);
      expect(check.value!, greaterThan(check.limit!));
    },
  );

  test('a drop panel deepens the section the perimeter is taken on', () {
    final plain = flatSlabDesign(slab());
    final dropped = flatSlabDesign(slab(drop: true, panelDepth: 150));
    expect(dropped.dropPanelDepthMm, closeTo(350, 1e-9));
    expect(plain.dropPanelDepthMm, closeTo(200, 1e-9));
    // The deeper section carries more punching, so the capacity rises.
    expect(
      dropped.punching!.capacityKn,
      greaterThan(plain.punching!.capacityKn),
    );
  });

  test('no grade means no punching design, and it says why', () {
    final r = flatSlabDesign(slab(fcu: 0));
    expect(r.punching, isNull);
    final check = r.checks.firstWhere((c) => c.name == 'punching');
    expect(check.state, FlatSlabState.notComputed);
    expect(check.note, contains('grade'));
  });

  test(
    'the thickness and the moments are not computed, and each names its source',
    () {
      final r = flatSlabDesign(slab());
      final thickness = r.checks.firstWhere(
        (c) => c.name == 'minimum thickness',
      );
      expect(thickness.state, FlatSlabState.notComputed);
      expect(thickness.note, contains('6-6'));
      final moments = r.checks.firstWhere((c) => c.name == 'strip moments');
      expect(moments.state, FlatSlabState.notComputed);
      expect(moments.note, contains('equivalent frame'));
      // And a slab that cannot be finished is not reported as a pass.
      expect(r.state, isNot(FlatSlabState.pass));
    },
  );
}
