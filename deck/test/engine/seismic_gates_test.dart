// The gate register and the run are one list, held together from both sides.
//
// The page prints every gate in `seismic_gates.dart`; the run stops on the gate
// whose key it names. If a site is added with a key nobody registered, the run
// throws when it fires (loud, and the page never shows the row); if a row is
// registered and no site asks it, the page prints a question the engine does
// not ask, in a state it can never leave. Both are caught here, and the
// witnesses below pin the register's order to the run's.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_gates.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';

/// A building that clears every gate: three storeys, a moment frame of limited
/// ductility, a period from (B-1), and a drift at each storey so θ exists.
const SeismicInput _complete = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  periodSource: PeriodSource.codeFormula,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

String _firedKey(SeismicInput i) {
  final SeismicReport r = SeismicActions.run(i);
  return r.gates.isEmpty ? '' : r.gates.first.key;
}

void main() {
  test('the complete building stops on no gate', () {
    expect(_firedKey(_complete), '',
        reason: 'a building that answers every question must reach the numbers');
  });

  test('every key the run can name is a row in the register', () {
    final String source =
        File('lib/engine/design/seismic/seismic_engine.dart').readAsStringSync();
    final RegExp key = RegExp(r"(?:seismicGate|need)\('([A-Za-z]+)'");
    final Set<String> used = <String>{
      for (final RegExpMatch m in key.allMatches(source)) m.group(1)!,
    };
    final Set<String> registered = <String>{
      for (final SeismicGateSpec s in seismicGateRegister) s.key,
    };
    expect(used.difference(registered), isEmpty,
        reason: 'the run names a gate the register has no row for, so the page '
            'cannot print it and the run throws when it fires');
    expect(registered.difference(used), isEmpty,
        reason: 'the register prints a gate no site asks, in a state it can '
            'never leave');
  });

  test('every missing-input gate is a question, not the code refusing', () {
    // The twelve input gates lost this flag once, when the register was
    // regenerated: a missing soil class was drawn as the code refusing the
    // building, and a reader would go and change a building that was fine. The
    // keys are named here one by one, because a count would pass on the twelve
    // wrong ones.
    const List<String> inputs = <String>[
      'soil',
      'spectralType',
      'importance',
      'system',
      'ductility',
      'use',
      'storeys',
      'storeyRowsGap',
      'regularInPlan',
      'regularInElevation',
      'analysisPeriod',
      'massRatio',
    ];
    for (final String key in inputs) {
      final SeismicGateSpec? spec = seismicGateSpecOf(key);
      expect(spec, isNotNull, reason: '$key is not in the register');
      expect(spec!.inputGate, isTrue,
          reason: '$key is an input gate and does not say so');
      expect(spec.codeRefusal, isFalse,
          reason: '$key is drawn as the code refusing the building, and it is '
              'only a question nobody has answered');
    }
  });

  test('the register has no two rows with one key', () {
    final Set<String> seen = <String>{};
    final List<String> twice = <String>[];
    for (final SeismicGateSpec s in seismicGateRegister) {
      if (!seen.add(s.key)) twice.add(s.key);
    }
    expect(twice, isEmpty, reason: 'a key names one gate: $twice');
  });

  test('each gate the run can stop on is the row it names', () {
    // The witnesses are built from the complete building by removing one
    // answer, so the gate that fires is the one that answer belongs to.
    final Map<String, SeismicInput> witnesses = <String, SeismicInput>{
      'soil': const SeismicInput(
        place: 'القاهرة',
        spectralType: SpectralType.type1,
        importance: ImportanceGroup.ii,
        use: BuildingUse.residential,
        system: StructuralSystem.momentFrames,
        ductility: DuctilityLevel.limited,
        regularInPlan: true,
        regularInElevation: true,
      ),
      'regularityMethod': const SeismicInput(
        place: 'القاهرة',
        spectralType: SpectralType.type1,
        soil: SoilClass.c,
        importance: ImportanceGroup.ii,
        use: BuildingUse.residential,
        system: StructuralSystem.momentFrames,
        ductility: DuctilityLevel.limited,
        storeys: <SeismicStorey>[
          SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400),
        ],
        regularInPlan: false,
        regularInElevation: true,
      ),
      'baseIsolated': const SeismicInput(
        baseIsolated: true,
        soil: SoilClass.c,
        spectralType: SpectralType.type1,
        importance: ImportanceGroup.ii,
        use: BuildingUse.residential,
        system: StructuralSystem.momentFrames,
        ductility: DuctilityLevel.limited,
        regularInPlan: true,
        regularInElevation: true,
      ),
      'flatSlab': const SeismicInput(
        place: 'القاهرة',
        spectralType: SpectralType.type1,
        soil: SoilClass.c,
        importance: ImportanceGroup.ii,
        use: BuildingUse.residential,
        system: StructuralSystem.momentFrames,
        ductility: DuctilityLevel.adequate,
        flatSlabInSystem: true,
        storeys: <SeismicStorey>[
          SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400),
        ],
        regularInPlan: true,
        regularInElevation: true,
      ),
      'thetaMissing': const SeismicInput(
        place: 'القاهرة',
        spectralType: SpectralType.type1,
        soil: SoilClass.c,
        importance: ImportanceGroup.ii,
        use: BuildingUse.residential,
        system: StructuralSystem.momentFrames,
        ductility: DuctilityLevel.limited,
        storeys: <SeismicStorey>[
          SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400),
        ],
        regularInPlan: true,
        regularInElevation: true,
      ),
    };
    for (final MapEntry<String, SeismicInput> e in witnesses.entries) {
      final SeismicReport r = SeismicActions.run(e.value);
      expect(r.gates, isNotEmpty, reason: '${e.key}: the run computed a number '
          'where the witness has no answer');
      expect(r.gates.first.key, e.key,
          reason: 'the run stopped on ${r.gates.first.key} where the witness '
              'asked ${e.key}');
      // The gate the run hands back is the register's row, not a copy of it.
      final SeismicGateSpec spec = seismicGateSpecOf(e.key)!;
      expect(r.gates.first.clause, spec.clause);
      expect(r.gates.first.page, spec.page);
      expect(r.gates.first.printed, spec.printed);
      expect(r.gates.first.codeRefusal, spec.codeRefusal);
    }
  });

  test('a key that names nothing throws instead of printing a bare row', () {
    expect(() => seismicGate('noSuchGate'), throwsStateError);
  });
}
