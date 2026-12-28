// The handover: the kernel's sheet, as the report layer's marks.
//
// The kernel places geometry and words in paper millimetres and stops; the
// report layer draws them. This test is the seam: what the kernel emitted is
// what the printer is handed, word for word and millimetre for millimetre.
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/painters/sheet_ink_bearings.dart';
import 'package:astruct/painters/sheet_marks.dart';
import 'package:astruct/plate_kernel/bridge/model_rows.dart';
import 'package:astruct/plate_kernel/bridge/plate_marks.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:test/test.dart';

BuildingModel model() {
  final BuildingModel bare = BuildingModel(
    xSpans: <double>[6.0, 4.0],
    ySpans: <double>[5.0],
    floors: 1,
  );
  return BuildingModel(
    xSpans: <double>[6.0, 4.0],
    ySpans: <double>[5.0],
    floors: 1,
    columnSectionsMm: <String, (double, double)>{
      for (final ColumnNode c in bare.columns) c.id: (400, 600),
    },
    beamWidthMmPerLine: <String, double>{
      for (final BeamLine l in bare.beamLines) l.name: 300,
    },
  );
}

void main() {
  test('every word the kernel placed is a label the printer can draw', () {
    final GeneralPlanInput plan =
        generalPlanFromModel(model(), title: 'GA', refusals: <String>[])!!;
    final BridgeResult built =
        const PlateBridge().generalPlanSheet(plan: plan, sheetNo: 'S-01', title: 'GA');
    expect(built.ok, isTrue, reason: built.message);

    final LayoutResult laid = const LayoutEngine().composeSet(
      plates: <PlateRequest>[built.plates.first.at(25)],
      paper: const Paper(size: PaperSize.a2),
    );
    expect(laid.sheets, isNotEmpty, reason: laid.refusals.join('\n'));
    final SheetLayout sheet = laid.sheets.first;

    final tally = <String, int>{};
    final List<Prim> prims = const Emitter().sheet(sheet, tally: tally);
    final words = prims.where((Prim p) => p.text != null).length;
    expect(words, greaterThan(10), reason: 'the sheet carries words');

    final handover = plateMarks(prims);
    expect(handover.labels.length, words,
        reason: 'a word that does not reach the printer is a word that is not '
            'on the sheet');
    expect(handover.marks, isNotEmpty);

    // Every label lands where the kernel put it, in paper millimetres.
    final List<Prim> texts =
        prims.where((Prim p) => p.text != null).toList();
    for (var i = 0; i < texts.length; i++) {
      final SheetLabel l = handover.labels[i];
      expect(l.text, texts[i].text);
      expect(l.sizeMm, closeTo(texts[i].heightMm, 1e-9));
      // A right-anchored word keeps its anchor on the right edge, which the
      // renderer holds: the label's x is the anchor, not the box's left.
      final double anchor = l.x;
      expect(anchor, closeTo(texts[i].at!.x, 1e-6),
          reason: '"${l.text}" moved from where the kernel placed it');
      expect(l.y, closeTo(texts[i].at!.y, 1e-9));
    }
  });

  test('the ink travels with the word, at the size it was measured', () {
    // Measured off a 300 dpi raster of the shipped faces, one glyph per cell:
    // the digits of 450 carry the widest right bearing in the set.
    final ({double left, double right}) big = inkBearingsMm('450', 2.5)!;
    final ({double left, double right}) small = inkBearingsMm('450', 1.25)!;
    // Two measurement paths - the glyph grid and the word on the page - differ
    // by up to a tenth of a millimetre on this word, so the oracle is held to
    // that and no tighter. The renderer's own bounds are the exact source; this
    // table is the check that the face did not change under it.
    expect(big.right, closeTo(0.20, 0.12));
    expect(small.right, closeTo(big.right / 2, 1e-9),
        reason: 'a bearing scales with the text, like every other millimetre');
    expect(big.left, greaterThan(0));
    // An unmeasured glyph is a refusal, not a zero.
    expect(inkBearingsMm(String.fromCharCode(0xFEFC), 2.5), isNull,
        reason: 'a glyph the table does not carry must not report a bearing');
  });

  test('a word is never handed over wrapped', () {
    final GeneralPlanInput plan =
        generalPlanFromModel(model(), title: 'GA', refusals: <String>[])!!;
    final BridgeResult built =
        const PlateBridge().generalPlanSheet(plan: plan, sheetNo: 'S-01', title: 'GA');
    final LayoutResult laid = const LayoutEngine().composeSet(
      plates: <PlateRequest>[built.plates.first.at(25)],
      paper: const Paper(size: PaperSize.a2),
    );
    final handover =
        plateMarks(const Emitter().sheet(laid.sheets.first, tally: <String, int>{}));
    for (final SheetLabel l in handover.labels) {
      // The box is the word's measured width, so the printer has room for it
      // and does not break it across two lines.
      expect(l.maxWidthMm, greaterThan(0));
      expect(l.sizeMm, greaterThanOrEqualTo(2.5));
      // And the ink inside the box travels with the word: without it a right
      // anchor holds the box and the word sits a bearing short of the line.
      // A word whose glyphs were all measured carries its ink; one that is
      // not measured carries null rather than a zero.
      if (l.inkLeftMm != null) {
        expect(l.inkRightMm, isNotNull);
        expect(l.inkLeftMm! + l.inkRightMm!, lessThan(l.maxWidthMm),
            reason: '"${l.text}" has more bearing than word');
      }
    }
  });
}
