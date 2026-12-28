import 'dart:math' as math;

import '../l10n/l10n.dart' show translations;
import '../report/doc_l10n.dart' show DocLang, docTrf;
import '../report/identity.dart';
import 'dxf_document.dart';

// The sheet a drawing is presented on: the paper, the frame, the title block,
// the notes at the foot, the scale cell and the column the bar schedule sits in.
//
// It is a unit of its own, drawn on DxfDocument and nothing else, so it can be
// composed under whatever assembler this tree settles on: the assembler places
// views in [drawingArea], and this file draws everything around them. It carries
// no element geometry and no numbers of its own beyond the paper and the block
// layout.
//
// The sheet is drawn in model units, not in paper millimetres: one paper
// millimetre is [unitsPerMm] units, and [unitsPerMm] is the scale the plate is
// plotted at. A plate drawn in paper millimetres is a plate whose dimensions
// measure the paper: a 3000 mm flight came out 60 units long with "3000" written
// over it, so the number on the sheet and the number AutoCAD measures were two
// different numbers, and the sheet was the one that was wrong. At 1:50 the same
// flight is 3000 units with 3000 written on it, and the layout prints it at 1:50
// because that is what the viewport is set to.
//
// One language per line, Latin: a DXF text entity is one run, and the Arabic
// half of a plate is the assembler's to shape. Every field here is a value the
// caller hands in; a field the caller has no value for prints as a named gap,
// never as a blank a reader fills in himself.

/// The papers a set is printed on, in millimetres. A set is folded, filed and
/// printed at one size, so the paper is chosen once for the set and every sheet
/// follows it.
enum SheetPaper {
  a4(210, 297),
  a3(420, 297),
  a2(594, 420),
  a1(841, 594),

  /// The same papers stood on end. A tall drawing - a wall elevation with its
  /// notes under it, a stair with two sections - fills a portrait sheet and
  /// wastes half of a landscape one: measured on this set, the wall filled 33%
  /// of an A3 across and 94% down, and 68% of an A2 across when it was stood up.
  a3Portrait(297, 420),
  a2Portrait(420, 594),
  a1Portrait(594, 841);

  const SheetPaper(this.widthMm, this.heightMm);

  final double widthMm;
  final double heightMm;

  /// The frame's inset from the paper's edge, mm. Ten at the edge is the margin
  /// a printer can hold and a filer can punch; the drawing area starts inside
  /// it, and nothing is placed on the margin.
  static const double marginMm = 10;
}

/// The scales a shop drawing is plotted at. A detail that does not fit one of
/// these is drawn at the next one down, never at the number the fit produced: a
/// sheet at 1:37.4 is a sheet nobody can measure off.
enum SheetScale {
  s1to1(1, '1:1'),
  s1to2(2, '1:2'),
  s1to5(5, '1:5'),
  s1to10(10, '1:10'),
  s1to20(20, '1:20'),
  s1to25(25, '1:25'),
  s1to50(50, '1:50'),
  s1to100(100, '1:100'),
  s1to200(200, '1:200');

  const SheetScale(this.denominator, this.label);

  final double denominator;
  final String label;

  /// The smallest standard scale that fits [mmOnPaper] into [mmAvailable].
  /// Returns null when even the largest denominator is too big, so the caller
  /// says the view does not fit rather than shrinking it to nothing.
  static SheetScale? fit(double mmOnPaper, double mmAvailable) {
    if (mmOnPaper <= 0 || mmAvailable <= 0) return null;
    final need = mmOnPaper / mmAvailable;
    for (final s in values) {
      if (s.denominator >= need) return s;
    }
    return null;
  }
}

/// One line of the title block: the label and the value, or the gap.
class SheetField {
  const SheetField(this.label, this.value);
  final String label;

  /// Null is a value the caller does not hold. It prints as the label and
  /// "not stated", because a blank cell on a drawing is a cell somebody fills
  /// in by guess.
  final String? value;

  String get line => '$label: ${value ?? 'not stated'}';
}

/// The sheet around the drawing.
class SheetFrame {
  const SheetFrame({
    required this.paper,
    required this.title,
    required this.number,
    required this.scale,
    this.project,
    this.revision = 'A',
    this.language = SheetLanguage.english,
    this.date,
    this.level,
    this.notes = const [],
    this.scheduleColumnMm = 76,
    this.unitsPerMm = 1,
  });

