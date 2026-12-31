import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';

import 'dxf_guard.dart';

// The header and the row have to be laid out by one measure. At a fixed pitch
// the four English headers fit and the Arabic ones do not - "طول القص" is 20 mm
// at the height the schedule is set in - so the Arabic header ran into its
// neighbour and the count's word stood over the cut's number. A man takes a
// length off this table; the word over a number is what tells him which number
// it is.
//
// The test reads the written plate, not the layout function: what matters is
// where the words land on the paper.
void main() {
  const capInput = PileCapInput(
    exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20);

  List<DxfText> plate(SheetLanguage language) {
    final cap = PileCapDesign.tryFrom(capInput)!;
    final capResult = designPileCap(capInput)!;
    final view = PileCapDxf(
      design: cap,
      name: 'PC1',
      projectName: 'Building A',
      date: DateTime(2026, 12, 27),
      language: language,
    ).build(sheet: false);
    const notes = [
      'All dimensions in millimetres unless stated otherwise.',
      'Piles are not drawn on this sheet: the pile layout is {0}.',
    ];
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
        language: language,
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
        notes: [
          for (final n in notes)
            language == SheetLanguage.arabic ? SheetFrame.arabicOf(n) ?? n : n,
        ],
        unitsPerMm: scale.denominator,
        language: language,
      ),
      publishWithGaps: true,
    )..place(view, label: 'PILE CAP PC1', scale: scale);
    final schedule = pileCapElementSchedule(capInput, capResult);
    composer.schedule(schedule);
    expect(composer.problems, isEmpty,
        reason: 'S-05: ${composer.problems.join('; ')}');
    return readDxf(composer.build().toDxf()).texts;
  }

  /// The four words the schedule is headed with, in the plate's own language.
  List<String> heads(SheetLanguage language) => [
        language.say('MARK'),
        language.say('BAR'),
        language.say('CUT'),
        language.say('No.'),
      ];

  /// The first row's four values, as the engine hands them over.
  List<String> firstRow() {
    final schedule = pileCapElementSchedule(capInput, designPileCap(capInput)!);
    final r = schedule.rows.firstWhere((r) => r.counted);
    return [
      r.mark,
      r.barLabel,
      r.cutMm.toStringAsFixed(0),
      '${r.count}',
    ];
  }

  for (final language in [SheetLanguage.english, SheetLanguage.arabic]) {
    test('each header stands over its own column - ${language.name}', () {
      final texts = plate(language);
      final h = heads(language);
      final v = firstRow();

      double xOf(String word, List<DxfText> where) {
        final matches = where.where((t) => t.text.trim() == word).toList();
        expect(matches, isNotEmpty, reason: '"$word" is not on the plate');
        matches.sort((a, b) => a.y == b.y ? 0 : (a.y > b.y ? -1 : 1));
        return matches.first.x;
      }

      final headerY = texts.firstWhere((t) => t.text.trim() == h[3]).y;
      final headerX = [for (final word in h) xOf(word, texts)];

      // The first row: the topmost line that carries the mark, in the
      // schedule's own column, and whatever else stands on that line.
      final marks = [
        for (final t in texts)
          if (t.text.trim() == v[0] && (t.x - headerX[0]).abs() < 500) t,
      ];
      expect(marks, isNotEmpty, reason: '"${v[0]}" is not on the plate');
      final rowY = marks.map((t) => t.y).reduce((a, b) => a > b ? a : b);
      final under = [
        for (final t in texts)
          if ((t.y - rowY).abs() < 40) t,
      ];
      final valueX = [for (final value in v) xOf(value, under)];

      for (var i = 1; i < 4; i++) {
        expect(headerX[i], greaterThan(headerX[i - 1]),
            reason: 'the headers are not in the order they are read');
      }
      // A header wide enough to reach its neighbour is a header read as that
      // neighbour: the pitch has to clear the word, not just the column.
      final hHeight = texts.firstWhere((t) => t.text.trim() == h[3]).height;
      final perChar = language == SheetLanguage.arabic ? 1.0 : 0.55;
      for (var i = 1; i < 4; i++) {
        final ink = h[i - 1].length * hHeight * perChar;
        expect(headerX[i] - headerX[i - 1], greaterThan(ink),
            reason: '"${h[i - 1]}" runs into "${h[i]}": a header that overlaps '
                'the next word is a number read off the wrong column');
      }
      for (var i = 0; i < 4; i++) {
        expect(valueX[i], closeTo(headerX[i], 0.5),
            reason: '"${v[i]}" stands under "${h[i]}" on the paper: a column '
                'that names another column\'s number is a number read wrong');
      }
    });
  }

  test('the Arabic schedule has one heading, not two', () {
    final texts = plate(SheetLanguage.arabic);
    expect(
      texts.where((t) => t.text.trim() == 'BAR SCHEDULE'),
      isEmpty,
      reason: 'the English heading sat inside the Arabic one',
    );
    expect(
      texts.where((t) => t.text.trim() == SheetFrame.arabicOf('BAR SCHEDULE')),
      isNotEmpty,
    );
  });
}
