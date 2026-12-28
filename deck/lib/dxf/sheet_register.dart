import 'dart:math' as math;

import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetFrame, SheetPaper;

/// The set's plates, in the order a reader reads them: the cover, the notes, the
/// foundations and their details, then the members - plan and details together -
/// and the general bar schedule last.
///
/// One list, because the numbering has to be one thing. The numbers grew out of
/// the order the work was done in, which is why S-05 came to name both a pile
/// cap detail and a column plan, and why a note referred to S-04 before S-04
/// existed. A register read by the plates, by the cover and by the tests cannot
/// drift from any of them.
enum PlateState { done, partial, todo }

class PlateEntry {
  const PlateEntry({
    required this.number,
    required this.title,
    required this.titleAr,
    required this.state,
    this.drawnBy,
    this.paper = '',
    this.scale = '',
    this.paperActual = '',
    this.scaleActual = '',
    this.composed = false,
    this.decision = '',
  });

  /// S-00, S-03a, S-11: the number on the sheet.
  final String number;
  final String title;
  final String titleAr;
  final PlateState state;

  /// The file that draws this plate, relative to the package root, or null
  /// while nothing draws it.
  ///
  /// The state above is written by hand and the drawing is not: a state that
  /// says 'done' over a plate no file draws is a sheet that reads as finished
  /// and is not, which is the fault this whole register exists to stop. The test
  /// holds the two together - a plate that is not todo names a file that exists,
  /// and a plate that names a file is not todo - so the mark cannot outlive the
  /// drawing or run ahead of it.
  final String? drawnBy;

  /// What it prints on, and at what scale, once it has been drawn: blank while
  /// the plate is a plan rather than a sheet.
  ///
  /// The register is the one place these are decided. A writer that prints its
  /// own sheet is a second place, and two places drift: S-03b stood at 1:20 here
  /// and at 1:50 in its writer. The five writers that still print their own
  /// sheet - S-03a, S-03b, S-09, S-10, S-11 - are marked [composed] false, and
  /// the values below are what their own sheet says until each is composed on
  /// the sheet this register names.
  final String paper;
  final String scale;

  /// What the plate prints on today, which is not always [paper]: a writer that
  /// lays out its own page prints its own sheet whatever this register says, and
  /// a register that states one number while the code produces another is a
  /// register that lies - even when a flag inside it knows better.
  ///
  /// Both are kept, and a test fails when they part: the drift is then in the
  /// register itself, where a reader sees it, and not in a flag only the code
  /// reads.
  final String paperActual;
  final String scaleActual;

  /// The decision behind a number in this register, when the number was changed
  /// and a reader would otherwise see only the result.
  ///
  /// A register edited to match what happened records the outcome, not the
  /// intention, and then nobody knows the plate was meant to be something else.
  /// The line is read on review, so it names what was wrong with the old value.
  final String decision;

  /// Whether the plate is composed through the sheet composer - frame, title
  /// block, notes, one stated scale - rather than printed by a writer that lays
  /// out its own page. Only a composed plate can be held to the register's sheet
  /// by a test; the others are the work left.
  final bool composed;
}

class SheetRegister {
  const SheetRegister._();

  /// The paper the cover prints on, read from the register like every other
  /// plate's: a writer that prints its own sheet is a second place.
  static SheetPaper get coverPaper =>
      sheetPaperOf('S-00') ?? SheetPaper.a3;

