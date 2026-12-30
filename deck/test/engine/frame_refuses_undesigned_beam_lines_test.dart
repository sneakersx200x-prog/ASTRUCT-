// A frame with beam lines and no beam design is not the building.
//
// The builder dropped every line whose design came back null and solved the
// columns alone: twelve columns, no beam, and a balance failure in x of
// 682.500 against 480.000 that named nothing. The refusal now names the lines.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';

void main() {
  test('a beam line with no design stops the frame and is named', () {
    final BuildingModel model = BuildingModel.forTests(
      xSpans: const <double>[4, 4, 4],
      ySpans: const <double>[4, 4],
      floors: 1,
      storeyHeightM: 3.2,
      columnSideM: 0.4,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
    );
    expect(
      () => frame3ForModel(model, fcuMpa: 30, baseMomentDesigned: false),
      throwsA(
        isA<StateError>().having(
          (StateError e) => e.message,
          'message',
          allOf(contains('not designed'), contains('X1')),
        ),
      ),
    );
  });
}
