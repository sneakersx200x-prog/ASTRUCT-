// A flag that was never answered is a question, not a «no».
//
// These four flags decide numbers and permissions: the Safaga floor raises a_g,
// the Mediterranean coast adds a spectrum to compare against, a flat slab turns
// on a refusal, and the fixed-elements flag moves the drift limit. Read as
// false when unset, each one answers for the engineer and the run comes back
// green on an answer nobody gave.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';

SeismicInput _input({bool? safaga, bool? coast, bool? flatSlab, bool? driftFixed}) => SeismicInput(
      place: 'Cairo',
      spectralType: SpectralType.type1,
      soil: SoilClass.c,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      ductility: DuctilityLevel.adequate,
      southOfSafagaWithin40Km: safaga,
      nearMediterraneanCoast: coast,
      flatSlabInSystem: flatSlab,
      driftLimitFixedElements: driftFixed,
      periodSource: PeriodSource.codeFormula,
      storeys: <SeismicStorey>[SeismicStorey(heightM: 3.0, deadKN: 1000, liveKN: 200)],
      regularInPlan: true,
      regularInElevation: true,
    );

void main() {
  test('a project that never answered the four flags is not computed', () {
    final SeismicReport r = SeismicActions.run(_input());
    expect(r.status, isNot(SeismicStatus.computed),
        reason: 'silence must not come back as a computed design');
    final String gates = r.gates.map((SeismicGate g) => '${g.clause} ${g.printed}').join(' | ');
    expect(gates.contains('8-4-2-1-4'), isTrue, reason: gates);
    expect(gates.contains('8-4-2-1'), isTrue, reason: gates);
    expect(gates.contains('6-8-2-3'), isTrue, reason: gates);
    expect(gates.contains('8-8-3-2'), isTrue, reason: gates);

    // The engine carries keys, not sentences: the screen prints the dictionary
    // text, and a gate with no key is a sentence in one language.
    final Set<String> keys = r.gates.map((SeismicGate g) => g.key).where((String k) => k.isNotEmpty).toSet();
    expect(keys, contains('seismic.need.safaga'));
    expect(keys, contains('seismic.need.coast'));
    expect(keys, contains('seismic.need.flatSlab'));
    expect(keys, contains('seismic.need.driftFixed'));

  });

  test('answering them lets the run compute', () {
    final SeismicReport r = SeismicActions.run(
      _input(safaga: false, coast: false, flatSlab: false, driftFixed: false),
    );
    expect(r.status, isNot(SeismicStatus.refused));
  });

  test('a project saved without the flags decodes them as null, not false', () {
    final String json = encodeSeismicInput(_input(
      safaga: null,
      coast: null,
      flatSlab: null,
      driftFixed: null,
    ));
    final SeismicInput back = decodeSeismicInput(json)!;
    expect(back.southOfSafagaWithin40Km, isNull);
    expect(back.nearMediterraneanCoast, isNull);
    expect(back.flatSlabInSystem, isNull);
    expect(back.driftLimitFixedElements, isNull);
  });

  test('the three older gates carry keys too', () {
    // An input with nothing entered at all: soil, spectrum and importance are
    // the three that used to build an Arabic sentence inside the engine.
    const SeismicInput empty = SeismicInput(
      periodSource: PeriodSource.codeFormula,
      regularInPlan: true,
      regularInElevation: true,
    );
    final SeismicReport r = SeismicActions.run(empty);
    final Set<String> keys =
        r.gates.map((SeismicGate g) => g.key).where((String k) => k.isNotEmpty).toSet();
    expect(keys, contains('seismic.need.soil'));
    expect(keys, contains('seismic.need.spectrum'));
    expect(keys, contains('seismic.need.importance'));
  });
}