  final SheetPaper paper;

  /// What the sheet is: FOUNDATION PLAN, COLUMN DETAILS, and so on.
  final String title;

  /// The sheet's number in the set: S-02.
  final String number;

  /// The scale the views are plotted at, as the drawing states it.
  final String scale;

  /// What a plate states when it has no scale at all.
  ///
  /// The cover is an index: it is text, not a drawing at a ratio, and a block
  /// that says 1:50 over it claims a measurement the sheet does not have. The
  /// block prints this in the scale cell and the view's label carries no ratio,
  /// so nothing on the plate says a scale it was not drawn at.
  static const String noScale = 'N/A';

  final String? project;
  final String revision;
  final DateTime? date;

  /// The level the drawing sits at, from the project's survey. Null when the
  /// project has not given one.
  final String? level;

  /// The notes at the foot of the sheet, one per line, already written.
  final List<String> notes;

  /// The column the bar schedule is laid into, mm, along the right edge. The
  /// caller fills it; this file only reserves it, because a schedule laid over a
  /// drawing is two documents on one page.
  ///
  /// Zero on a plate that carries no schedule, which is the cover: a column
  /// headed BAR SCHEDULE standing over nothing reads as a schedule that did not
  /// arrive, and the sheet is asked to say what it has.
  final double scheduleColumnMm;

  /// Model units in one paper millimetre: the plate's plot scale. 1 draws the
  /// sheet in paper millimetres, which is only right for a sheet nothing is
  /// measured off; 50 draws an A3 as 21000 x 14850 units, so the drawing inside
  /// it is 1:1 and its dimensions measure what they print.
  final double unitsPerMm;

  /// The same sheet with another stated scale. A plate with one view has one
  /// scale, and the block has to state the one the view is drawn at: the caller
  /// asks the composer which scale that is and stamps it here before drawing.
  SheetFrame copyWith({String? scale, double? unitsPerMm}) => SheetFrame(
    paper: paper,
    title: title,
    number: number,
    scale: scale ?? this.scale,
    project: project,
    revision: revision,
    date: date,
    level: level,
    notes: notes,
    scheduleColumnMm: scheduleColumnMm,
    unitsPerMm: unitsPerMm ?? this.unitsPerMm,
  );

  /// The paper's width and height in model units.
  double get widthUnits => paper.widthMm * unitsPerMm;
  double get heightUnits => paper.heightMm * unitsPerMm;

  double get widthMm => paper.widthMm;
  double get heightMm => paper.heightMm;

  /// Paper millimetres to model units.
  double u(double mm) => mm * unitsPerMm;

  double get _m => u(SheetPaper.marginMm);

  /// The rectangle the views go in, in model units: inside the frame, above the
  /// notes and the title block, and left of the schedule column.
  ({double left, double bottom, double right, double top}) get drawingArea {
    // Six millimetres of air above the notes: a view that fills its cell puts
    // its own label on the band's edge without it, and a label on top of the
    // word NOTES is a label nobody reads.
    final blockTop = _m + u(_blockMm) + notesHeightMm +
        (notes.isEmpty ? 0 : u(notesAirMm));
    return (
      left: _m,
      bottom: blockTop,
      right: widthUnits - _m - u(scheduleColumnMm),
      top: heightUnits - _m,
    );
  }

  /// The column the bar schedule is laid into, in model units.
  ({double left, double bottom, double right, double top}) get scheduleArea {
    return (
      left: widthUnits - _m - u(scheduleColumnMm),
      bottom: _m,
      right: widthUnits - _m,
      top: heightUnits - _m,
    );
  }

  /// Which language this plate is drawn in.
  ///
  /// One design is drawn twice: the paper that goes to the site and the DXF
  /// that goes to AutoCAD. AutoCAD breaks the Arabic encoding - a decision
  /// already taken - so the DXF is always English, and the paper carries both
  /// languages, the Arabic first and the English smaller under it.
  ///
  /// It is a parameter and never a test inside the drawing code: a caller that
  /// forgets it gets English, which is the safe direction, and the DXF export
  /// cannot pick up Arabic from whatever the app is set to.
  final SheetLanguage language;

  bool get _bothLanguages => language == SheetLanguage.arabic;

