// The frame's input as the project reads it.
//
// The page opens on the app's own numbers - 6 m bay, 4 m height, 30 MPa, 420
// steel - and for the page that is right: it is there to design one bay, and the
// engineer types over what does not fit. For anything that reads the frame
// without the page it is a wrong number that looks like a real one: a project
// with f_cu 25 opened a frame at 30, and nothing on the row said where 30 came
// from.
//
// These hold the three answers this reader gives: the project's number when the
// project holds one, the app's suggestion when it does not, and nothing at all
// when nobody has answered.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/portal_frame_engine.dart';
import 'package:astruct/engine/design/frame/portal_frame_input_of.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';

Project _project({double? fcu, double? fy}) {
  final Project p = Project(name: 'frame input');
  if (fcu != null) p.setValue('slab', 'fcu', fcu);
  if (fy != null) p.setValue('slab', 'fy', fy);
  return p;
}

void main() {
  test('the grades and the sections are the project\'s, not the app\'s', () {
    final Project p = _project(fcu: 25, fy: 400);
    final BuildingModel m = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 2,
      storeyHeights: const <double>[3.1, 3.1],
      beamWidthM: 0.3,
      columnSideM: 0.4,
    );
    final FrameInputRead r = portalFrameInputOf(p, model: m);
    expect(r.input, isNotNull);
    expect(r.input!.fcu, 25);
    expect(r.input!.fy, 400);
    expect(r.input!.beamWidthMm, 300);
    expect(r.input!.columnWidthMm, 400);
    expect(r.fromProject, containsAll(<String>['fcu', 'fy', 'beamB', 'colB']));
    expect(r.sourceOf('fcu'), FrameValueSource.project);
  });

  test('a project with no grades has no frame input, and says which', () {
    final FrameInputRead r = portalFrameInputOf(_project(), model: null);
    expect(r.input, isNull);
    expect(r.missing, containsAll(<String>['fcu', 'fy']));
    expect(r.sourceOf('fcu'), FrameValueSource.none);
  });

  test('the bay the project holds three of is a question, not a number', () {
    final Project p = _project(fcu: 30, fy: 420);
    final BuildingModel m = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 2,
      storeyHeights: const <double>[3.1, 3.1],
    );
    final FrameInputRead r = portalFrameInputOf(p, model: m);
    // Three bays, two storeys: the project does not answer "the" span.
    expect(r.ambiguous, containsAll(<String>['span', 'height']));
    expect(r.fromProject, isNot(contains('span')));
    // The suggestion is the app's, and the reader says so rather than picking
    // the first bay of the building.
    expect(r.input!.spanM, 6);
    expect(r.sourceOf('span'), FrameValueSource.app);
  });

  test('one bay and one storey are the project\'s own numbers', () {
    final Project p = _project(fcu: 30, fy: 420);
    final BuildingModel m = BuildingModel.forTests(
      xSpans: const <double>[5],
      ySpans: const <double>[6],
      floors: 1,
      storeyHeights: const <double>[3.4],
    );
    final FrameInputRead r = portalFrameInputOf(p, model: m);
    expect(r.input!.spanM, 5);
    expect(r.input!.heightM, 3.4);
    expect(r.ambiguous, isEmpty);
    expect(r.sourceOf('span'), FrameValueSource.project);
  });

  test('the two the clause asks are not answered by anyone', () {
    final FrameInputRead r =
        portalFrameInputOf(_project(fcu: 30, fy: 420), model: null);
    // 6-8-2-3-2's stirrup spacing and 6-8-2-1 (أ)'s axis offset: "asked, never
    // assumed zero, because a zero offset passes the check".
    expect(r.input!.columnStirrupSpacingMm, isNull);
    expect(r.input!.beamAxisOffsetMm, isNull);
    expect(r.missing, containsAll(<String>['stirrupSpacing', 'axisOffset']));
    expect(r.sourceOf('axisOffset'), FrameValueSource.none);
  });

  test('nothing is written to the project: the suggestion waits', () {
    final Project p = _project(fcu: 25, fy: 400);
    portalFrameInputOf(p, model: null);
    // The app's suggestions stay out of the file until the engineer accepts
    // one: a number the engine suggested is not the engineer's number.
    expect(p.maybeNumber('portalFrame', 'span'), isNull);
    expect(p.maybeNumber('portalFrame', 'dead'), isNull);
    expect(p.maybeNumber('slab', 'fcu'), 25);
  });
}
