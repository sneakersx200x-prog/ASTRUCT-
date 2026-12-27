// An unstated steel is not mild steel.
//
// The clause gives 0.25 per cent for mild steel and 0.15 (f_cu <= 30) to 0.18
// (f_cu >= 40) for deformed. It has no figure for a steel nobody named, and the
// engine used to answer 0.25 anyway: 40 per cent more steel on every beam of a
// building whose steel was never stated.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/beam/panelled_math.dart';
import 'package:astruct/engine/input/project/project.dart';

void main() {
  test('an unstated steel has no percentage', () {
    expect(beamMinSteelPercent(30, mildSteel: null), isNull);
    expect(beamMinSteelPercent(30, mildSteel: true), 0.25);
    expect(beamMinSteelPercent(30, mildSteel: false), closeTo(0.15, 1e-9));
    expect(beamMinSteelPercent(45, mildSteel: false), closeTo(0.18, 1e-9));
    expect(beamMinSteelPercent(35, mildSteel: false), closeTo(0.165, 1e-9));
  });

  test('a beam with unstated steel gets no percentage floor', () {
    final BeamMinSteel unstated = beamAsMinMm2(
      widthMm: 250,
      effectiveDepthMm: 560,
      depthMm: 600,
      fcu: 30,
      fy: 400,
      asFlexMm2: 300,
    );
    expect(unstated.percent, isNull);
    expect(unstated.percentFloorMm2, 0);
    expect(unstated.governing, 'mu_min b d');
  });

  test('the panelled module no longer keeps its own copy of the clause', () {
    // Same inputs, same numbers: one implementation, reached from both sides.
    final BeamMinSteel app = beamAsMinMm2(
      widthMm: 250,
      effectiveDepthMm: 560,
      depthMm: 600,
      fcu: 30,
      fy: 400,
      asFlexMm2: 300,
      mildSteel: false,
    );
    final PanelledMinSteel panelled = panelledAsMinMm2(
      widthMm: 250,
      effectiveDepthMm: 560,
      depthMm: 600,
      fcu: 30,
      fy: 400,
      asFlexMm2: 300,
      mildSteel: false,
    );
    expect(panelled.mm2, closeTo(app.mm2, 1e-9));
    expect(panelled.percentFloorMm2, closeTo(app.percentFloorMm2, 1e-9));
    expect(panelled.governing, app.governing);
  });

  // The grade defines the steel: ECP 201's grades are 240 mild smooth and 400
  // high-bond deformed, so fy <= 240 is a definition and not a guess. The
  // override exists for the case the grade cannot express.
  test('the project holds a steel type only when someone stated one', () {
    final Project none = Project(name: 'x');
    expect(none.maybeBool('beam', 'mildSteel'), isNull);

    final Project stated = Project(name: 'x')
      ..modules['beam'] = <String, dynamic>{'mildSteel': false};
    expect(stated.maybeBool('beam', 'mildSteel'), isFalse);

    final Project stored = Project(name: 'x')
      ..modules['beam'] = <String, dynamic>{'mildSteel': 'true'};
    expect(stored.maybeBool('beam', 'mildSteel'), isTrue);
  });
}
