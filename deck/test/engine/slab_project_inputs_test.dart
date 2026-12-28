// The plate has to come back out of the project, not out of the widget that
// drew it. These hold the engine half: nine numbers in the project rebuild the
// same plate, and a project that is missing one says which one instead of
// designing on a stand-in span.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/slab_dxf.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/slab/slab_project_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';

Project _p(Map<String, dynamic> slab) => Project(
      name: 'plate',
      modules: <String, Map<String, dynamic>>{'slab': slab},
    );

const Map<String, dynamic> _all = <String, dynamic>{
  'fcu': 30.0,
  'fy': 400.0,
  'cover': 25.0,
  'barDia': 12.0,
  'thickness': 180.0,
  'spanM': 4.0,
  'otherSpanM': 8.0,
  'wu': 12.5,
  'continuity': 1.0,
  'topMeshDia': 8.0,
  'topMeshSpacing': 150.0,
};

void main() {
  test('a project holding the nine numbers rebuilds the plate it printed', () {
    final SlabProjectRead read = slabFromProject(_p(_all));
    expect(read.missing, isEmpty);
    expect(read.panel, isNotNull);

    final String fromProject = SlabDxf.document(
      project: _p(_all),
      inputs: read.inputs!,
      panel: read.panel!,
    ).toDxf();

    // The same plate, drawn from the numbers typed straight into the engine:
    // if the two differ, the project is not holding what the plate used.
    final PanelResult typed = designOneWayPanel(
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
    final String fromTyped = SlabDxf.document(
      project: _p(_all),
      inputs: SlabInputs(
        fcu: 30,
        fy: 400,
        cover: 25,
        barDiameter: 12,
        thickness: 180,
        topMesh: read.inputs!.topMesh,
      ),
      panel: typed,
    ).toDxf();

    expect(fromProject, fromTyped);
    expect(fromProject, contains('TOP MESH Ø8 @ 150 c/c'));
  });

  test('a project without the four says so by name, and no panel is invented', () {
    final SlabProjectRead read = slabFromProject(_p(<String, dynamic>{
      'fcu': 30.0,
      'fy': 400.0,
      'cover': 25.0,
      'barDia': 12.0,
      'thickness': 180.0,
    }));
    expect(read.panel, isNull);
    expect(read.inputs, isNotNull, reason: 'the section still reads');
    expect(read.missing, contains('Span L'));
    expect(read.missing, contains('Other span'));
    expect(read.missing, contains('Design load wu'));
    expect(read.missing, contains('End continuity'));
  });

  test('a continuity that is not an end condition is named, not rounded into one',
      () {
    final SlabProjectRead read =
        slabFromProject(_p(<String, dynamic>{..._all, 'continuity': 5.0}));
    expect(read.panel, isNull);
    expect(read.missing, contains('End continuity (0, 1 or 2)'));
  });

  test('a cleared number is absent, not zero', () {
    final Map<String, dynamic> slab = <String, dynamic>{..._all}
      ..remove('topMeshSpacing')
      ..remove('wu');
    final SlabProjectRead read = slabFromProject(_p(slab));
    expect(read.inputs!.topMesh!.label, '—');
    expect(read.panel, isNull);
    expect(read.missing, contains('Design load wu'));
  });

  test('a project with nothing in it names the section numbers too', () {
    final SlabProjectRead read = slabFromProject(Project(name: 'empty'));
    expect(read.inputs, isNull);
    expect(read.missing, contains('Concrete fcu'));
    expect(read.missing, contains('Thickness t'));
  });
}
