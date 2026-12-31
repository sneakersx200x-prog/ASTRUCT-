// The declared ductility has one home: the seismic input.
//
// The frame page held its own copy in the widget's state, so the grade the
// engineer declared was gone the moment he left the page, and the seismic
// input's answer - the one the base shear and the detailing read - was never
// asked for. These hold the two ends of the one home: the reader takes the
// grade from the project, and the writer changes that one key and nothing else.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart'
    show DuctilityLevel;
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';

Project _project({SeismicInput? input}) {
  final Project p = Project(name: 'ductility');
  if (input != null) {
    p.setValue(kSeismicModule, kSeismicInputKey, encodeSeismicInput(input));
  }
  return p;
}

void main() {
  test('the grade is read from the seismic input', () {
    expect(
      ductilityOf(_project(input: const SeismicInput(ductility: DuctilityLevel.adequate))),
      DuctilityLevel.adequate,
    );
    // No seismic input at all: no grade declared, and not a default one.
    expect(ductilityOf(_project()), isNull);
    expect(ductilityOf(null), isNull);
  });

  test('writing the grade keeps every other key the input carries', () {
    final Project p = _project(
      input: const SeismicInput(
        place: 'cairo',
        agG: 0.15,
        ductility: DuctilityLevel.adequate,
        storeys: <SeismicStorey>[
          SeismicStorey(heightM: 3.1, deadKN: 900, liveKN: 200),
        ],
      ),
    );
    final String written = seismicInputWithDuctility(p, DuctilityLevel.limited);
    final SeismicInput? back = decodeSeismicInput(written);
    expect(back, isNotNull);
    expect(back!.ductility, DuctilityLevel.limited);
    expect(back.place, 'cairo');
    expect(back.agG, 0.15);
    expect(back.storeys, hasLength(1));
    expect(back.storeys.single.deadKN, 900);
  });

  test('a project with no seismic input takes the grade and nothing else', () {
    final Project p = _project();
    final SeismicInput? back =
        decodeSeismicInput(seismicInputWithDuctility(p, DuctilityLevel.adequate));
    expect(back, isNotNull);
    expect(back!.ductility, DuctilityLevel.adequate);
    // Declared, and the rest not entered: the seismic page still has to ask.
    expect(back.place, isNull);
    expect(back.storeys, isEmpty);
  });

  test('the grade can be taken back, and the row then says not stated', () {
    final Project p = _project(
      input: const SeismicInput(ductility: DuctilityLevel.adequate),
    );
    final String cleared = seismicInputWithDuctility(p, null);
    expect(decodeSeismicInput(cleared)!.ductility, isNull);
  });
}