  static const List<PlateEntry> plates = [
    PlateEntry(
      number: 'S-00',
      title: 'Cover and index',
      titleAr: 'الغلاف والفهرس',
      state: PlateState.done,
      drawnBy: 'lib/dxf/sheet_register.dart',
      // A3, not A1. The index is a table of fourteen rows and it printed 43%
      // of an A1 across and 81% down once its columns were measured instead of
      // guessed: half the sheet was white, and a sheet half white reads as work
      // that stopped. On A3 the same table fills the paper it is printed on.
      paper: 'A3 portrait',
      // An index is not a drawing at a ratio: the block says so and the label
      // carries no scale.
      scale: SheetFrame.noScale,
      paperActual: 'A3 portrait',
      scaleActual: 'N/A',
      composed: true,
      decision: 'S-00 moved from A1 to A3 portrait when the index\'s columns '
          'were measured: fourteen rows filled 43% of an A1 across and the '
          'paper was half white. A3 portrait is the paper the table fills - '
          '93% across, 96% down.',
    ),
    PlateEntry(
      number: 'S-01',
      title: 'General notes',
      titleAr: 'ملاحظات عامة',
      // A notes sheet carries no drawing and no scale: a note sheet with a
      // scale is a note sheet a reader looks for a drawing on. Every note is a
      // dictionary key, and none of them cites a clause - a clause number here
      // is a promise that this set applied it, and no test holds that promise.
      state: PlateState.partial,
      drawnBy: 'lib/dxf/general_notes_dxf.dart',
      paper: 'A1',
      scale: 'N/A',
      paperActual: 'A1',
      scaleActual: 'N/A',
      composed: true,
    ),
    PlateEntry(
      number: 'S-02',
      title: 'Foundation plan',
      titleAr: 'مسقط الأساسات',
      state: PlateState.done,
      drawnBy: 'lib/dxf/foundation_plan_dxf.dart',
      paper: 'A1',
      scale: '1:50',
      paperActual: 'A1',
      scaleActual: '1:50',
      composed: true,
    ),
    PlateEntry(
      number: 'S-03a',
      title: 'Combined footing details',
      titleAr: 'تفاصيل القاعدة المشتركة',
      state: PlateState.done,
      drawnBy: 'lib/dxf/combined_footing_dxf.dart',
      paper: 'A1 portrait',
      scale: '1:20',
      paperActual: 'A1 portrait',
      scaleActual: '1:20',
      composed: true,
    ),
    PlateEntry(
      number: 'S-03b',
      title: 'Pile cap details',
      titleAr: 'تفاصيل قاعدة الخازوق',
      state: PlateState.done,
      drawnBy: 'lib/dxf/pile_cap_dxf.dart',
      paper: 'A1',
      scale: '1:20',
      composed: true,
      paperActual: 'A1',
      scaleActual: '1:20',
    ),
    PlateEntry(
      number: 'S-04',
      title: 'Pile layout',
      titleAr: 'توزيع الخوازيق',
      // Partial, and it says so on its face: a pad whose cap design is not in
      // the project prints "not stated" and is named in the writer's
      // `unverified`. The plate draws the decision; it does not make one.
      state: PlateState.partial,
      drawnBy: 'lib/dxf/pile_layout_dxf.dart',
      paper: 'A1',
      scale: '1:25',
      paperActual: 'A1',
      scaleActual: '1:25',
      composed: true,
      decision: 'Drawn at 1:50 first, which is a sheet scale and not a drawing '
          'one: a 2400 mm pad prints 48 mm and a 600 mm pile 12 mm, and no man '
          'sets a pile out from that. Changed to 1:25 on 28 December 2026 (the smallest scale at which a 600 mm pile is 24 mm on paper and the plan still fits the A1 drawing area with its grid bubbles) - the '
          'scale follows the subject, not the paper.',
    ),
    PlateEntry(
      number: 'S-05',
      title: 'Column plan',
      titleAr: 'مسقط الأعمدة',
      state: PlateState.done,
      drawnBy: 'lib/dxf/column_plan_dxf.dart',
      // A1, because 1:50 is what a column plan is read at and it does not fit
      // A2: the view runs 141 units past the A2 cell's foot, and the next step
      // on the ladder is 1:100, which is a key plan and not a setting-out plan.
      // The scale follows the subject; the paper follows the scale.
      paper: 'A1',
      scale: '1:50',
      paperActual: 'A1',
      scaleActual: '1:50',
      composed: true,
      decision: 'S-05 stays on A1 at 1:50 although it fills 46% x 61%: at 1:50 '
          'the plan does not fit A2, and the ladder step above it is 1:100. The '
          'scale is what a column plan is set out from, so the paper is A1.',
    ),
    PlateEntry(
      number: 'S-06',
      title: 'Column details',
      titleAr: 'تفاصيل الأعمدة',
      state: PlateState.done,
      drawnBy: 'lib/dxf/column_details_dxf.dart',
      paper: 'A2 portrait',
      scale: '1:5',
      paperActual: 'A2 portrait',
      scaleActual: '1:5',
      composed: true,
    ),
    PlateEntry(
      number: 'S-07',
      title: 'Beam plan',
      titleAr: 'مسقط الكمرات',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-08',
      title: 'Beam details',
      titleAr: 'تفاصيل الكمرات',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-09',
      title: 'Slab plan',
      titleAr: 'مسقط البلاطات',
      state: PlateState.partial,
      drawnBy: 'lib/dxf/slab_dxf.dart',
      paper: 'A3 portrait',
      // 1:20, not 1:10: with the words measured instead of estimated the view
      // no longer fits A3 portrait at 1:10, and the ladder step that does is
      // 1:20. The register follows what the plate prints.
      scale: '1:20',
      paperActual: 'A3 portrait',
      scaleActual: '1:20',
      composed: true,
      decision: 'The scale was 1:50, which is what the writer printed on its own '
          '420x297 page: on A3 that prints the 1500 mm strip 30 mm long, and no '
          'bar spacing can be read from it. Changed to 1:10 on 28 December 2026 '
          'when the plate was composed - the drawing needed it, the sheet did '
          'not change.',
    ),
    PlateEntry(
      number: 'S-10',
      title: 'Stair plan and section',
      titleAr: 'مسقط وقطاع السلم',
      state: PlateState.done,
      drawnBy: 'lib/dxf/stair_dxf.dart',
      paper: 'A2',
      // 1:25, not 1:20: at 1:20 the stair's own words no longer fit the cell
      // once the words are measured instead of estimated, and 1:25 is the
      // ladder step that does. The scale follows the subject, and the subject
      // on this sheet is a stair of two flights.
      scale: '1:25',
      paperActual: 'A2',
      scaleActual: '1:25',
      composed: true,
      decision: 'S-10 moved from 1:20 to 1:25 when the text measure replaced '
          'the 0.7 em estimate: the measured words made the view wider and '
          '1:20 no longer fitted the A2 the register names.',
    ),
    PlateEntry(
      number: 'S-11',
      title: 'Wall details',
      titleAr: 'تفاصيل الحوائط',
      state: PlateState.done,
      drawnBy: 'lib/dxf/wall_dxf.dart',
      paper: 'A1 portrait',
      scale: '1:10',
      paperActual: 'A1 portrait',
      scaleActual: '1:10',
      composed: true,
    ),
    PlateEntry(
      number: 'S-12',
      title: 'General bar schedule',
      titleAr: 'جدول حديد التسليح العام',
      // The column bars are in it; the beam rows wait on the beam design, and
      // the plate says so on its own face. A schedule short of a member is a
      // partial schedule, not a done one.
      state: PlateState.partial,
      drawnBy: 'lib/dxf/bar_schedule_dxf.dart',
      paper: 'A2 landscape',
      scale: '1:20',
      paperActual: 'A2 landscape',
      scaleActual: '1:20',
      composed: true,
    ),
  ];

