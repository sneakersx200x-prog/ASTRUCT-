import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/report/plate_page.dart';

import 'dxf_guard.dart';

// The numbering is one list. It grew out of the order the work was done in, and
// S-05 came to name both a pile cap detail and a column plan, while a note
// pointed at an S-04 that did not exist. A register read by the plates, by the
// cover and by the tests cannot drift from any of them.
void main() {
  // The cover prints a page, so the fonts the page needs have to be there.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no plate number is used twice', () {
    final seen = <String, int>{};
    for (final p in SheetRegister.plates) {
      seen[p.number] = (seen[p.number] ?? 0) + 1;
    }
    final twice = seen.entries.where((e) => e.value > 1).map((e) => e.key);
    expect(twice, isEmpty, reason: 'two plates answer to the same number');
  });

  test('every reference a note makes is a plate in the set', () {
    // The notes that name another sheet, as the plates carry them.
    const notes = [
      'Piles are not drawn on this sheet: the pile layout is S-04.',
      'The bar schedule is S-12.',
      'Foundation plan S-02, footing details S-03a and S-03b.',
    ];
    for (final note in notes) {
      for (final ref in SheetRegister.referencesIn(note)) {
        expect(SheetRegister.byNumber(ref), isNotNull,
            reason: '$ref is named on a sheet and is not in the set: a '
                'reference to a place that does not exist reads as if it were '
                'fine');
      }
    }
    // And the numbers a plate prints are the numbers of plates.
    for (final n in ['S-00', 'S-02', 'S-03b', 'S-05', 'S-12']) {
      expect(SheetRegister.byNumber(n), isNotNull, reason: '$n is missing');
    }
  });

  test('the cover is built from the register, not typed', () {
    final doc = SheetRegister.coverSheet(
      project: 'Building A',
      date: DateTime(2026, 12, 27),
    );
    final read = readDxf(doc.toDxf());
    for (final p in SheetRegister.plates) {
      expect(
        read.texts.any((t) => t.text.startsWith(p.number)),
        isTrue,
        reason: '${p.number} is in the register and not on the cover',
      );
    }
    // One row per plate, and nothing else with a number on it.
    final rows = read.texts.where((t) => t.text.trim().startsWith('S-')).toList();
    expect(rows.length, SheetRegister.plates.length);
    expect(SheetRegister.indexRows().length, SheetRegister.plates.length);
  });

  test('a plate that is not done says so on the index', () {
    final doc = SheetRegister.coverSheet(
      project: 'Building A',
      date: DateTime(2026, 12, 27),
    );
    final read = readDxf(doc.toDxf());
    for (final p in SheetRegister.plates.where((p) => p.state != PlateState.done)) {
      final row = read.texts.firstWhere((t) => t.text.startsWith(p.number));
      expect(row.text.contains('(لسه)') || row.text.contains('(ناقصة)'), isTrue,
          reason: '${p.number} is not done and the index does not say so: a '
              'sheet that reads as finished when it is not is worse than a '
              'missing one');
    }
  });

  // The cover is a plate of the set and prints like one: same frame, same title
  // block, same scale in it. What it does not have is a schedule, and it does
  // not pretend to: an empty column headed BAR SCHEDULE reads as a schedule
  // that never arrived.
  test('the cover prints its own page, and carries no schedule it has not got',
      () async {
    final view = SheetRegister.coverSheet(
      project: 'Building A',
      date: DateTime(2026, 12, 27),
    );
    const paper = SheetPaper.a1;
    const title = 'COVER AND INDEX';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    SheetFrame frameFor(String scale) => SheetFrame(
          paper: paper,
          title: arTitle,
          number: 'S-00',
          scale: scale,
          project: 'Building A',
          date: DateTime(2026, 12, 27),
          language: SheetLanguage.arabic,
          scheduleColumnMm: 0,
        );
    final chosen = SheetComposer(frame: frameFor('as noted')).scaleFor(view);
    expect(chosen, isNotNull);
    final composer = SheetComposer(frame: frameFor(chosen!.label))
      ..place(view, label: arTitle, scale: chosen);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final read = readDxf(doc.toDxf());

    // The scale in the block is the one the view is drawn at, not 'as noted'.
    expect(read.texts.any((t) => t.text.contains('Scale ${chosen.label}')), isTrue,
        reason: 'the block states a scale the plate was not drawn at');

    // No schedule heading, because the cover carries no bars.
    for (final heading in ['BAR SCHEDULE', SheetFrame.arabicOf('BAR SCHEDULE')]) {
      expect(read.texts.any((t) => t.text.trim() == heading), isFalse,
          reason: 'the cover is headed $heading over an empty column');
    }

    // A label and a Latin word never share one run: inside an Arabic line a
    // Latin phrase prints before its own label - 'as noted المقياس' - while a
    // bare ratio keeps its place, so the defect is the word and not the digit.
    for (final label in [
      SheetFrame.arabicOf('Scale'),
      SheetFrame.arabicOf('Rev'),
    ]) {
      expect(
          read.texts.where((t) =>
              t.text.contains(label!) && RegExp(r'[A-Za-z]{2,}').hasMatch(t.text)),
          isEmpty,
          reason: '$label is set in one run with a Latin value');
    }

    // Every plate in the register is a row on the printed sheet.
    for (final p in SheetRegister.plates) {
      expect(read.texts.any((t) => t.text.trimLeft().startsWith(p.number)), isTrue,
          reason: '${p.number} is in the register and not on the printed cover');
    }

    final bytes = await PlatePage.pdf(doc);
    expect(String.fromCharCodes(bytes).startsWith('%PDF'), isTrue);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-00.pdf').writeAsBytesSync(bytes);
  });
}