  /// The Arabic twin of an English string the plate carries, or null when the
  /// dictionary has none.
  ///
  /// Read from [translations] and not through `tr()`: `tr()` answers in the
  /// app's chosen language, and a plate carries both languages at once - the
  /// Arabic first, the English smaller under it - whatever the screen is set
  /// to. A key the dictionary does not hold yet prints English only, and the
  /// test below names it, so a plate never invents an Arabic word of its own.
  static String? arabicOf(String en) => translations[en];

  static const double _titleBlockHeightMm = 70;

  /// The title block's height when the plate carries both languages: every row
  /// holds two lines instead of one, so the block holds two lines' worth of
  /// rows. Main's rule, and the reason the Rev and Date cells read as one line
  /// squeezed into another.
  static const double _titleBlockHeightBilingualMm = 78;

  /// The block's height for a language, and the number the composer measures a
  /// page against: the taller of the two, so a page that fits the bilingual
  /// block fits the English one as well.
  static const double blockHeightMm = _titleBlockHeightBilingualMm;

  double get _blockMm => _bothLanguages
      ? _titleBlockHeightBilingualMm
      : _titleBlockHeightMm;
  static const double _noteLineMm = 6.4;

  /// Air between the drawing area's foot and the notes band, mm. The composer
  /// adds the same number when it measures a plate, so the page it chooses and
  /// the page it draws are the same page.
  static const double notesAirMm = 4;

  /// How tall the notes at the foot are, in model units, measured from the lines
  /// they actually wrap to.
  ///
  /// It is measured rather than fixed because the drawing area starts above it:
  /// a band assumed to be no height puts a view's last dimension on top of note
  /// 3. The lines are the same ones [_notes] draws, from the same wrap.
  double get notesHeightMm {
    if (notes.isEmpty) return 0;
    final lines = _noteLines();
    // The heading is two lines on a plate that carries both languages, and the
    // band it needs grows with it: a heading counted as one line put NOTES on
    // top of note 1.
    final heading = _bothLanguages ? 7.6 : 0.0;
    return u(10 + heading + lines.length * _noteLineMm + 4);
  }

  /// Draws the paper, the frame, the title block, the notes and the scale cell.
  /// Nothing is drawn outside the paper.
  void draw(DxfDocument doc) {
    final w = widthUnits, h = heightUnits;

    doc.layer(frameLayer, kDxfBlack, lineWeightMm: 0.50);
    doc.layer(textLayer, kDxfBlack, lineWeightMm: 0.25);

    // The paper's edge, and the frame inside it. Two lines, because a sheet is
    // trimmed to the outer one and read to the inner one.
    doc.rect(0, 0, w, h, layer: frameLayer);
    // The inner frame is inset by the margin on all four sides: written as
    // w - _m it ran from the margin to the paper's edge, so its top and right
    // sides sat on the trim line and the sheet read as framed on two sides.
    doc.rect(_m, _m, w - 2 * _m, h - 2 * _m, layer: frameLayer);

    _titleBlock(doc);
    _notes(doc);
    _scheduleColumn(doc);
  }

  /// Where the title block stands on the paper: the corner a man signs. One
  /// source for the block's place, so the composer can put the sheet's own
  /// warnings above it without measuring the block a second time.
  ({double left, double bottom, double width, double height})
      get titleBlockArea {
    final blockW = math.min(u(190), widthUnits - 2 * _m - u(scheduleColumnMm));
    return (
      left: widthUnits - _m - blockW,
      bottom: _m,
      width: blockW,
      height: u(_blockMm),
    );
  }

