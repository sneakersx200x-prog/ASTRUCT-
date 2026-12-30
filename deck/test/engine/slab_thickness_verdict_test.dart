// The fire-thickness verdict, on the slab that is actually poured.
//
// The cover rule read a 140 mm thickness of its own, so a 90 mm slab was
// reported sound at a two-hour period (the table asks 100 mm) and a 160 mm slab
// was reported failed at four hours (the table asks 150). Both are verdicts on
// a number that was not the building's, and the first is the dangerous one: a
// check that passes a thin slab is worse than one that fails a thick one.
//
// Table (2-25) and its note, p.2-41: not thinner than 100 mm for one to two
// hours, not thinner than 150 mm for three to four.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

Project _project({required double thicknessM, required double fireHours}) {
  final Project p = Project(name: 'fire thickness');
  p.modules['model'] = <String, dynamic>{'slabThicknessM': thicknessM};
  p.modules['cover'] = <String, dynamic>{'fireHours': fireHours};
  return p;
}

CoverInputs _covers(Project p) => coverInputs(ProjectInputs(project: p));

void main() {
  test('a beam width handed in nowhere comes from the project', () {
    final Project p = Project(name: 'beam width');
    p.modules['model'] = <String, dynamic>{'beamWidthM': 0.30, 'columnSideM': 0.40};
    final ProjectInputs i = ProjectInputs(project: p);
    expect(i.beamWidthOf, 300);
    expect(i.columnLeastDimensionOf, 400);
    expect(coverInputs(i).beamWidthMm, 300);
    expect(coverInputs(i).columnLeastDimensionMm, 400);
  });

  test('a project that states no size has the size named, not assumed', () {
    final Project p = Project(name: 'no sizes');
    p.modules['cover'] = <String, dynamic>{'fireHours': 2};
    final CoverReadiness r = coverReadiness(ProjectInputs(project: p));
    expect(r.unset, contains('the slab thickness'));
    expect(r.unset, contains('the beam width'));
    expect(r.unset, contains('the column dimension'));
  });

  test('a 90 mm slab at a two-hour period is not sound', () {
    final CoverInputs c = _covers(_project(thicknessM: 0.09, fireHours: 2));
    expect(c.slabMinimumThicknessMm, 100);
    expect(c.slabThicknessMm, 90);
    expect(c.slabThicknessOk, isFalse,
        reason: '90 mm against the table\'s 100: the row must refuse, not '
            'borrow a 140 from the app');
  });

  test('a 160 mm slab at a four-hour period is sound', () {
    final CoverInputs c = _covers(_project(thicknessM: 0.16, fireHours: 4));
    expect(c.slabMinimumThicknessMm, 150);
    expect(c.slabThicknessMm, 160);
    expect(c.slabThicknessOk, isTrue,
        reason: '160 mm clears the table\'s 150: the row must not fail it on '
            'the app\'s 140');
  });

  test('a caller with only a project still gets the building\'s slab', () {
    // Every schedule and screen that builds `ProjectInputs(project: p)` has no
    // model in hand; the thickness is read from the same key the model is.
    final Project p = _project(thicknessM: 0.25, fireHours: 2);
    expect(ProjectInputs(project: p).slabThicknessOf, 250);
    expect(coverInputs(ProjectInputs(project: p)).slabThicknessMm, 250);
  });

  test('a thickness handed in still wins over the project\'s', () {
    final Project p = _project(thicknessM: 0.25, fireHours: 2);
    expect(
      coverInputs(ProjectInputs(project: p, slabThicknessMm: 180))
          .slabThicknessMm,
      180,
    );
  });
}
