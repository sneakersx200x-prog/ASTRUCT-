// The ribbed panel's sheet, in Arabic, row by row: no row may still print an
// English sentence.
//
// A sheet handed to a consultant is one document in one language. A row whose
// Arabic is missing does not print empty - docTr falls back to the English - so
// the sheet looks finished and reads half-translated. This test walks every row
// the Arabic sheet builds and names the ones that are still English, so the list
// is the work, not a surprise in the PDF.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_ribbed_for_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/report_doc.dart';
import 'package:astruct/report/ribbed_slab_report.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project() {
  final Project p = Project(name: 'بلاطة مفرغة');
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
      floors: 1,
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

/// A Latin word of four letters or more. Units, clause numbers and the app's own
/// name are not language, and they are the ones the sheet is allowed to print.
final RegExp _latinWord = RegExp(r'[A-Za-z]{4,}');

void main() {
  test('every row of the Arabic ribbed sheet is Arabic', () {
    final Project p = _project();
    final BuildingModel m = _model(p);
    final RibbedPanels panels = ribbedPanelsForModel(m);
    expect(panels.panels, isNotEmpty);
    final RibbedSlabReport report = RibbedSlabReport(
      lang: DocLang.arabic,
      project: p,
      panel: panels.panels.first,
    );
    final List<String> english = <String>[];
    for (final ReportSection s in report.sections) {
      for (final ReportRow r in s.rows) {
        for (final String field in <String>[r.label, r.source, r.tag]) {
          if (_latinWord.hasMatch(field)) {
            english.add('${r.label} | $field');
          }
        }
      }
    }
    // ignore: avoid_print
    print('ARABIC SHEET rows still English: ${english.length}');
    for (final String e in english) {
      // ignore: avoid_print
      print('  $e');
    }
    expect(english, isEmpty,
        reason: 'a row of the Arabic sheet still prints English');
  });
}
