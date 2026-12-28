// What the cover page asks, and what it works out for itself.
//
// The four covers were questions on the page. They are inputs the drawing holds,
// but the page does not ask for them any more: the requirement is computed from
// the tables, so the page asks two things - the exposure class and the fire
// period - and a drawn cover that is not entered is a warning beside the
// answer, not a stop.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

Project _p(Map<String, dynamic> cover) => Project(
      name: 'cover',
      modules: <String, Map<String, dynamic>>{'cover': cover},
    );

void main() {
  test('the page asks two things, and the four covers are not among them', () {
    final CoverReadiness r = coverReadiness(ProjectInputs(
      project: _p(<String, dynamic>{'exposure': 'carbonation', 'fireHours': 2.0}),
    ));
    // The four covers are no longer asked for. What is still asked for is the
    // two the tables need and the page cannot compute: the aggregate (which row
    // of 2-25 applies) and the slab thickness (the page's minimum thickness at
    // this period). Neither is a cover.
    expect(r.unset, isNot(contains('slab cover')));
    expect(r.unset, isNot(contains('beam cover')));
    expect(r.unset, isNot(contains('column cover')));
    expect(r.unset, isNot(contains('footing cover')));
    expect(r.unset, isNot(contains('exposure class')));
    expect(r.unset, isNot(contains('fire period')));
    expect(r.unset, contains('aggregate type'));
    expect(r.unset, contains('slab thickness'));
    expect(r.drawnMissing.length, 4);
    expect(r.drawnMissing, contains('the drawn slab cover'));
    expect(r.drawnMissing, contains('the drawn beam cover'));
    expect(r.drawnMissing, contains('the drawn column cover'));
    expect(r.drawnMissing, contains('the drawn footing cover'));
  });

  test('the requirement is computed even when no drawn cover is entered', () {
    final CoverReadiness r = coverReadiness(ProjectInputs(
      project: _p(<String, dynamic>{'exposure': 'carbonation', 'fireHours': 2.0}),
    ));
    final CoverField slab = r.covers.fields.firstWhere((CoverField f) => f.key == 'slab');
    expect(slab.fireMinimumMm, greaterThan(0),
        reason: 'table 2-25 answers at 2 h whatever the drawing holds');
    final CoverField column =
        r.covers.fields.firstWhere((CoverField f) => f.key == 'column');
    expect(column.fireMinimumMm, 40);
  });

  test('an exposure class that is not entered is named', () {
    final CoverReadiness r = coverReadiness(ProjectInputs(
      project: _p(<String, dynamic>{'fireHours': 2.0}),
    ));
    expect(r.unset, contains('exposure class'));
  });

  test('a fire period that is not entered is named', () {
    final CoverReadiness r = coverReadiness(ProjectInputs(
      project: _p(<String, dynamic>{'exposure': 'carbonation'}),
    ));
    expect(r.unset, contains('fire period'));
  });

  test('a drawn cover the project holds is not a warning', () {
    final CoverReadiness r = coverReadiness(ProjectInputs(
      project: _p(<String, dynamic>{
        'exposure': 'carbonation',
        'fireHours': 2.0,
        'slab': 25.0,
        'beam': 30.0,
        'column': 40.0,
        'footing': 50.0,
      }),
    ));
    expect(r.drawnMissing, isEmpty);
    expect(r.covers.slabMm, 25);
  });
}