  void _titleBlock(DxfDocument doc) {
    final b = titleBlockArea;
    // In the right corner, on every plate: the block a man signs is the corner
    // he looks at, and the sheet that put it on the left is a sheet he reads
    // twice to find it.
    final blockW = b.width;
    final left = b.left;
    final bottom = b.bottom;
    final top = bottom + b.height;

    doc.rect(left, bottom, blockW, u(_blockMm), layer: frameLayer);

    // The title in a band across the top of the block: what a man reads from
    // across the table before he reads anything else.
    // Nineteen, not sixteen: at 5.2 mm on a 16 mm band the Arabic title's own
    // descenders crossed the rule under it, and a title with a line through its
    // tail reads as a mistake.
    final titleRule = top - u(19);
    doc.line(left, titleRule, left + blockW, titleRule, layer: frameLayer);
    final titleAr = arabicOf(title);
    if (_bothLanguages && titleAr != null) {
      // Two lines need the height of two lines: at 6 mm on a 16 mm band the
      // Arabic's own top crossed the block's edge, so the pair is 5.2 over 3.0
      // with a millimetre of air between them.
      doc.text(titleAr,
          x: left + u(3), y: titleRule + u(12.6), heightMm: u(5.2), layer: textLayer);
      doc.text(title,
          x: left + u(3), y: titleRule + u(4.6), heightMm: u(3.0), layer: textLayer);
    } else if (title.runes.any((r) => r >= 0x0600 && r <= 0x06FF)) {
      // An Arabic title handed in already translated: it needs the Arabic
      // baseline, not the Latin one. Set on the Latin line its descenders went
      // through the rule under it, which is what a title with a line through its
      // tail looked like on the cover.
      doc.text(title,
          x: left + u(3),
          y: titleRule + u(12.6),
          heightMm: u(5.2),
          layer: textLayer);
    } else {
      doc.text(title,
          x: left + u(3), y: titleRule + u(5), heightMm: u(6), layer: textLayer);
    }

    // Four rows under it, and a bar at the foot for the maker and the code.
    // The rules are drawn first and every value is placed inside a cell of
    // them: a value that lands on a rule is a value nobody reads, which is what
    // the block did when the rows and the cell lines were counted separately.
    final rowsTop = titleRule;
    final rowsBottom = bottom + u(8);
    final rowH = (rowsTop - rowsBottom) / 4;
    for (var i = 1; i < 4; i++) {
      final y = rowsTop - rowH * i;
      doc.line(left, y, left + blockW, y, layer: frameLayer);
    }
    final mid = left + blockW / 2;
    // The divider only between the rows that carry two values: the project and
    // the level are one long value each.
    doc.line(mid, rowsTop - rowH * 2, mid, rowsBottom, layer: frameLayer);

    // Every row is two lines: the Arabic on the row's upper line, the English
    // under it at two thirds the height. Two text entities, never one line, so
    // the guard that reads each line for a single language still passes.
    void value(String s, double x, double rowTop, {String? ar}) {
      final a = _bothLanguages ? (ar ?? arabicOf(s)) : null;
      if (a != null) {
        // The Arabic sits on the row's upper line and the English on the lower
        // one, both measured from the row's own height so neither line crosses
        // the rule under it: 0.36 of the row for the Arabic's baseline, 0.84 for
        // the English's, and the English's top stays inside the row.
        final rowMm = rowH / u(1);
        doc.text(a,
            x: x,
            y: rowTop - u(rowMm * 0.36),
            heightMm: u(rowMm * 0.30),
            layer: textLayer);
        doc.text(s,
            x: x,
            y: rowTop - u(rowMm * 0.84),
            heightMm: u(rowMm * 0.19),
            layer: textLayer);
      } else {
        doc.text(s,
            x: x, y: rowTop - u(7.5), heightMm: u(3.6), layer: textLayer);
      }
    }

    // The rows are counted from the title rule down: row one starts at the
    // rule, and the fourth row's top is three rows under it. Counting the fourth
    // from four rows down put it on the block's own bottom edge, where it read
    // as part of the maker's bar.
    // The Arabic line is the label alone and the value stands on the English
    // line under it: a label and a Latin value set in one Arabic run come out
    // glued - 'Building Aالمشروع:' - because the bidi puts the colon at the far
    // end of the line and the space with it. The label on its own line cannot
    // glue to anything.
    value(SheetField('Project', project).line, left + u(3), rowsTop,
        ar: arabicOf('Project'));
    value(SheetField('Level', level).line, left + u(3), rowsTop - rowH,
        ar: arabicOf('Level'));
    // The sheet's number is its own Latin run: inside an Arabic line the
    // hyphens of S-12-wall take the paragraph's direction and the Arabic letter
    // beside it lands in the middle of the word (S-12-وall). Two entities, and
    // the layout carries the order.
    final sheetAr = _bothLanguages ? arabicOf('Sheet') : null;
    if (sheetAr != null) {
      final rowMm = rowH / u(1);
      // The label on the right of the cell and the number on its left: an
      // Arabic cell is read from the right, and the label written first was
      // printed on the left with the value after it, so the reader met S-00
      // before the word that says it is the sheet number.
      doc.text(sheetAr,
          x: mid - u(3),
          y: rowsTop - rowH * 2 - u(rowMm * 0.36),
          heightMm: u(rowMm * 0.30),
          layer: textLayer,
          align: DxfAlign.right);
      doc.text(number,
          x: left + u(3),
          y: rowsTop - rowH * 2 - u(rowMm * 0.36),
          heightMm: u(rowMm * 0.30),
          layer: textLayer);
      doc.text('Sheet $number',
          x: left + u(3),
          y: rowsTop - rowH * 2 - u(rowMm * 0.84),
          heightMm: u(rowMm * 0.19),
          layer: textLayer);
    } else {
      value('Sheet $number', left + u(3), rowsTop - rowH * 2);
    }
    // The label alone, and the value on the English line under it, like the
    // project and the level: a Latin value set inside the Arabic run prints
    // before its own label - 'as noted المقياس' - which reads as a scale of
    // 'as noted' rather than as a scale not yet fixed.
    value('Scale $scale', mid + u(3), rowsTop - rowH * 2,
        ar: arabicOf('Scale'));
    value('Rev $revision', left + u(3), rowsTop - rowH * 3,
        ar: arabicOf('Rev'));
    // The date is its own entity: inside an Arabic line a run of digits joined
    // by hyphens takes the paragraph's direction and 2026-12-27 prints
    // 27-12-2026. Two entities, and the layout carries the order.
    final dateAr = _bothLanguages ? arabicOf('Date') : null;
    if (dateAr != null) {
      final rowMm = rowH / u(1);
      doc.text(dateAr,
          x: left + blockW - u(3),
          y: rowsTop - rowH * 3 - u(rowMm * 0.36),
          heightMm: u(rowMm * 0.30),
          layer: textLayer,
          align: DxfAlign.right);
      doc.text(_dateOnly(),
          x: mid + u(3),
          y: rowsTop - rowH * 3 - u(rowMm * 0.36),
          heightMm: u(rowMm * 0.30),
          layer: textLayer);
      doc.text(_dateLine(),
          x: mid + u(3),
          y: rowsTop - rowH * 3 - u(rowMm * 0.84),
          heightMm: u(rowMm * 0.19),
          layer: textLayer);
    } else {
      value(_dateLine(), mid + u(3), rowsTop - rowH * 3);
    }

    // The bar at the foot: what made the sheet and to what code.
    doc.line(left, rowsBottom, left + blockW, rowsBottom, layer: frameLayer);
    doc.text(
      '$kAppName   ECP 203-2025',
      x: left + u(3),
      y: bottom + u(2.4),
      heightMm: u(3.0),
      layer: textLayer,
    );
  }

