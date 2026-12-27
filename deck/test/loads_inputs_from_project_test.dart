// The seven loads the project holds, and the keys it names when they are not
// there.
//
// The project is the one place a load is entered; the engine reads it and
// nothing fills a gap. A key that is absent is named as a key, not as an
// English sentence, because the screen that prints it translates.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';

Project _project({Set<String> omit = const <String>{}}) {
  final p = Project(name: 'loads');
  const Map<String, double> all = <String, double>{
    'gConc': 25,
    'finishes': 1.5,
    'plaster': 0.5,
    'partitions': 1.0,
    'extra': 0.5,
    'roofFinishes': 2.0,
    'live': 2.0,
    'roofLive': 1.5,
  };
  all.forEach((k, v) {
    if (omit.contains(k)) return;
    p.setValue('loads', k, v);
  });
  return p;
}

void main() {
  test('the seven entered give the inputs the engine takes', () {
    final r = loadsInputsFromProject(_project(), slabThicknessMm: 140);
    expect(r.missing, isEmpty);
    final i = r.inputs!;
    expect(i.gConc, 25);
    expect(i.tSlab, 140);
    expect(i.finishes, 1.5);
    expect(i.live, 2.0);
    expect(i.complete, isTrue);
  });

  test('a missing load is named by its key, not filled', () {
    final r = loadsInputsFromProject(_project(omit: <String>{'live'}),
        slabThicknessMm: 140);
    expect(r.inputs, isNull);
    expect(r.missing, <String>['loads.live']);
  });

  test('every missing key is named, in the order the fields are read', () {
    final r = loadsInputsFromProject(
      _project(omit: <String>{'gConc', 'plaster', 'roofLive'}),
      slabThicknessMm: 140,
    );
    expect(r.inputs, isNull);
    expect(r.missing, <String>['loads.gConc', 'loads.plaster', 'loads.roofLive']);
  });

  test('a slab thickness the model does not hold is named too', () {
    final r = loadsInputsFromProject(_project(), slabThicknessMm: 0);
    expect(r.inputs, isNull);
    expect(r.missing, <String>['model.slabThickness']);
  });

  // Zero is a value the engineer may enter: a floor that carries nothing. It
  // is not the same statement as not having said, and it must not be refused.
  test('a live load of zero is entered, not missing', () {
    final p = _project();
    p.setValue('loads', 'live', 0);
    final r = loadsInputsFromProject(p, slabThicknessMm: 140);
    expect(r.missing, isEmpty);
    expect(r.inputs!.live, 0);
  });
}
