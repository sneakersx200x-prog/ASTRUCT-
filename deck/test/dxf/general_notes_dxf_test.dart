import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/general_notes_dxf.dart';
import 'package:astruct/dxf/sheet_fit.dart' show kMinTextMm;
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/report/plate_page.dart';

/// S-01 carries no drawing and no scale: it is the set's list of what is true
/// of every member. Every note is a dictionary key, so the sheet is in one
/// language and a missing translation shows as English rather than as an empty
/// line.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every note is in the dictionary, in both languages', () {
    for (final note in GeneralNotesDxf.notes) {
      expect(translations.containsKey(note), isTrue,
          reason: 'the note has no Arabic: $note');
      final ar = translations[note]!;
      expect(ar, isNot(note), reason: 'the Arabic is the English copied back: '
          '$note');
      expect(RegExp(r'[\u0600-\u06FF]').hasMatch(ar), isTrue,
          reason: 'the Arabic of this note carries no Arabic letter: $note');
    }
  });

  test('no note cites a clause', () {
    // A clause number on a sheet is a promise that the set applied it, and a
    // promise no test holds is debt. The notes that cite clauses live on the
    // plates whose engine computed them.
    final clause = RegExp(r'\b\d+-\d+(-\d+)*\b');
    for (final note in GeneralNotesDxf.notes) {
      expect(clause.hasMatch(note), isFalse,
          reason: 'this note cites a clause: $note');
    }
  });

  test('S-01 prints on the register\'s sheet, and states no scale', () async {
    final entry = SheetRegister.byNumber('S-01')!;
    final paper = SheetRegister.sheetPaperOf('S-01')!;
    const title = 'GENERAL NOTES';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    final notes = const GeneralNotesDxf(
      projectName: 'Test building',
      language: SheetLanguage.arabic,
    ).strings();
    expect(notes, hasLength(GeneralNotesDxf.notes.length));
    final frame = SheetFrame(
      paper: paper,
      title: arTitle,
      number: 'S-01',
      scale: SheetFrame.noScale,
      project: 'Test building',
      date: DateTime(2026, 12, 28),
      level: 'GROUND',
      language: SheetLanguage.arabic,
      scheduleColumnMm: 0,
      notes: notes,
    );
    // No view: the notes are the plate, and the frame sets them at its own note
    // line, which is a size on the paper and not a size in a drawing.
    final composer = SheetComposer(frame: frame);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-01.pdf').writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('S-01 plate: ${paper.widthMm}x${paper.heightMm} at ${SheetFrame.noScale}');
    expect(entry.number, 'S-01');
  });

  test('no note prints under the floor every plate is held to', () {
    // The floor is the one the composer already applies to a view's text; the
    // notes are text too, and they are the part a workshop reads.
    final frame = SheetFrame(
      paper: SheetRegister.sheetPaperOf('S-01')!,
      title: 'ملاحظات عامة',
      number: 'S-01',
      scale: SheetFrame.noScale,
      project: 'Test building',
      date: DateTime(2026, 12, 28),
      level: 'GROUND',
      language: SheetLanguage.arabic,
      scheduleColumnMm: 0,
      notes: const GeneralNotesDxf(language: SheetLanguage.arabic).strings(),
    );
    final doc = SheetComposer(frame: frame).build();
    // The frame draws in paper millimetres at 1:1, so a text's own height is
    // what prints.
    for (final t in doc.entities.whereType<DxfText>()) {
      expect(t.heightMm, greaterThanOrEqualTo(kMinTextMm - 1e-9),
          reason: '"${t.text}" prints at ${t.heightMm} mm, under $kMinTextMm');
    }
  });

  test('the notes stand on the right of an Arabic sheet', () {
    // A notes box against the left margin of an Arabic plate reads as something
    // left behind: the eye lands on the right, and the title and the project are
    // above them there. The floor test above holds the size; this holds the
    // place, because a box in the wrong corner passes every size check.
    final paper = SheetRegister.sheetPaperOf('S-01')!;
    final notes =
        const GeneralNotesDxf(language: SheetLanguage.arabic).strings();
    final frame = SheetFrame(
      paper: paper,
      title: 'ملاحظات عامة',
      number: 'S-01',
      scale: SheetFrame.noScale,
      project: 'Test building',
      date: DateTime(2026, 12, 28),
      level: 'GROUND',
      language: SheetLanguage.arabic,
      scheduleColumnMm: 0,
      notes: notes,
    );
    final doc = SheetComposer(frame: frame).build();
    final printed = doc.entities.whereType<DxfText>().toList();
    final noteLines = [
      for (final t in printed)
        if (notes.any((n) => t.text.contains(n.substring(0, 12)))) t,
    ];
    expect(noteLines, isNotEmpty,
        reason: 'no note line was found on the sheet');
    for (final t in noteLines) {
      expect(t.align, DxfAlign.right,
          reason: 'a note is not anchored on its right: ${t.text}');
      expect(t.at.x, greaterThan(frame.widthUnits / 2),
          reason: 'a note stands on the left half of an Arabic sheet: '
              '${t.text} at ${t.at.x}');
    }
  });

  test('no note line runs into another, or into the title block', () {
    // A box in the right corner is still wrong if its lines sit on each other
    // or run down into the block. The size and the place are held above; this
    // holds the lines apart and off the block.
    final paper = SheetRegister.sheetPaperOf('S-01')!;
    final notes =
        const GeneralNotesDxf(language: SheetLanguage.arabic).strings();
    final frame = SheetFrame(
      paper: paper,
      title: 'ملاحظات عامة',
      number: 'S-01',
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
    expect(lines, isNotEmpty);
    for (final t in lines) {
      expect(t.at.y, greaterThan(SheetFrame.blockHeightMm),
          reason: 'a note line sits in the title block: ${t.text} at '
              '${t.at.y.toStringAsFixed(1)}, block is ${SheetFrame.blockHeightMm}');
    }
    for (var k = 1; k < lines.length; k++) {
      final gap = lines[k].at.y - lines[k - 1].at.y;
      expect(gap, greaterThanOrEqualTo(lines[k].heightMm),
          reason: 'two note lines are ${gap.toStringAsFixed(1)} apart and the '
              'text is ${lines[k].heightMm} tall: "${lines[k - 1].text}" and '
              '"${lines[k].text}"');
    }
  });
}