  String _dateOnly() {
    final d = date;
    if (d == null) return '—';
    final y = d.year.toString().padLeft(4, '0');
    final mo = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$mo-$day';
  }

  String _dateLine() {
    final d = date;
    if (d == null) return 'Date not stated';
    final y = d.year.toString().padLeft(4, '0');
    final mo = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return 'Date $y-$mo-$day';
  }

  /// The notes as the sheet prints them: numbered, wrapped on words, one run
  /// per line. Public so the composer can measure what it is placing above.
  List<String> _noteLines() {
    final maxChars =
        ((widthMm - 2 * SheetPaper.marginMm - scheduleColumnMm) / (3.2 * 0.7))
            .floor();
    // A note is a sentence, not a value: one that names a sheet carries its
    // number as a slot, so the plate fills it and the dictionary can hold the
    // sentence. A note with no slot is unchanged.
    return [
      for (var i = 0; i < notes.length; i++)
        ...wrap(
          // No isolation marks in the line: a note is written so that nothing in
          // it needs a reader's bidi to be right - a Latin symbol stands in
          // brackets at the end of its clause - and a control character in the
          // text is a character some renderer will try to draw.
          '${i + 1}. ${language.say(notes[i], [number])}',
          maxChars,
        ),
    ];
  }

  void _notes(DxfDocument doc) {
    if (notes.isEmpty) return;
    // The notes stand on the right of an Arabic sheet: the eye lands there
    // first, the title and the project are above them, and a block set against
    // the left margin of an Arabic plate reads as something that was left
    // behind. An English sheet keeps them at the left, where its own reading
    // starts.
    final left = _bothLanguages ? widthUnits - _m - u(4) : _m + u(4);
    final top = _m + u(_blockMm) + notesHeightMm;
    final notesAr = _bothLanguages ? arabicOf('NOTES') : null;
    if (notesAr != null) {
      doc.text(notesAr,
          x: left,
          y: top - u(5),
          heightMm: u(4),
          layer: textLayer,
          align: DxfAlign.right);
      // Below the Arabic's descenders, not below its insertion point: the
      // tails of ملاحظات hang further down than the line's box, and the English
      // heading set 4.4 mm under the anchor printed through them.
      doc.text('NOTES',
          x: left,
          y: top - u(11.6),
          heightMm: u(2.4),
          layer: textLayer,
          align: DxfAlign.right);
    } else {
      doc.text('NOTES',
          x: left, y: top - u(4), heightMm: u(4), layer: textLayer);
    }
    var at = top - u(4) - u(_bothLanguages ? 6 : 0) - u(_noteLineMm) - u(1);
    for (final line in _noteLines()) {
      // The number stands at the head of the line, and the head of an Arabic
      // line is its right end. Written inside the string it was carried to the
      // left end by the bidi - 'كل الأبعاد ... ذلك. 1' - so the number is its
      // own entity, placed first in the reading order and drawn rightmost.
      final head = _bothLanguages
          ? RegExp(r'^(\d+)\.\s').firstMatch(line)
          : null;
      if (head != null) {
        final num = '${head.group(1)}.';
        doc.text(num,
            x: left,
            y: at,
            heightMm: u(3.2),
            layer: textLayer,
            align: DxfAlign.right);
        final numW = DxfDocument.widthOfText(num, u(3.2));
        doc.text(line.substring(head.end),
            x: left - numW - u(1.6),
            y: at,
            heightMm: u(3.2),
            layer: textLayer,
            align: DxfAlign.right);
      } else {
        doc.text(line,
            x: left,
            y: at,
            heightMm: u(3.2),
            layer: textLayer,
            align: _bothLanguages ? DxfAlign.right : DxfAlign.left);
      }
      at -= u(_noteLineMm);
    }
  }

