// A building with no loads is a building with no loads.
//
// `BuildingModel` used to fill what it was not given with `LoadModel.reference()`
// - a real building with a real factored load, 12.853 kN/m2, his sheet's own
// figure. A model built without loads therefore designed every element on
// another building's loads and said nothing. `app_state` stopped substituting
// the reference building; this was the same substitution one layer below it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

BuildingModel _model({LoadModel? loads}) => BuildingModel(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 5,
  loads: loads,
);

void main() {
  test('no loads means no design load, not the reference building', () {
    final BuildingModel m = _model();
    expect(m.loads.factoredKnm2, isNull,
        reason: 'the reference building\'s 12.853 kN/m2 is another building');
    expect(m.designLoadKnm2, isNull);
  });

  test('and the model says which load it is missing', () {
    final BuildingModel m = _model();
    expect(m.designLoadMissing, isNotNull);
    expect(m.designLoadMissing, contains('live load'));
  });

  test('loads handed in are the loads it designs on', () {
    final BuildingModel m = _model(
      loads: LoadModel(
        slabThicknessM: 0.14,
        concreteKnm3: 25,
        sdlKnm2: 2,
        liveKnm2: 2,
        deadFactor: 1.4,
        liveFactor: 1.6,
        wallKnm2: 0,
        wallHeightM: 0,
      ),
    );
    expect(m.loads.factoredKnm2, isNotNull);
    expect(m.designLoadMissing, isNull);
  });
}
