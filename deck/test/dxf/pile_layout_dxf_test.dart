import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/pile_layout_dxf.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/report/plate_page.dart';

/// S-04 draws the decision, it does not make it.
///
/// The pile count and the pile diameter are the engineer's, and they reach the
/// plate in the cap's design. A pad with no cap design prints "not stated" and
/// is named in `unverified`; it is never given a number nobody entered, and the
/// plate is not held back for it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final model = BuildingModel(xSpans: const [5, 5], ySpans: const [6]);
  final withCap = FootingNode(
    id: 'F1',
    xM: 5,
    yM: 3,
    // The pad is the cap's own size: a 5.2 m cap under a 2.6 m pad would draw
    // its piles outside the concrete, which is the defect this plate exists to
    // show a man before he sets out.
    widthM: 5.2,
    lengthM: 5.2,
    depthM: 1.5,
  );
  final withoutCap = FootingNode(
    id: 'F2',
    xM: 10,
    yM: 3,
    widthM: 2.0,
    lengthM: 2.0,
    depthM: 1.2,
  );
  final design = PileCapDesign.tryFrom(
    const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
  )!;

  PileLayoutDxf build({
    Map<String, PileCapDesign> caps = const {},
    SheetLanguage language = SheetLanguage.english,
  }) =>
      PileLayoutDxf(
        model: model,
        pads: [withCap, withoutCap],
        caps: caps,
        projectName: 'Test building',
        date: DateTime(2026, 12, 28),
        language: language,
      );

  test('a pad with a cap design draws its piles, at the engine positions', () {
    final writer = build(caps: {'F1': design});
    final doc = writer.build();
    final piles = doc.entities
        .whereType<DxfCircle>()
        .where((c) => c.layer == 'pile')
        .toList();
    expect(piles, hasLength(design.i.pileCount),
        reason: 'the plate draws ${piles.length} piles for a cap the engine '
            'gave ${design.i.pileCount}');
    // And they stand where the engine puts them, not on a grid this file made
    // up: the first pile is the cap's first fraction from its own corner.
    final x0 = withCap.x0 * 1000, y0 = withCap.y0 * 1000;
    expect(piles.first.centre.x, closeTo(x0 + design.pileX.first, 0.5));
    expect(piles.first.centre.y, closeTo(y0 + design.pileY.first, 0.5));
  });

  test('a pad with no cap design says so, and is named', () {
    final writer = build(caps: {'F1': design});
    final dxf = writer.build().toDxf();
    expect(writer.unverified, contains('F2'),
        reason: 'the pad with no pile count is not named');
    expect(writer.unverified, isNot(contains('F1')));
    expect(dxf, contains('not stated'),
        reason: 'the plate draws a pad with no pile count and says nothing');
    // And the pile count of the designed cap is on the plate, from the engine.
    expect(dxf, contains('${design.i.pileCount}'));
  });

  test('with no cap design at all the plate is still drawn', () {
    final writer = build();
    final doc = writer.build();
    expect(writer.unverified, ['F1', 'F2']);
    expect(doc.entities.whereType<DxfCircle>().where((c) => c.layer == 'pile'),
        isEmpty,
        reason: 'no pile count was entered, so no pile is drawn');
    // The pads themselves are there: a plate that is short is not a plate that
    // is empty.
    expect(doc.entities.whereType<DxfLine>(), isNotEmpty);
  });

  test('S-04 prints on the register\'s sheet at the register\'s scale', () async {
    final entry = SheetRegister.byNumber('S-04')!;
    final paper = SheetRegister.sheetPaperOf('S-04')!;
    final view = build(caps: {'F1': design}, language: SheetLanguage.arabic)
        .build();
    const title = 'PILE LAYOUT';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    SheetFrame frameFor(String scale) => SheetFrame(
          paper: paper,
          title: arTitle,
          number: 'S-04',
          scale: scale,
          project: 'Test building',
          date: DateTime(2026, 12, 28),
          level: 'GROUND',
          language: SheetLanguage.arabic,
          scheduleColumnMm: 0,
          notes: const ['كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.'],
        );
    // The register decides the scale; the composer is not asked to choose one.
    // A pile layout on A1 at 1:50 is the drawing the set is set out from, and a
    // composer free to enlarge picks 1:25 to fill the paper.
    const chosen = SheetScale.s1to50;
    expect(chosen.label, entry.scale);
    final composer = SheetComposer(frame: frameFor(chosen.label))
      ..place(view, label: arTitle, scale: chosen);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-04.pdf').writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('S-04 plate: ${paper.widthMm}x${paper.heightMm} at ${chosen.label}, '
        'fill ${(composer.fillLong * 100).toStringAsFixed(0)}% x '
        '${(composer.fillShort * 100).toStringAsFixed(0)}%');
  });
}