  void _scheduleColumn(DxfDocument doc) {
    if (scheduleColumnMm <= 0) return;
    final a = scheduleArea;
    doc.line(a.left, a.bottom, a.left, a.top, layer: frameLayer);
    final schedAr = _bothLanguages ? arabicOf('BAR SCHEDULE') : null;
    if (schedAr != null) {
      // One heading, in the sheet's language. The English under it sat inside
      // the Arabic's descenders: two headings on one line are two headings
      // nobody finishes reading.
      doc.text(schedAr,
          x: a.left + u(3), y: a.top - u(5), heightMm: u(3.6), layer: textLayer);
    } else {
      doc.text('BAR SCHEDULE',
          x: a.left + u(3), y: a.top - u(8), heightMm: u(4), layer: textLayer);
    }
  }

  /// Wraps on words, never mid-word, and never returns a line longer than
  /// [maxChars]: a note that runs off the sheet is a note nobody reads to the
  /// end.
  /// The units a number may not be parted from. A note that ends a line on
  /// 'ن/مم²' and starts the next on the number it belongs to is a note that has
  /// been cut through a value.
  static final RegExp _unit = RegExp(
    r'^(mm2|mm²|mm|m2|m|kN/m2|kN\.m|kNm|kN|MPa|N|kg|deg|%|'
    r'ن/مم²|ن/مم2|ك.ن/مم²|ك.ن|ك.ن.م|كجم|مم|مم²|سم|م)[.,;،]?$',
  );

