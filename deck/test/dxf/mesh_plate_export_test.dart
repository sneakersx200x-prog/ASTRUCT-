// Writes the two plates this change is about, so the render can be looked at:
// the same slab with the mesh called and with the field left blank.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/slab_dxf.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/slab/slab_top_mesh.dart';
import 'package:astruct/engine/input/project/project.dart';

void main() {
  final out = Directory('/tmp/astruct-dxf/mesh');
  if (!out.existsSync()) out.createSync(recursive: true);

  final panel = designOneWayPanel(
    spanM: 4.0,
    otherSpanM: 8.0,
    wu: 12.5,
    fcu: 30,
    fy: 400,
    thickness: 180,
    cover: 25,
    barDiameter: 12,
    continuity: 1,
  );

  String plate({double? dia, double? spacing}) => SlabDxf.document(
        project: Project(name: 'Mesh plate'),
        inputs: SlabInputs(
          fcu: 30,
          fy: 400,
          cover: 25,
          barDiameter: 12,
          thickness: 180,
          topMesh: SlabTopMeshLine(diameterMm: dia, spacingMm: spacing),
        ),
        panel: panel,
      ).toDxf();

  test('the two plates are written', () {
    final called = File('${out.path}/mesh-called.dxf')
      ..writeAsStringSync(plate(dia: 8, spacing: 150));
    final blank = File('${out.path}/mesh-blank.dxf')
      ..writeAsStringSync(plate());
    expect(called.lengthSync(), greaterThan(0));
    expect(blank.lengthSync(), greaterThan(0));
  });
}
