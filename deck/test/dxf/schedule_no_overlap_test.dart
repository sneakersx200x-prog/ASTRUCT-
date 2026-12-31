import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/plate_build.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';

// A schedule row is read as one line: mark, bar, cut, count. Two of those
// words in the same place is not a number with a wrong font, it is a row a man
// cannot cut from - `Ø16@165` printed over `2734` reads `Ø16@1652734`, and the
// row was counted as if it were fine.
//
// So the guard does not ask "is there a number in the row". It measures the box
// each word occupies and asks whether any two of them are on top of each other.
// The width comes from the font file's own metrics, not from the constant the
// sheet reserves room with: a guard that measures with the same rule as the
// thing it guards cannot catch that rule being wrong.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const config = FootingsConfig(
    qAllow: 250,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.4,
    soilDensity: 18,
    concreteDensity: 25,
  );

  /// The width of [s] on the paper, in the drawing's own units, from the font
  /// the plate is drawn in.
  double boxWidth(DxfText t, PdfFont font) {
    final metrics = font.stringMetrics(t.text);
    // The advance comes back in ems; the renderer sets the word in a line box
    // 1.32 times the height the sheet gives it, so that is the size the em is
    // multiplied by.
    return metrics.advanceWidth * t.heightMm * 1.32;
  }

  List<(String, String)> overlaps(List<DxfText> words, PdfFont font) {
    final out = <(String, String)>[];
    for (var i = 0; i < words.length; i++) {
      for (var j = i + 1; j < words.length; j++) {
        final a = words[i];
        final b = words[j];
        if ((a.at.y - b.at.y).abs() > 0.5) continue;
        final aw = boxWidth(a, font);
        final bw = boxWidth(b, font);
        final overlap = (a.at.x < b.at.x + bw && b.at.x < a.at.x + aw)
            ? (a.at.x < b.at.x ? a.at.x + aw - b.at.x : b.at.x + bw - a.at.x)
            : 0.0;
        if (overlap > 0.5) out.add((a.text, b.text));
      }
    }
    return out;
  }

  /// The face the plate is drawn in, as the PDF writer builds it: its own
  /// metrics, not a constant.
  Future<PdfFont> face() async {
    final fonts = await ReportFonts.load();
    return (fonts.latin as pw.TtfFont).buildFont(pw.Document().document);
  }

  test('no two words on one schedule line are on top of each other', () async {
    final font = await face();
    final Project p = Project(name: 'schedule guard');
    p.setValue('model', 'columnBraceX', 2);
    p.setValue('model', 'columnBraceY', 2);
    // The cover the column is designed with, Table 4-13 read through the
    // project's exposure section. 25 mm is the value the reference building
    // states (`reference_project.dart`: `cover/column` 25), and it is the cover
    // this fixture's own slab module is poured at. Absent, the design refuses
    // with «the concrete cover» - correctly: the cover is an input, not the
    // app's to choose - and the plan came back with no pad for a reason nobody
    // read.
    p.setValue('cover', 'column', 25);
    // And the exposure section the cover table is read through, Table 4-11:
    // section 2, unprotected tension faces, which is the section the reference
    // building states (`reference_project.dart`: `cover/crackSection` second)
    // for a building in the open air. Without it the design refuses again, and
    // this time with «the exposure section».
    p.setValue('cover', 'crackSection', 'second');
    final m = BuildingModel.forTests(
      xSpans: const [5, 5, 5],
      ySpans: const [6, 6],
      floors: 5,
      inputs: ProjectInputs(project: p),
    );
    final design = footingsForModel(
      m,
      lateralCases: const [],
      config: config,
      columnsConfig: columnsConfigOf(
      model: m,
      project: m.inputs?.project,
      fcu: config.fcu,
      fy: config.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );
    final plate = foundationPlanPlate(
      model: m,
      design: design,
      config: config,
      project: 'schedule guard',
      date: DateTime(2026, 12, 30),
      language: SheetLanguage.english,
    )!;
    expect(plate.problems, isEmpty);

    final words = <DxfText>[
      for (final e in plate.doc.entities)
        if (e is DxfText) e,
    ];
    final marks = words.where((t) => RegExp(r'^C\d+-G\d+-[BLD]$').hasMatch(t.text)).toList();
    expect(marks, isNotEmpty, reason: 'no schedule row on the plate to read');

    final bad = <String>[];
    for (final mark in marks) {
      final row = words.where((t) => (t.at.y - mark.at.y).abs() < 0.5).toList();
      for (final (a, b) in overlaps(row, font)) {
        bad.add('${mark.text}: "$a" over "$b"');
      }
    }
    expect(bad, isEmpty,
        reason: 'a row whose words are on top of each other is a row nobody can '
            'cut from: ${bad.join('; ')}');
  });

  test('the guard sees two words on one line that touch', () async {
    final font = await face();
    final doc = DxfDocument(title: 'overlap');
    // The row the plate printed before the pitch was measured: the bar's word
    // and the cut number a few tenths of a millimetre apart.
    doc.text('Ø16@165', x: 0, y: 0, heightMm: 2.4, layer: 'TEXT');
    doc.text('2734', x: 7, y: 0, heightMm: 2.4, layer: 'TEXT');
    final words = <DxfText>[
      for (final e in doc.entities)
        if (e is DxfText) e,
    ];
    expect(overlaps(words, font), isNotEmpty,
        reason: 'the guard does not see the pair it exists for');
  });
}