  /// The plate a number names, or null when the number is not in the set. A
  /// reference that resolves to null is a note pointing at nothing.
  static PlateEntry? byNumber(String number) {
    final n = number.trim();
    for (final p in plates) {
      if (p.number == n) return p;
    }
    return null;
  }

  /// Every plate number a sentence mentions, in the order they appear: the
  /// numbers a note carries, so a test can hold each of them to the register.
  static List<String> referencesIn(String text) {
    final out = <String>[];
    for (final m in RegExp(r'\bS-\d{2}[a-z]?\b').allMatches(text)) {
      final n = m.group(0)!;
      if (!out.contains(n)) out.add(n);
    }
    return out;
  }

  /// What a row calls the plate: its two names, and nothing about its state.
  /// The state is a column of its own, because a mark set inside the name reads
  /// as part of the name.
  static String rowName(PlateEntry p) => '${p.titleAr}   ·   ${p.title}';

  /// The mark a plate's state gets in the index, in one word, or '' when the
  /// plate is done.
  ///
  /// Two words and not one, because the two states are two things: a plate
  /// nobody has started, and a plate that has been started and does not carry
  /// what it promises. One word for both would leave a reader looking for a
  /// difference that is not there - and the index line says what each means.
  /// What the cover says about a plate.
  ///
  /// The state comes from whether the plate is **composed**, not from whether a
  /// file draws it: a drawer is not a plate. S-02 and S-05 had a writer and no
  /// composed sheet, and the cover marked them done - a customer reading the
  /// index counted twelve plates and was handed eight. A count that counts what
  /// exists instead of what is missing is the fault this whole register exists
  /// to stop.
  static String stateMark(PlateEntry p) {
    // Formal Arabic, because this is printed: a plate goes to a site engineer
    // and a contractor, and a colloquial line on a construction document reads
    // as a draft. The app's own words may stay as the man speaks them; the
    // paper's may not.
    if (p.drawnBy == null) return 'لم تُنشأ';
    if (!p.composed) return 'لم تُجمَّع';
    if (p.state == PlateState.partial) return 'لم تكتمل';
    return 'تم';
  }

