// A wall's demand is the engineer's two numbers, and neither has a default.
//
// The interaction diagram is the column's, bent in the wall's own plane
// (cl. 6-4-2 to 6-4-6, which 6-5-2-1-1-أ sends the wall to). The demand point
// plotted on it is (M, N): the in-plane moment and the axial the wall carries.
// Both used to fall back to 0 one at a time, so a wall with no load entered
// plotted the origin - utilisation zero, the most reassuring number on the
// page, about a wall nobody had stated a load for.
//
// The section has the same rule and had it first: a zero thickness, a zero
// length or a zero ratio is not a wall, and `of` returns null rather than
// drawing a curve on a section that is not there.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/walls/wall_interaction.dart';

WallConfig _config() => const WallConfig(
  fcu: 30,
  fy: 400,
  fcd: 13.4,
  dc: 25,
  dcs: 10,
  ka: 1.0,
  cbd: 1.0,
  cover: 25,
);

WallInput _wall({
  double? t = 200,
  double? length = 2000,
  double? rhoPct = 0.50,
  double? puKn = 500,
  double? m2Knm = 80,
}) => WallInput(
  id: 'W1',
  t: t,
  length: length,
  rhoPct: rhoPct,
  puKn: puKn,
  m2Knm: m2Knm,
);

void main() {
  test('the section is refused, not drawn, when a dimension is missing', () {
    for (final (String what, WallInput wall) in [
      ('no thickness', _wall(t: null)),
      ('a zero thickness', _wall(t: 0)),
      ('no length', _wall(length: null)),
      ('a zero length', _wall(length: 0)),
      ('no steel ratio', _wall(rhoPct: null)),
      ('a zero steel ratio', _wall(rhoPct: 0)),
    ]) {
      expect(
        WallInteraction.of(wall, _config()),
        isNull,
        reason: '$what is not a section, so there is no curve to draw',
      );
    }
  });

  test('a section with its four numbers has a curve', () {
    final i = WallInteraction.of(_wall(), _config());
    expect(i, isNotNull);
    expect(i!.curve.points, isNotEmpty);
  });

  test('the demand is null when either number is missing', () {
    final i = WallInteraction.of(_wall(), _config())!;
    expect(
      i.demandOf(_wall(m2Knm: null)),
      isNull,
      reason:
          'no in-plane moment is not a moment of zero: the point would sit on '
          'the axial axis and read as a wall carrying no bending at all',
    );
    expect(
      i.demandOf(_wall(puKn: null)),
      isNull,
      reason: 'no axial is not an axial of zero',
    );
    expect(i.demandOf(_wall(puKn: null, m2Knm: null)), isNull);
  });

  test('the demand is the point the two numbers name', () {
    final i = WallInteraction.of(_wall(), _config())!;
    final d = i.demandOf(_wall(puKn: 500, m2Knm: 80));
    expect(d, isNotNull);
    // The same two numbers give the same reading, and a heavier axial at the
    // same moment uses more of the diagram than a lighter one.
    final light = i.demandOf(_wall(puKn: 200, m2Knm: 80))!;
    final heavy = i.demandOf(_wall(puKn: 900, m2Knm: 80))!;
    expect(
      heavy.utilisation,
      greaterThan(light.utilisation),
      reason: 'a wall carrying 900 kN is closer to its capacity than at 200 kN',
    );
  });
}
