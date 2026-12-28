import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/report/plate_page.dart';
import 'package:astruct/report/report_fonts.dart';

import 'dxf_guard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The cover is laid out from measured widths: a plate measured by an
  // estimate is a plate whose columns are a guess, and the index's state
  // column stood 90 mm from the names because of one.
  setUpAll(() async {
    await ReportFonts.load();
  });


// The numbering is one list. It grew out of the order the work was done in, and
// S-05 came to name both a pile cap detail and a column plan, while a note
// pointed at an S-04 that did not exist. A register read by the plates, by the
// cover and by the tests cannot drift from any of them.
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
      date: DateTime.now(),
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
      date: DateTime.now(),
    );
    final read = readDxf(doc.toDxf());
    for (final p in SheetRegister.plates.where((p) => !p.composed)) {
      // The state is its own text in its own column, not a word inside the
      // plate's name: a mark set inside the name reads as part of the name.
      final mark = SheetRegister.stateMark(p);
      expect(mark, isNotEmpty, reason: '${p.number} is ${p.state} and has no mark');
      expect(read.texts.any((t) => t.text.trim() == mark), isTrue,
          reason: '${p.number} is not done and the index does not say so: a '
              'sheet that reads as finished when it is not is worse than a '
              'missing one');
      // And the mark is not in the row's name.
      final row = read.texts.firstWhere((t) => t.text.contains(SheetRegister.rowName(p)));
      expect(row.text.contains(mark), isFalse,
          reason: 'the mark is set inside the name of ${p.number}');
    }
    // A composed plate that carries what it promises is marked done, and says
    // so in a word: the old index printed nothing for it, and a blank column
    // reads as "not started" to one man and "finished" to the next.
    for (final p in SheetRegister.plates.where((p) => p.composed)) {
      expect(SheetRegister.stateMark(p), anyOf('تم', 'لم تكتمل'),
          reason: 'a composed plate says it is composed, and says so when it is '
              'short of what it promises');
    }
  });

  // Two states, two words: a plate nobody has started, and a plate that has been
  // started and does not carry what it promises. One word for both would leave a
  // reader looking for a difference that is not there.
  test('the index says what its two marks mean', () {
    final read = readDxf(
        SheetRegister.coverSheet(project: 'Building A', date: DateTime.now())
            .toDxf());
    // One line per mark, and each line says what the mark means: a key written
    // as one long sentence ran wider than the table and took the block off the
    // middle of the sheet.
    final texts = read.texts.map((t) => t.text).join(' | ');
    // Formal Arabic: the cover goes to a site engineer and a contractor, and a
    // colloquial line on a construction document reads as a draft.
    expect(texts.contains('لم تُنشأ'), isTrue,
        reason: 'the marks have no key under the heading');
    expect(texts.contains('بُدئت ولم تنتهِ'), isTrue,
        reason: 'the key does not say what لم تكتمل means');
    expect(texts.contains('الرسمة موجودة واللوحة لا'), isTrue,
        reason: 'the key does not say what لم تُجمَّع means');
    for (final colloquial in ['لسه', 'مش متكوّمة', 'ما كملتش', 'ناقصة']) {
      expect(texts.contains(colloquial), isFalse,
          reason: '$colloquial is how the app talks, not how the sheet reads');
    }
  });

  // A title is what a man reads before anything else in the set, and a wrong
  // word in it sends him to the wrong plate or makes him doubt the whole index.
  // 'Star' for 'Stair' was read off a cover once; a word list is what catches
  // it, and adding a word is a decision somebody makes rather than a slip.
  test('every word in a plate title is a word the set uses', () {
    const vocabulary = <String>{
      'cover', 'and', 'index', 'general', 'notes', 'foundation', 'plan',
      'combined', 'footing', 'details', 'pile', 'cap', 'layout', 'column',
      'beam', 'slab', 'stair', 'section', 'wall', 'bar', 'schedule',
    };
    for (final p in SheetRegister.plates) {
      for (final w in p.title.split(RegExp(r'[^A-Za-z]+'))) {
        if (w.isEmpty) continue;
        expect(vocabulary.contains(w.toLowerCase()), isTrue,
            reason: '"$w" in "${p.title}" is not a word this set uses: a '
                'misspelt title sends a man to the wrong plate');
      }
    }
  });

  // Every plate's English name has an Arabic twin, and the twin is the one the
  // register gives it: a title block on an Arabic sheet that prints COLUMN
  // DETAILS is a heading the reader has to translate before he knows what he is
  // holding, and the register already knows the Arabic.
  test('every plate title reaches the sheet in Arabic', () {
    for (final p in SheetRegister.plates) {
      final ar = SheetFrame.arabicOf(p.title.toUpperCase());
      expect(ar, p.titleAr,
          reason: '${p.number}: the dictionary says $ar and the register '
              '${p.titleAr}');
    }
  });

  // The state is a column of its own, and the rule between it and the names
  // must not be drawn through the marks: right-aligned marks ran back across
  // the rule, and a mark with a line through it is a mark nobody reads.
  test('every state stands clear of the column rule', () {
    final doc = SheetRegister.coverSheet(
      project: 'Building A',
      date: DateTime(2026, 1, 1),
    );
    final read = readDxf(doc.toDxf());
    final verticals = read.lines
        .where((l) =>
            (l.x1 - l.x2).abs() < 1e-6 && (l.y2 - l.y1).abs() > 1000)
        .toList();
    expect(verticals, isNotEmpty,
        reason: 'the index has no column rule to measure against');
    final ruleX = verticals.map((l) => l.x1).reduce((a, b) => a > b ? a : b);

    final marks =
        SheetRegister.plates.map(SheetRegister.stateMark).toSet()..remove('');
    final drawn =
        read.texts.where((t) => marks.contains(t.text.trim())).toList();
    expect(drawn.length, SheetRegister.plates.length,
        reason: 'a plate with no mark is a row the reader has to look up');
    for (final t in drawn) {
      expect(t.x, greaterThan(ruleX),
          reason: '${t.text.trim()} starts on or left of the column rule');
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
      date: DateTime.now(),
    );
    final paper = SheetRegister.coverPaper;
    const title = 'COVER AND INDEX';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    SheetFrame frameFor(String scale) => SheetFrame(
          paper: paper,
          title: arTitle,
          number: 'S-00',
          scale: scale,
          project: 'Building A',
          date: DateTime.now(),
          language: SheetLanguage.arabic,
          scheduleColumnMm: 0,
        );
    final chosen = SheetComposer(frame: frameFor(SheetFrame.noScale)).scaleFor(view);
    expect(chosen, isNotNull);
    final composer = SheetComposer(frame: frameFor(SheetFrame.noScale))
      ..place(view, label: arTitle, scale: chosen);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final read = readDxf(doc.toDxf());

    // An index is not a drawing at a ratio: the block says so, and the label
    // under the view carries no ratio at all.
    expect(read.texts.any((t) => t.text.trim() == 'Scale ${SheetFrame.noScale}'),
        isTrue,
        reason: 'the cover claims a scale it does not have');
    expect(read.texts.where((t) => t.text.trimLeft().startsWith('SCALE')), isEmpty,
        reason: 'a ratio is set under the cover\'s name');

    // Every word the cover heads itself with is Arabic on the paper. The
    // dictionary is the only place an Arabic word comes from, and a key the
    // dictionary has lost falls back to English silently - which is how the
    // index came out headed INDEX on an Arabic sheet.
    for (final heading in ['INDEX', 'COVER AND INDEX']) {
      final ar = SheetFrame.arabicOf(heading);
      expect(ar, isNotNull, reason: '$heading has no Arabic twin');
      expect(ar, isNot(heading), reason: '$heading translates to itself');
      expect(read.texts.any((t) => t.text.contains(ar!)), isTrue,
          reason: '$heading is not on the sheet as $ar');
    }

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

  // The state is written by hand and the drawing is not, so the two are held
  // together here: a plate that says it is drawn names a file that draws it, and
  // a plate that names a file is not 'not started'. Without this a mark outlives
  // the drawing or runs ahead of it, and the cover - the sheet a man reads to
  // find out where he is - says a plate is missing that is on the desk.
  test('a plate that says it is drawn names the file that draws it', () {
    final root = Directory.current;
    for (final p in SheetRegister.plates) {
      final file = p.drawnBy;
      if (p.state == PlateState.todo) {
        expect(file, isNull,
            reason: '${p.number} is not started and names $file as its drawing');
        continue;
      }
      expect(file, isNotNull,
          reason: '${p.number} is ${p.state} and names no file: the mark has '
              'nothing behind it');
      expect(File('${root.path}/$file').existsSync(), isTrue,
          reason: '${p.number} is ${p.state} and $file does not exist');
    }
    // The number the register claims: how many of the set are drawn at all.
    final drawn = SheetRegister.plates.where((p) => p.drawnBy != null).length;
    final todo = SheetRegister.plates.where((p) => p.state == PlateState.todo).length;
    expect(drawn + todo, SheetRegister.plates.length,
        reason: 'every plate is either drawn or not started; $drawn drawn and '
            '$todo not started out of ${SheetRegister.plates.length}');
  });

  // The paper and the scale are the register's, in one place: a writer that
  // prints its own sheet is a second place, and two places drift - S-03b stood
  // at 1:20 in the register and 1:50 in its writer.
  test('a plate that prints states the paper and the scale it prints at', () {
    for (final p in SheetRegister.plates) {
      final hasPaper = p.paper.trim().isNotEmpty;
      final hasScale = p.scale.trim().isNotEmpty;
      expect(hasPaper, hasScale,
          reason: '${p.number} states ${hasPaper ? 'a paper' : 'no paper'} and '
              '${hasScale ? 'a scale' : 'no scale'}: half a statement is the '
              'number a reader fills in himself');
      if (!hasPaper) {
        expect(p.drawnBy, isNull,
            reason: '${p.number} is drawn and does not say what it prints on');
        continue;
      }
      // A composed plate is held to the register's sheet by its own test; the
      // ones that still print their own page carry what that page says.
      if (!p.composed) continue;
      expect(SheetRegister.sheetPaperOf(p.number), isNotNull,
          reason: '${p.number} prints on "${p.paper}", which is not a sheet this '
              'set has');
      // A scale is a ratio a man finds on his rule, or the statement that there
      // is none.
      expect(p.scale == SheetFrame.noScale || RegExp(r'^1:\d+$').hasMatch(p.scale),
          isTrue,
          reason: '${p.number} states the scale "${p.scale}"');
    }
  });

  test('the register names a sheet this set has', () {
    const known = {
      'A1': (841.0, 594.0),
      'A1 portrait': (594.0, 841.0),
      'A2': (594.0, 420.0),
      'A2 portrait': (420.0, 594.0),
      'A3': (420.0, 297.0),
      'A3 portrait': (297.0, 420.0),
      'A4': (210.0, 297.0),
    };
    for (final p in SheetRegister.plates.where((p) => p.paper.trim().isNotEmpty)) {
      // 'A2' and 'A2 landscape' are the same sheet; the register may say either.
      final want = known[p.paper.trim().replaceAll(' landscape', '')];
      expect(want, isNotNull, reason: '${p.number} prints on "${p.paper}"');
      final paper = SheetRegister.sheetPaperOf(p.number)!;
      expect(paper.widthMm, closeTo(want!.$1, 0.5),
          reason: '${p.number} is registered as ${p.paper}');
      expect(paper.heightMm, closeTo(want.$2, 0.5),
          reason: '${p.number} is registered as ${p.paper}');
    }
  });

  // The register states what a plate should print on and what it does print on.
  // One number with a flag beside it that knows better is a register that lies:
  // S-03b stood at A1/1:20 while its writer printed A3/1:50, and nothing on the
  // sheet said so. When the two part, this fails.
  test('what a plate should print on is what it prints on', () {
    for (final p in SheetRegister.plates.where((p) => p.drawnBy != null)) {
      expect(p.paperActual.trim(), isNotEmpty,
          reason: '${p.number} is drawn and does not say what it prints on today');
      expect(p.scaleActual.trim(), isNotEmpty,
          reason: '${p.number} is drawn and does not say what scale it prints at '
              'today');
      expect(p.paperActual.trim(), p.paper.trim(),
          reason: '${p.number} should print on ${p.paper} and prints on '
              '${p.paperActual}');
      expect(p.scaleActual.trim(), p.scale.trim(),
          reason: '${p.number} should print at ${p.scale} and prints at '
              '${p.scaleActual}');
    }
  });

  // S-00 is a plate of the set: it prints on the register's sheet, inside the
  // set's frame, and states no scale - a cover with a scale is a cover a reader
  // looks for a drawing on.
  test('S-00 is composed on the register\'s sheet', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final entry = SheetRegister.byNumber('S-00')!;
    final paper = SheetRegister.sheetPaperOf('S-00')!;
    final view = SheetRegister.coverSheet(
      project: 'Test building',
      date: DateTime(2026, 12, 28),
    );
    final title = SheetFrame.arabicOf('COVER AND INDEX') ?? 'COVER AND INDEX';
    final frame = SheetFrame(
      paper: paper,
      title: title,
      number: 'S-00',
      scale: SheetFrame.noScale,
      project: 'Test building',
      date: DateTime(2026, 12, 28),
      level: 'GROUND',
      language: SheetLanguage.arabic,
      scheduleColumnMm: 0,
      notes: const ['كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.'],
    );
    final composer = SheetComposer(frame: frame)
      ..place(view, label: title, scale: null);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-00.pdf').writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('S-00 plate: ${paper.widthMm}x${paper.heightMm} at '
        '${SheetFrame.noScale}, fill ${(composer.fillLong * 100).toStringAsFixed(0)}% '
        'x ${(composer.fillShort * 100).toStringAsFixed(0)}%');
    expect(entry.composed, isTrue,
        reason: 'the register does not say the cover is composed');
  });
}
