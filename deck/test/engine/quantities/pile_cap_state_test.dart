// A building with no pile cap is not a building with an unmeasured pile cap.
//
// The bill printed «مش محسوب» on a building whose foundation is spread
// footings. A reader goes looking for a number that was never meant to exist,
// which is worse than a number that is wrong: a wrong number shows up in the
// comparison, a missing member shows up on site.
//
// So the state has two names, and the caller says which one is true. A caller
// that says nothing keeps the safe reading - a cap nobody designed.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/design/quantities/quantity_reasons.dart';
import '../../fixtures/cover_fixture.dart';

BuildingModel _model() => BuildingModel.forTests(
  xSpans: const <double>[4],
  ySpans: const <double>[5],
  floors: 2,
  slabThicknessM: 0.15,
  columnSideM: 0.4,
  beamWidthM: 0.25,
);

ConcreteQuantities _quantities({bool? pileCapInProject}) =>
    ConcreteQuantities.of(
      model: _model(),
      columns: ColumnsDesign(const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, ), const <ColumnLocation>[]),
      footings: FootingsDesign(
        const FootingsConfig(),
        const <FootingInput>[],
      ),
      pileCapInProject: pileCapInProject,
    );

void main() {
  test('a project with no cap in it says so, and says what the foundation is',
      () {
    final part = _quantities(pileCapInProject: false).byId('pile_cap')!;
    expect(part.volumeM3, isNull, reason: 'no cap is not a cap of zero');
    expect(part.missingId, 'pile_cap.not_in_building');
    expect(part.missing, quantityReasonById(part.missingId)!.text);
    expect(part.missing, contains('no pile cap'));
  });

  test('a project that has a cap page and no cap says it is not set', () {
    final part = _quantities(pileCapInProject: true).byId('pile_cap')!;
    expect(part.missingId, 'pile_cap.not_set');
    expect(part.missing, quantityReasonById('pile_cap.not_set')!.text);
  });

  test('a caller that does not say keeps the safe reading', () {
    final part = _quantities().byId('pile_cap')!;
    expect(part.missingId, 'pile_cap.not_set',
        reason: 'not knowing is not evidence that the building has no cap');
  });

  test('the two states are two sentences', () {
    final a = quantityReasonById('pile_cap.not_set')!.text;
    final b = quantityReasonById('pile_cap.not_in_building')!.text;
    expect(a, isNot(b));
  });
}
