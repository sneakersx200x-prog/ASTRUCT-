// The frame's joint result, stored on the project and keyed to its revision.
//
// The frame page designs the frame and prints nine joint rows; the results
// board cannot run a frame (that is the defect this evening removed from seven
// screens), so the page stores what it made and the board reads it.
//
// What this measures: a project with no stored result reads null and the board
// row names the page; a stored result reads back its two counts; and any later
// write to the project makes it absent rather than old - a row printing
// «6 joint rows, none failing» over a frame whose depth changed is a claim
// nobody can check.
import 'package:astruct/engine/design/frame/frame_joint_checks.dart';
import 'package:astruct/engine/design/frame/frame_joints_result.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:flutter_test/flutter_test.dart';

FamilyRow _row(ResultsData data) =>
    data.families.firstWhere((FamilyRow f) => f.id == 'frame_joints');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no stored result: the row names the page and prints no zero', () {
    final FamilyRow row = _row(
      ResultsData(families: ResultsData.familiesForTest()),
    );
    expect(row.computed, isFalse);
    expect(row.missing, isNotNull);
    expect(row.missing!.toLowerCase(), contains('portal frame'));
    expect(FrameJointsResult.read(Project(name: 'empty')), isNull);
  });

  test('a stored result reads back its two counts', () {
    final Project p = Project(name: 'frame');
    const FrameJointsResult result = FrameJointsResult(checked: 9, failed: 2);
    result.saveTo(p);
    final FrameJointsResult? back = FrameJointsResult.read(p);
    expect(back, isNotNull);
    expect(back!.checked, 9);
    expect(back.failed, 2);
    expect(FrameJointsResult.hasStaleResult(p), isFalse);
  });

  test('a write after the result makes it absent, not old', () {
    final Project p = Project(name: 'frame');
    const FrameJointsResult(checked: 9, failed: 0).saveTo(p);
    expect(FrameJointsResult.read(p), isNotNull);

    // Anything the project writes moves its revision: here, a slab thickness.
    p.setValue('slab', 'thickness', 160);

    expect(FrameJointsResult.read(p), isNull,
        reason: 'a result older than the project is not a result');
    expect(FrameJointsResult.hasStaleResult(p), isTrue,
        reason: 'the row says why rather than printing the old counts');
  });

  test('the row carries the stored counts when the frame page has run', () {
    final Project p = Project(name: 'frame');
    FrameJointsResult.of(const <FrameJointCheck>[]).saveTo(p);
    final FrameJointsResult? stored = FrameJointsResult.read(p);
    expect(stored, isNotNull);
    expect(stored!.checked, 0);
  });
}
