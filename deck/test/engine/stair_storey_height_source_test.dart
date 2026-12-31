import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';

import 'stair_project_test_support.dart';

void main() {
  test('the stair prints the building project storey height', () {
    final project = stairProjectAtStoreyHeightMm(3200);
    expect(project.has('model', 'storeyHeightM'), isTrue);
    const input = StairSpaceInput(openingLengthMm: 4000, openingWidthMm: 2800);
    final oldSavedSpace = StairSpaceInput.fromJson({'floorHeightMm': 4700});

    expect(oldSavedSpace.toJson().containsKey('floorHeightMm'), isFalse);

    final space = StairSpaceSolver.solve(
      oldSavedSpace.copyWith(
        openingLengthMm: input.openingLengthMm,
        openingWidthMm: input.openingWidthMm,
      ),
      project: project,
    );
    expect(space.fits, isTrue);
    expect(space.storeyHeightMm, 3200);
    expect(space.riseMm, 3200);

    final detail = StairDetailer.detail(
      spaceInput: input,
      base: const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20),
      space: space,
    );
    final riseCheck = detail.checks.firstWhere(
      (check) => check.name == 'Rise from the risers',
    );
    expect(riseCheck.detail, contains('3200 mm'));
  });

  test('a storey height entered as zero is not reported as not entered', () {
    // A height of zero, a negative, or a non-number is a different state from a
    // height nobody typed: the refusal said "not entered" for all of them, and a
    // reader with a zero on the page was sent to type a number already there.
    final json = Project(
      name: 'zero height',
      modules: {
        'model': {'floors': 2, 'storeyHeightM': 0.0},
      },
    ).toJson()..['schema'] = 1;
    final project = Project.fromJson(json);
    final result = StairSpaceSolver.solve(const StairSpaceInput(), project: project);
    expect(result.fits, isFalse);
    expect(result.refusals.single.rule, StairRules.storeyHeightRequired);
    expect(
      result.refusals.single.message,
      contains('0.000 m'),
      reason: 'the sentence names the number that was entered',
    );
    expect(
      result.refusals.single.message,
      isNot(contains('is not entered')),
      reason: 'the height was entered; it is zero',
    );
  });

  test('the stair refuses without a project storey height', () {
    final json = Project(
      name: 'missing height',
      modules: {
        'model': {'floors': 2},
      },
    ).toJson()..['schema'] = 1;
    final project = Project.fromJson(json);
    expect(project.has('model', 'storeyHeightM'), isFalse);
    expect(
      project.modules['model']?.containsKey('storeyHeights') ?? false,
      isFalse,
    );

    final result = StairSpaceSolver.solve(
      const StairSpaceInput(),
      project: project,
    );
    expect(result.fits, isFalse);
    expect(result.totalRisers, 0);
    expect(result.storeyHeightMm, isNull);
    expect(result.refusals.single.rule, StairRules.storeyHeightRequired);
    expect(
      result.refusals.single.message,
      contains('storey height is not entered'),
    );
    expect(result.verdict, 'Not computed: the storey height is not entered.');
  });
}
