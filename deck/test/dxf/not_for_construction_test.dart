import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/dxf/dxf_document.dart' hide DxfText;
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

import 'dxf_guard.dart';

// A sheet that says in its foot that the seismic case is missing is a sheet a
// man reads after he has read the drawing. The bar above the title block is
// read before it, and it is drawn from the same condition that prints the
// sentence: the drawing raises the flag where it writes the note, and the plate
// that places the drawing draws the bar. One condition, so the two cannot part.
void main() {
  const capInput = PileCapInput(
    exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20);
  final cap = PileCapDesign.tryFrom(capInput)!;

  List<DxfText> plate({
    required bool seismic,
  }) {
    final view = PileCapDxf(
      design: cap,
      name: 'PC1',
      projectName: 'Building A',
      date: DateTime(2026, 12, 27),
      language: SheetLanguage.arabic,
    ).build(sheet: false);
    if (!seismic) view.carriesSeismicGap = false;
    const notes = ['All dimensions in millimetres unless stated otherwise.'];
    final paper = SheetComposer.paperFor(view, notes: notes);
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'PILE CAP DETAILS',
        number: 'S-03B',
        scale: 'as noted',
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: 'FOUNDATION -1.500',
        notes: notes,
        language: SheetLanguage.arabic,
      ),
    );
    final scale = probe.scaleFor(view)!;
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'PILE CAP DETAILS',
        number: 'S-03B',
        scale: scale.label,
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: 'FOUNDATION -1.500',
        notes: [for (final n in notes) SheetFrame.arabicOf(n) ?? n],
        unitsPerMm: scale.denominator,
        language: SheetLanguage.arabic,
      ),
      publishWithGaps: true,
    )..place(view, label: 'PILE CAP PC1', scale: scale);
    return readDxf(composer.build().toDxf()).texts.cast<DxfText>();
  }

  final band = SheetLanguage.arabic
      .say('NOT FOR CONSTRUCTION - the seismic case is not in this design');

  test('the drawing that carries the note raises the flag', () {
    final view = PileCapDxf(
      design: cap,
      name: 'PC1',
      projectName: 'Building A',
      date: DateTime(2026, 12, 27),
      language: SheetLanguage.english,
    ).build(sheet: false);
    expect(view.carriesSeismicGap, isTrue,
        reason: 'the note is printed on this drawing');
  });

  test('the plate with the note carries the bar, above the title block', () {
    final read = plate(seismic: true);
    final bandText = read.where((t) => t.text.trim() == band);
    expect(bandText, isNotEmpty, reason: 'the bar is not on the plate');

    // Above the title block: the bar's words stand higher on the sheet than the
    // block's own top edge.
    final frame = SheetFrame(
      paper: SheetPaper.a1,
      title: 'PILE CAP DETAILS',
      number: 'S-05',
      scale: 'as noted',
      language: SheetLanguage.arabic,
    );
    final b = frame.titleBlockArea;
    expect(bandText.first.y, greaterThan(b.bottom + b.height),
        reason: 'the bar is not above the block a man signs');
  });

  test('a plate without the note carries no bar', () {
    final read = plate(seismic: false);
    expect(
        read.where((t) => t.text.trim() == band),
        isEmpty,
        reason: 'a plate that does not say it is unbuilt must not say it');
  });
}
