// Writes the Arabic ribbed set to a file, so the sheet can be looked at as a
// sheet and not only as a list of rows.
//
//   flutter test test/report/ribbed_arabic_pdf_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/report/report_set.dart';

Project _project() {
  final Project p = Project(name: 'مبنى سكني نموذجي');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 420);
  p.setValue('cover', 'slab', 25);
  p.setValue('slab', 'barDia', 12);
  p.setValue('slab', 'thickness', 300);
  p.setValue('slab', 'ribSpacingMm', 500);
  p.setValue('slab', 'ribWidthMm', 120);
  p.setValue('slab', 'toppingMm', 60);
  p.setValue('slab', 'ribDepthMm', 300);
  p.setValue('slab', 'toppingBarMm', 10);
  p.setValue('slab', 'type', 1);
  return p;
}

BuildingModel _model(Project p) => BuildingModel.forTests(
      xSpans: const <double>[5],
      ySpans: const <double>[6],
      floors: 5,
      slabThicknessM: 0.30,
      loads: const LoadModel(
        slabThicknessM: 0.30,
        concreteKnm3: 25,
        sdlKnm2: 7.0,
        liveKnm2: 4.0,
        deadFactor: 1.4,
        liveFactor: 1.6,
        wallKnm2: 0,
        wallHeightM: 0,
      ),
      inputs: ProjectInputs(project: p),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the Arabic ribbed set, written to a file', () async {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final List<int> bytes = await ReportSet.build(
      project: p,
      lang: 'ar',
      model: m,
    );
    File('/downloads/ribbed-ar.pdf').writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('WROTE /downloads/ribbed-ar.pdf ${bytes.length} bytes');
  });
}
