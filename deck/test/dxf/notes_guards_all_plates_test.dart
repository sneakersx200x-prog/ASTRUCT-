import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/general_notes_dxf.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_fit.dart' show kMinTextMm;
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';

/// The two notes guards, run on every plate of the set.
///
/// A guard written for one plate is an inspection, not a guard: the plate that
/// carries the same fault is the one nobody looked at. These run on the frame of
/// every entry in the register - each paper, each orientation - and a plate that
/// fails says which number it was.
void main() {
  final plates = SheetRegister.plates;

  test('every plate that is drawn names a paper the frame can be built on', () {
    expect(plates, isNotEmpty);
    final missing = [
      for (final p in plates)
        if (p.drawnBy != null && SheetRegister.sheetPaperOf(p.number) == null)
          p.number,
    ];
    expect(missing, isEmpty,
        reason: 'drawn and with no paper, so no frame and no notes: '
            '${missing.join(', ')}');
  });

  test('the notes stand on the right of every Arabic plate', () {
    final failed = <String>[];
    final notes =
        const GeneralNotesDxf(language: SheetLanguage.arabic).strings();
    for (final p in plates) {
      final paper = SheetRegister.sheetPaperOf(p.number);
      if (paper == null) continue;
      final frame = SheetFrame(
        paper: paper,
        title: p.titleAr,
        number: p.number,
        scale: SheetFrame.noScale,
        project: 'Test building',
        date: DateTime(2026, 12, 28),
        level: 'GROUND',
        language: SheetLanguage.arabic,
        scheduleColumnMm: 0,
        notes: notes,
      );
      final doc = SheetComposer(frame: frame).build();
      for (final t in doc.entities.whereType<DxfText>()) {
        final isNote = notes.any((n) => t.text.contains(n.substring(0, 12)));
        if (!isNote) continue;
        if (t.align != DxfAlign.right || t.at.x <= frame.widthUnits / 2) {
          failed.add('${p.number}: "${t.text}" at x ${t.at.x.toStringAsFixed(0)} '
              'align ${t.align}');
        }
      }
    }
    expect(failed, isEmpty, reason: failed.join('\n'));
  });

  test('no note line runs into another, or into the title block, on any plate',
      () {
    final failed = <String>[];
    final notes =
        const GeneralNotesDxf(language: SheetLanguage.arabic).strings();
    for (final p in plates) {
      final paper = SheetRegister.sheetPaperOf(p.number);
      if (paper == null) continue;
      final frame = SheetFrame(
        paper: paper,
        title: p.titleAr,
        number: p.number,
        scale: SheetFrame.noScale,
        project: 'Test building',
        date: DateTime(2026, 12, 28),
        level: 'GROUND',
        language: SheetLanguage.arabic,
        scheduleColumnMm: 0,
        notes: notes,
      );
      final doc = SheetComposer(frame: frame).build();
      final lines = [
        for (final t in doc.entities.whereType<DxfText>())
          if (notes.any((n) => t.text.contains(n.substring(0, 12)))) t,
      ]..sort((a, b) => a.at.y.compareTo(b.at.y));
      for (final t in lines) {
        if (t.at.y <= SheetFrame.blockHeightMm) {
          failed.add('${p.number}: "${t.text}" sits in the title block at '
              '${t.at.y.toStringAsFixed(1)}');
        }
        if (t.heightMm < kMinTextMm - 1e-9) {
          failed.add('${p.number}: "${t.text}" prints at ${t.heightMm} mm');
        }
      }
      for (var k = 1; k < lines.length; k++) {
        final gap = lines[k].at.y - lines[k - 1].at.y;
        if (gap < lines[k].heightMm) {
          failed.add('${p.number}: two lines ${gap.toStringAsFixed(1)} apart, '
              'text ${lines[k].heightMm} tall');
        }
      }
    }
    expect(failed, isEmpty, reason: failed.join('\n'));
  });
}