  /// A line cut where a man reads, not where the character count ran out.
  ///
  /// Two rules, and both came off a printed sheet: a number and its unit are one
  /// word, and a clause ends at its comma. So the words are joined into atoms -
  /// '30' with 'mm2' after it, '،' hanging on the word before it - and the line
  /// breaks between atoms; when a break has to fall inside a sentence it falls
  /// after a comma before it falls anywhere else.
  /// A Latin run inside an Arabic sentence, isolated.
  ///
  /// An equation or a grade written inside an Arabic line is reordered by the
  /// bidi algorithm: `f_cu = 30 N/mm2` prints with the number before the
  /// variable and the unit at the far end, so the line that says what the
  /// concrete is made of reads as a line that says something else. The run is
  /// wrapped in LRI…PDI, which keeps its own order inside a right-to-left line.
  /// One function, because this is not a defect of one note.
  static String isolateLatin(String s) {
    if (s.isEmpty) return s;
    final run = RegExp(r'[A-Za-z0-9_=\.\-/+%²]+(?:\s+[A-Za-z0-9_=\.\-/+%²]+)*');
    return s.replaceAllMapped(run, (m) {
      final t = m.group(0)!;
      // A bare number in an Arabic sentence is read in the sentence's own
      // order; only a run with a Latin letter or an operator in it is a
      // foreign body.
      if (!RegExp(r'[A-Za-z=]').hasMatch(t)) return t;
      return '\u2066$t\u2069';
    });
  }

  static List<String> wrap(String s, int maxChars) {
    final words = s.split(' ').where((w) => w.isNotEmpty).toList();
    final atoms = <String>[];
    for (final w in words) {
      if (atoms.isEmpty) {
        atoms.add(w);
        continue;
      }
      final last = atoms.last;
      final afterNumber = RegExp(r'[0-9\u0660-\u0669]$').hasMatch(last);
      if (_unit.hasMatch(w) && afterNumber) {
        // The unit stays with its number, as one atom.
        atoms[atoms.length - 1] = '$last $w';
      } else if (last.endsWith('،') || last.endsWith(',')) {
        // A clause's comma hangs on its own clause, so the break falls after it.
        atoms.add(w);
      } else {
        atoms.add(w);
      }
    }

    final out = <String>[];
    var line = '';
    for (var i = 0; i < atoms.length; i++) {
      final a = atoms[i];
      final next = line.isEmpty ? a : '$line $a';
      // The isolate marks are instructions to the typesetter, not ink: a line
      // that counts them wraps early and the notes block grows a line it does
      // not need.
      final inked = next.replaceAll(RegExp(r'[\u2066-\u2069]'), '');
      if (inked.length > maxChars && line.isNotEmpty) {
        // Prefer to break after a comma: look back for the last atom that ends
        // one, and move everything after it to the next line.
        final cut = line.lastIndexOf(RegExp(r'[،,] '));
        if (cut > 0 && cut > line.length ~/ 2) {
          out.add(line.substring(0, cut + 1));
          line = '${line.substring(cut + 2)} $a';
        } else {
          out.add(line);
          line = a;
        }
      } else {
        line = next;
      }
    }
    if (line.isNotEmpty) out.add(line);

    // A last line of one word reads as a stray, so the word before it comes
    // down with it: the two lines end nearer the same length and nothing is
    // left hanging on its own.
    if (out.length >= 2 && !out.last.contains(' ')) {
      final prev = out[out.length - 2].split(' ');
      if (prev.length >= 3) {
        out[out.length - 2] = prev.sublist(0, prev.length - 1).join(' ');
        out[out.length - 1] = '${prev.last} ${out.last}';
      }
    }
    return out;
  }

  // The sheet's own two layers, named apart from any element's: an element
  // drawing writes its notes on 'text' too, and two documents on one page that
  // share a layer name cannot be turned off one at a time. A man who wants the
  // schedule gone turns off 'sheetText'; one who wants the drawing gone turns
  // off its own layers and keeps the sheet.
  static const String frameLayer = 'sheet';
  static const String textLayer = 'sheetText';
}

/// The languages a plate can be drawn in. English for the DXF, both for the
/// paper: the Arabic first, the English smaller under it.
enum SheetLanguage {
  english,
  arabic;

  /// The plate's words for an English sentence, with the numbers put in after
  /// the words are chosen.
  ///
  /// A sentence is translated whole, slots and all, and its slots carry the
  /// numbers and the units in Latin whatever the sentence is: a plate whose
  /// Arabic line had its millimetres translated reads in two scripts on one
  /// line, which is the thing this language parameter exists to stop. A
  /// sentence the dictionary does not hold prints English, and the plate's gate
  /// names it.
  String say(String english, [List<String> slots = const []]) =>
      docTrf(this == SheetLanguage.arabic ? DocLang.arabic : DocLang.english,
          english, slots);
}
