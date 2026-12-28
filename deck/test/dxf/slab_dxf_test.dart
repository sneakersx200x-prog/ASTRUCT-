import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/dxf/slab_dxf.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/report/plate_page.dart';

/// The slab's shop drawing, built and then read back as a DXF.
///
/// The file is parsed, not merely produced: a DXF that opens with the right
/// header and carries no entity is a file that costs a draughtsman a morning.
/// The checks hold the layers, the bars at their spacing, the two dimensions
/// and the notes that carry the numbers the panel was designed to.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const inputs = SlabInputs(
    fcu: 30,
    fy: 400,
    cover: 25,
    barDiameter: 12,
    thickness: 180,
  );
  final panel = designOneWayPanel(
    spanM: 4.0,
    otherSpanM: 8.0,
    wu: 12.5,
    fcu: inputs.fcu,
    fy: inputs.fy,
    thickness: inputs.thickness,
    cover: inputs.cover,
    barDiameter: inputs.barDiameter,
    continuity: 1,
  );
  final project = Project(name: 'Test building');

  test('the drawing opens as a millimetre DXF with its layers', () {
    final dxf = SlabDxf.document(
      project: project,
      inputs: inputs,
      panel: panel,
    ).toDxf();

    // A DXF's group codes are right-aligned in the file, so the header is
    // matched as it is written and not as it would look printed.
    expect(RegExp(r'^\s*0\s*\nSECTION').hasMatch(dxf), isTrue);
    expect(dxf.trimRight().endsWith('EOF'), isTrue);
    // Millimetres, the only unit this module may write.
    expect(dxf.contains('\$INSUNITS'), isTrue);
    for (final layer in [
      SlabDxf.outline,
      SlabDxf.mainSteel,
      SlabDxf.topSteel,
      SlabDxf.dims,
      SlabDxf.notes,
      SlabDxf.title,
    ]) {
      expect(dxf.contains(layer), isTrue, reason: 'layer $layer is missing');
    }
  });

  test('the bars are on the drawing at the spacing the steel works out to',
      () {
    final doc = SlabDxf.document(
      project: project,
      inputs: inputs,
      panel: panel,
    );
    final dxf = doc.toDxf();

    final spacing = SlabDxf.spacingFor(inputs, panel.asPos);
    expect(spacing, greaterThan(0));
    // The number on the note is the spacing the bars were drawn at, not a
    // second figure typed beside them.
    expect(
      dxf.contains('BOTTOM Ø12 @ ${spacing.toStringAsFixed(0)} c/c'),
      isTrue,
    );
    // One circle per bar, and a circle entity per bar in the file.
    final circles = 'CIRCLE'.allMatches(dxf).length;
    final expected = (SlabDxf.stripMm / spacing).ceil() + 1;
    expect(circles, greaterThanOrEqualTo(expected * 2 - 1));
    // The steel sits on the steel layers, not on the outline.
    expect(doc.entities.where((e) => e.layer == SlabDxf.mainSteel).length,
        greaterThan(3));
    expect(doc.entities.where((e) => e.layer == SlabDxf.topSteel).length,
        greaterThan(3));
  });

  test('the drawing is dimensioned, and the numbers are the engine numbers',
      () {
    final doc = SlabDxf.document(
      project: project,
      inputs: inputs,
      panel: panel,
    );
    final dxf = doc.toDxf();

    // Two dimensions: the thickness and the length of the detail.
    expect('DIMENSION'.allMatches(dxf).length, greaterThanOrEqualTo(2));
    expect(dxf.contains('180'), isTrue,
        reason: 'the thickness must be on the sheet');
    expect(dxf.contains('DETAIL: 1500 mm of 4000 mm shown'), isTrue,
        reason: 'a detail that does not say how much it shows is a shape');
    // The word and the values are two runs: a single run with an Arabic word
    // and Latin values is reordered by the bidi pass.
    expect(dxf.contains('COVER'), isTrue);
    expect(dxf.contains('25 mm · As+'), isTrue);
    expect(dxf.contains('As+ ${panel.asPos.toStringAsFixed(0)} mm2/m'), isTrue);
  });

  test('an unentered panel still produces a readable file', () {
    // A zero thickness is a panel nobody has designed yet. The drawing must
    // still open, and it must not divide by it.
    const empty = SlabInputs(
      fcu: 30,
      fy: 400,
      cover: 25,
      barDiameter: 12,
      thickness: 0,
    );
    final dxf = SlabDxf.document(
      project: project,
      inputs: empty,
      panel: panel,
    ).toDxf();
    // A DXF's group codes are right-aligned in the file, so the header is
    // matched as it is written and not as it would look printed.
    expect(RegExp(r'^\s*0\s*\nSECTION').hasMatch(dxf), isTrue);
    expect(dxf.contains('CIRCLE'), isTrue);
  });

  // S-09 is a plate of the set: it prints on the sheet the register names, at
  // the scale it states, inside the set's frame - not on the 420x297 sheet its
  // own writer used to invent for itself.
  test('S-09 prints on the register\'s sheet at the register\'s scale', () async {
    final entry = SheetRegister.byNumber('S-09')!;
    final paper = SheetRegister.sheetPaperOf('S-09')!;
    final view = SlabDxf.document(
      project: project,
      inputs: inputs,
      panel: panel,
      member: 'S1',
      lang: 'ar',
    );
    const title = 'SLAB PLAN';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    SheetFrame frameFor(String scale) => SheetFrame(
          paper: paper,
          title: arTitle,
          number: 'S-09',
          scale: scale,
          project: project.name,
          date: DateTime.now(),
          level: 'GROUND',
          language: SheetLanguage.arabic,
          scheduleColumnMm: 0,
          notes: const ['كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.'],
        );
    final chosen = SheetComposer(frame: frameFor('as noted')).scaleFor(view);
    expect(chosen, isNotNull);
    expect(chosen!.label, entry.scale,
        reason: 'the plate prints at ${chosen.label} and the register says '
            '${entry.scale}');
    final composer = SheetComposer(frame: frameFor(chosen.label))
      ..place(view, label: arTitle, scale: chosen);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-09.pdf').writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('S-09 plate: ${paper.widthMm}x${paper.heightMm} at ${chosen.label}, '
        'fill ${(composer.fillLong * 100).toStringAsFixed(0)}% x '
        '${(composer.fillShort * 100).toStringAsFixed(0)}%');
  });
}
