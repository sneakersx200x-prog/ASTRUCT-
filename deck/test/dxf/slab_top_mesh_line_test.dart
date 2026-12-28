// بند ٩'s top mesh on the plate: a line the engineer calls, printed where he
// reads it.
//
// The line was a constant inside the drawing code before this: the plate said
// what the code said, and the engineer's mesh never reached it. Now the two
// numbers are a field on the slab screen, they travel on SlabInputs, and the
// plate prints them - or a dash when nobody called one, which is not the same
// statement as zero.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/slab_dxf.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/slab/slab_top_mesh.dart';
import 'package:astruct/engine/input/project/project.dart';

PanelResult _panel(double thickness) => designOneWayPanel(
  spanM: 4.0,
  otherSpanM: 8.0,
  wu: 12.5,
  fcu: 30,
  fy: 400,
  thickness: thickness,
  cover: 25,
  barDiameter: 12,
  continuity: 1,
);

String _plate({double? dia, double? spacing, double thickness = 180}) =>
    SlabDxf.document(
      project: Project(name: 'Mesh plate'),
      inputs: SlabInputs(
        fcu: 30,
        fy: 400,
        cover: 25,
        barDiameter: 12,
        thickness: thickness,
        topMesh: SlabTopMeshLine(diameterMm: dia, spacingMm: spacing),
      ),
      panel: _panel(thickness),
    ).toDxf();

void main() {
  test('changing the mesh value changes the line the plate prints', () {
    final String loose = _plate(dia: 8, spacing: 250);
    final String tight = _plate(dia: 8, spacing: 150);

    expect(loose.contains('TOP MESH Ø8 @ 250 c/c'), isTrue);
    expect(tight.contains('TOP MESH Ø8 @ 150 c/c'), isTrue);
    // The two plates are not the same drawing.
    expect(loose, isNot(tight));

    // A different bar, a different line.
    final String thick = _plate(dia: 10, spacing: 200);
    expect(thick.contains('TOP MESH Ø10 @ 200 c/c'), isTrue);
    expect(thick.contains('Ø8 @'), isFalse);
  });

  test('a blank mesh prints a dash, not a zero', () {
    final String blank = _plate();
    expect(blank.contains('TOP MESH —'), isTrue);
    // No zero anywhere on that line: "0" would say the slab has a mesh of zero.
    expect(blank.contains('TOP MESH 0'), isFalse);
    expect(blank.contains('@ 0'), isFalse);

    // A half-called line - a diameter and no spacing - is blank too, not a
    // bar line of Ø8 @ 0.
    final String half = _plate(dia: 8);
    expect(half.contains('TOP MESH —'), isTrue);
    expect(half.contains('@ 0'), isFalse);
  });

  test('the line type carries the area the verdict is judged on', () {
    const SlabTopMeshLine called = SlabTopMeshLine(diameterMm: 8, spacingMm: 150);
    expect(called.called, isTrue);
    expect(called.providedMm2PerM, closeTo(335.1, 0.1));
    expect(called.label, 'Ø8 @ 150 c/c');

    const SlabTopMeshLine none = SlabTopMeshLine();
    expect(none.called, isFalse);
    expect(none.providedMm2PerM, isNull);
    expect(none.label, '—');
  });
}