  /// How many of the set are composed, and the sentence the cover prints.
  static int get composedCount => plates.where((p) => p.composed).length;

  /// The index as it prints on the cover: one row per plate, from this list and
  /// nothing typed by hand. A hand-kept index is wrong from the first plate that
  /// changes.
  static List<String> indexRows() => [
        for (final p in plates) '${p.number}  ${rowName(p)}',
      ];

  /// The index as a drawing: the cover's table, drawn from [plates].
  static DxfDocument coverSheet({
    required String project,
    required DateTime date,
    double textHeightMm = 240,
    double rowMm = 520,
  }) {
    final doc = DxfDocument(
      title: 'COVER AND INDEX',
      paperWidthMm: coverPaper.widthMm,
      paperHeightMm: coverPaper.heightMm,
    );
    // The columns are as wide as what stands in them, not as wide as the paper:
    // a state printed at the far edge of A1 sat 30 cm from the name it belongs
    // to, and a mark a man has to travel to is a mark he matches to the wrong
    // row. Number, then the two names, then the state, each one air behind the
    // widest word it holds.
    // The width comes from the document's one measure, never from an advance
    // guessed here: the index rows print at 0.33 em a letter in this font, and
    // the guess that stood here - 0.62 for Latin and 1.0 for Arabic - laid the
    // state column a third of a sheet past the last name.
    double widthOf(String s, double h) => DxfDocument.widthOfText(s, h);
    final titleX = plates
            .map((p) => widthOf(p.number, textHeightMm))
            .reduce(math.max) +
        textHeightMm * 1.4;
    final nameW = plates
        .map((p) => widthOf(rowName(p), textHeightMm))
        .reduce(math.max);
    final markX = titleX + nameW + textHeightMm * 9.0;
    final markW = plates
        .map((p) => widthOf(stateMark(p), textHeightMm * 0.85))
        .reduce(math.max);
    // The rule covers the table, and the table is as wide as its widest word:
    // a key line that runs past the rule makes the block's extent wider than
    // its table, and a block centred on that extent stands left of the middle
    // of the sheet.
    const keyLines = [
      'لم تُنشأ: لا رسمة بعد',
      'لم تُجمَّع: الرسمة موجودة واللوحة لا',
      'لم تكتمل: بُدئت ولم تنتهِ',
    ];
    final keyW = keyLines
        .map((k) => widthOf(k, textHeightMm * 0.9))
        .reduce(math.max);
    // The rule is the block's right edge, and the marks are set against it: a
    // state column left-aligned inside its column left the block's ink short of
    // the rule by the widest mark, and the block - centred on its full extent,
    // rule and all - printed with its text 12 mm off the middle of the sheet.
    final markRight = markX + markW;
    final ruleRight = math.max(markRight + textHeightMm * 0.5, keyW);

    var y = 7000.0;
    doc.text(project, x: 0, y: y, heightMm: textHeightMm * 1.6, layer: 'title');
    y -= textHeightMm * 2.4;
    // The heading is in the sheet's language, like everything else on it: an
    // English heading alone on an Arabic cover is a word the reader has to
    // translate before he can use the page.
    doc.text(SheetFrame.arabicOf('INDEX') ?? 'INDEX',
        x: 0, y: y, heightMm: textHeightMm, layer: 'title');
    // What the marks mean, under the heading: a mark nobody can look up is a
    // word the reader has to guess at.
    y -= textHeightMm * 1.9;
    // The key is three lines, one per mark, and not one long sentence: written
    // as one line it ran wider than the table under it, and the block - centred
    // on its own widest ink - stood 40 mm left of the middle of the sheet with
    // the key reaching past the table's rule.
    for (final line in keyLines) {
      doc.text(line,
          x: 0, y: y, heightMm: textHeightMm * 0.9, layer: 'text');
      y -= textHeightMm * 1.05;
    }
    y -= textHeightMm * 0.05;
    // A rule above the index and one under it: the block is a table, and the
    // rule under it is also the room the view's label needs - a label set on the
    // last row reads as a row.
    doc.line(0, y, ruleRight, y, layer: 'title');
    final tableTop = y;
    y -= rowMm;
    for (final p in plates) {
      doc.text(p.number, x: 0, y: y, heightMm: textHeightMm, layer: 'text');
      doc.text(rowName(p),
          x: titleX, y: y, heightMm: textHeightMm, layer: 'text');
      final mark = stateMark(p);
      if (mark.isNotEmpty) {
        doc.text(mark,
            x: markRight,
            y: y,
            heightMm: textHeightMm * 0.85,
            layer: 'text',
            align: DxfAlign.right);
      }
      y -= rowMm;
    }
    doc.line(0, y, ruleRight, y, layer: 'title');
    // The state column is ruled off from the names. A mark standing at the end
    // of a row with nothing between it and the names reads as belonging to the
    // row above it, and a man counting rows matches it to the wrong plate.
    doc.line(markX - textHeightMm * 0.9, tableTop, markX - textHeightMm * 0.9, y,
        layer: 'title');
    return doc;
  }

  /// The sheet a plate prints on, read from the register's own word for it.
  ///
  /// The register is the one place a plate's paper and scale are decided: a
  /// writer that prints its own sheet is a second place, and two places drift -
  /// S-03b stood at 1:20 in the register and 1:50 in its writer. A caller that
  /// composes a plate asks here.
  static SheetPaper? sheetPaperOf(String number) {
    final p = byNumber(number);
    if (p == null) return null;
    return switch (p.paper.trim().toLowerCase()) {
      'a1' => SheetPaper.a1,
      'a1 landscape' => SheetPaper.a1,
      'a1 portrait' => SheetPaper.a1Portrait,
      'a2' => SheetPaper.a2,
      'a2 landscape' => SheetPaper.a2,
      'a2 portrait' => SheetPaper.a2Portrait,
      'a3' => SheetPaper.a3,
      'a3 landscape' => SheetPaper.a3,
      'a3 portrait' => SheetPaper.a3Portrait,
      'a4' => SheetPaper.a4,
      _ => null,
    };
  }
}
