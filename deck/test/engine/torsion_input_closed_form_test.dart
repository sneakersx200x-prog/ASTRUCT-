// The torsion input: what the line holds, and what the screen says about it.
//
// Null, zero and a torque are three different states and the engine keeps them
// apart: null is "nobody entered a torque", zero is "the torque is zero", and a
// torque with no type is a question the engine refuses to answer for the
// engineer. The paper lines are the engine's own words, so they are pinned
// here word for word.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/torsion/torsion_engine.dart';
import 'package:astruct/engine/design/torsion/torsion_input.dart';
import 'package:astruct/engine/input/project/project.dart';

void main() {
  test('a torque with no type is a question, and zero is not', () {
    expect(const BeamTorsionInput(tKNm: 12.5).needsType, isTrue);
    expect(
      const BeamTorsionInput(tKNm: 0, type: TorsionType.equilibrium).needsType,
      isFalse,
    );
    expect(const BeamTorsionInput(tKNm: 0).needsType, isFalse);
    expect(
      const BeamTorsionInput(tKNm: 0.01, type: TorsionType.compatibility)
          .needsType,
      isFalse,
    );
  });

  test('the stored shape round-trips, and a broken row is no row', () {
    const BeamTorsionInput v = BeamTorsionInput(
      tKNm: 12.5,
      type: TorsionType.equilibrium,
      source: TorsionInputSource.computed,
    );
    final BeamTorsionInput? back = BeamTorsionInput.fromJson(v.toJson());
    expect(back, isNotNull);
    expect(back!.tKNm, 12.5);
    expect(back.type, TorsionType.equilibrium);
    expect(back.source, TorsionInputSource.computed);
    // No number is no input; a string is not a number.
    expect(BeamTorsionInput.fromJson(null), isNull);
    expect(
      BeamTorsionInput.fromJson(<String, dynamic>{'type': 'equilibrium'}),
      isNull,
    );
    expect(BeamTorsionInput.fromJson(<String, dynamic>{'t': '12.5'}), isNull);
    // A number with no type keeps its type null: the engine does not choose.
    final BeamTorsionInput? bare = BeamTorsionInput.fromJson(
      <String, dynamic>{'t': 7},
    );
    expect(bare, isNotNull);
    expect(bare!.type, isNull);
    expect(bare.source, TorsionInputSource.manual);
  });

  test('a line that was never given a torque reads back as null', () {
    final Project p = Project(name: 'torsion');
    expect(readBeamTorsion(p, 'X1'), isNull);
    writeBeamTorsion(
      p,
      'X1',
      const BeamTorsionInput(tKNm: 12.5, type: TorsionType.compatibility),
    );
    final BeamTorsionInput? back = readBeamTorsion(p, 'X1');
    expect(back, isNotNull);
    expect(back!.tKNm, 12.5);
    expect(back.type, TorsionType.compatibility);
    // Another line is untouched: the input is per line, not per project.
    expect(readBeamTorsion(p, 'X2'), isNull);
  });

  test('the three states print three different lines', () {
    expect(
      torsionInputLine(null),
      'no torsion entered for this line: the design runs on the shear alone. '
      'This is an empty input, not a design for T = 0, and the two are printed '
      'differently on purpose.',
    );
    expect(
      torsionInputLine(const BeamTorsionInput(tKNm: 12.5)),
      'REVIEW | torsion type not named: T = 12.50 kN.m (typed here). '
      'Compatibility reduces the torque to the cracking value and equilibrium '
      'carries it whole, so the type decides the steel. Nothing is designed '
      'until it is named.',
    );
    expect(
      torsionInputLine(
        const BeamTorsionInput(tKNm: 12.5, type: TorsionType.equilibrium),
      ),
      'T = 12.50 kN.m (typed here), equilibrium: the whole torque is carried.',
    );
    expect(
      torsionInputLine(
        const BeamTorsionInput(
          tKNm: 4,
          type: TorsionType.compatibility,
          source: TorsionInputSource.computed,
        ),
      ),
      'T = 4.00 kN.m (computed from the model), compatibility: the torque is '
      'reduced to the cracking value.',
    );
  });
}
