// The stair bay's wire, walked the way the app walks it.
//
// BuildingModel has carried stairI/stairJ for a while, and stairBayM reads
// them. Nothing wrote them and AppState.model did not read them, so a project
// that marked a bay opened with none - and the stair, which is now measured
// from that bay, counted nothing. A field that is written and never read and a
// field that is read and never written look the same from the outside: the
// number is missing and the screen does not say why.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';

Project _project({int? stairI, int? stairJ}) {
  final Project p = Project(name: 'Villa');
  p.setValue('model', 'floors', 5);
  p.setValue('model', 'xSpans', <double>[4, 4]);
  p.setValue('model', 'ySpans', <double>[5]);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.4);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.15);
  if (stairI != null) p.setValue('model', 'stairI', stairI);
  if (stairJ != null) p.setValue('model', 'stairJ', stairJ);
  return p;
}

void main() {
  test('the bay the project marks reaches the model AppState builds', () {
    final AppState app = AppState();
    addTearDown(app.dispose);
    app.openProject(_project(stairI: 1, stairJ: 0));
    expect(app.model, isNotNull);
    expect(app.model!.stairI, 1);
    expect(app.model!.stairJ, 0);
    expect(app.model!.hasStair, isTrue);
    // The bay is the second column of the grid: 4 m wide, 5 m deep.
    final bay = app.model!.stairBayM;
    expect(bay, isNotNull);
    expect(bay!.$1, closeTo(4.0, 1e-9));
    expect(bay.$3, closeTo(8.0, 1e-9));
  });

  test('a project that marks no bay says null, not zero', () {
    final AppState app = AppState();
    addTearDown(app.dispose);
    app.openProject(_project());
    expect(app.model, isNotNull);
    expect(app.model!.stairI, isNull);
    expect(app.model!.stairJ, isNull);
    expect(app.model!.hasStair, isFalse);
    expect(app.model!.stairBayM, isNull);
  });
}
