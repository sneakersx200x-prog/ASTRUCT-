import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/general_notes_dxf.dart';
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
    final view = const GeneralNotesDxf(
      projectName: 'Test building',
      language: SheetLanguage.arabic,
    ).build();
    const title = 'GENERAL NOTES';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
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
    );
    final composer = SheetComposer(frame: frame)
      ..place(view, label: arTitle, scale: null);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-01.pdf').writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('S-01 plate: ${paper.widthMm}x${paper.heightMm} at ${SheetFrame.noScale}, '
        'fill ${(composer.fillLong * 100).toStringAsFixed(0)}% x '
        '${(composer.fillShort * 100).toStringAsFixed(0)}%');
    expect(entry.number, 'S-01');
  });
}
