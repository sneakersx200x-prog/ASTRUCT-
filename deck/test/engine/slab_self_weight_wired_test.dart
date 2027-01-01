// The self weight the building is designed on comes from the floor it has, and
// it comes through the model the screens read - not from the engine alone.
//
// A 300 mm hollow-block floor with 200 mm blocks weighs its topping, its ribs
// and its blocks: 5.56 kN/m2 at a block density of 13. Weighed as solid
// concrete it is 7.50, which is 35 per cent heavier, and the difference is
// carried by every beam, column and footing in the building.
import 'package:astruct/engine/design/model/loads_of_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:flutter_test/flutter_test.dart';

Project _project({double? type, double? blockKnm3}) {
  final p = Project(name: 'slab weight');
  p.setValue('model', 'slabThicknessM', 0.300);
  p.setValue('loads', 'gConc', 25);
  p.setValue('loads', 'finishes', 1.5);
  p.setValue('loads', 'plaster', 0.5);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.5);
  p.setValue('loads', 'roofFinishes', 1.2);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 1.0);
  if (type != null) p.setValue('slab', 'type', type);
  if (blockKnm3 != null) p.setValue('slab', 'blockKnm3', blockKnm3);
  p.setValue('slab', 'toppingMm', 100);
  p.setValue('slab', 'ribWidthMm', 120);
  p.setValue('slab', 'ribSpacingMm', 500);
  p.setValue('slab', 'ribDepthMm', 300);
  return p;
}

void main() {
  test('a solid 300 mm floor weighs its thickness', () {
    final m = loadsOfProject(_project(), slabThicknessM: 0.300);
    expect(m.slabSelfKnm2, closeTo(7.50, 1e-9));
  });

  test('a hollow-block 300 mm floor with 200 mm blocks weighs 5.56, not 7.50',
      () {
    final m = loadsOfProject(_project(type: 1, blockKnm3: 13),
        slabThicknessM: 0.300);
    expect(m.slabSelfKnm2, closeTo(5.56, 0.01),
        reason: 'the blocks are 35 per cent of the floor and they are not '
            'concrete; 7.50 is the solid figure');
  });

  test('a waffle floor is heavier than a hollow one at the same geometry', () {
    // Ribs both ways: two strips of r overlap in r x r, so the ribs are
    // 2r - r^2 of the floor and the blocks (1 - r)^2. The engine already knows
    // this; the number is here so a later change to one kind shows against the
    // other.
    final solid = loadsOfProject(_project(type: 0), slabThicknessM: 0.300);
    final hollow = loadsOfProject(_project(type: 1, blockKnm3: 13),
        slabThicknessM: 0.300);
    final waffle = loadsOfProject(_project(type: 2, blockKnm3: 13),
        slabThicknessM: 0.300);
    expect(hollow.slabSelfKnm2!, closeTo(5.56, 0.01));
    expect(waffle.slabSelfKnm2!, closeTo(6.11, 0.02),
        reason: 'more rib, fewer blocks: a waffle is heavier than a hollow '
            'floor at the same depth, and both are lighter than solid '
            '${solid.slabSelfKnm2}');
    expect(waffle.slabSelfKnm2!, lessThan(solid.slabSelfKnm2!));
  });

  test('the dead load the card prints carries the floor it is built on', () {
    final solid = loadsOfProject(_project(), slabThicknessM: 0.300);
    final hollow = loadsOfProject(_project(type: 1, blockKnm3: 13),
        slabThicknessM: 0.300);
    // 5.56 + the four dead inputs (3.5) against 7.50 + 3.5.
    expect(hollow.totalDeadKnm2!, closeTo(9.06, 0.01));
    expect(solid.totalDeadKnm2!, closeTo(11.00, 0.01));
  });

  test('a hollow floor whose blocks are not described has no self weight', () {
    final m = loadsOfProject(_project(type: 1), slabThicknessM: 0.300);
    expect(m.slabSelfKnm2, isNull,
        reason: 'not a lighter slab and not a heavier one: no number at all');
    expect(m.totalDeadKnm2, isNull);
  });
}
