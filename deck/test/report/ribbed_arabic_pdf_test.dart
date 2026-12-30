// Writes the Arabic ribbed set to a file, so the sheet can be looked at as a
// sheet and not only as a list of rows.
//
//   flutter test test/report/ribbed_arabic_pdf_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/out.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project() {
  final Project p = Project(name: 'مبنى سكني نموذجي');
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 420);
  p.put(StorageKey.coverSlab, 25);
  p.put(StorageKey.slabBarDia, 12);
  p.put(StorageKey.slabThickness, 300);
  p.put(StorageKey.slabRibSpacingMm, 500);
  p.put(StorageKey.slabRibWidthMm, 120);
  p.put(StorageKey.slabToppingMm, 60);
  p.put(StorageKey.slabRibDepthMm, 300);
  p.put(StorageKey.slabToppingBarMm, 10);
  p.put(StorageKey.slabType, 1);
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
    // A temp folder, not /downloads: a test that writes where the user keeps
    // their downloads is a test that only passes on a machine where somebody
    // made that folder by hand, and the gate never does.
    final Directory out = Directory.systemTemp.createTempSync('ribbed-ar');
    final File file = File('${out.path}/ribbed-ar.pdf');
    file.writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('WROTE ${file.path} ${bytes.length} bytes');
  });
}
