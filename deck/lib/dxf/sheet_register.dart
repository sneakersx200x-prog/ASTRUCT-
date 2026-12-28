import 'dxf_document.dart';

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
    this.paper = '',
    this.scale = '',
  });

  /// S-00, S-03a, S-11: the number on the sheet.
  final String number;
  final String title;
  final String titleAr;
  final PlateState state;

  /// What it prints on, and at what scale, once it has been drawn: blank while
  /// the plate is a plan rather than a sheet.
  final String paper;
  final String scale;
}

class SheetRegister {
  const SheetRegister._();

  static const List<PlateEntry> plates = [
    PlateEntry(
      number: 'S-00',
      title: 'Cover and index',
      titleAr: 'الغلاف والفهرس',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-01',
      title: 'General notes',
      titleAr: 'ملاحظات عامة',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-02',
      title: 'Foundation plan',
      titleAr: 'بلان الأساسات',
      state: PlateState.done,
      paper: 'A1',
      scale: '1:50',
    ),
    PlateEntry(
      number: 'S-03a',
      title: 'Combined footing details',
      titleAr: 'تفاصيل القاعدة المشتركة',
      state: PlateState.done,
    ),
    PlateEntry(
      number: 'S-03b',
      title: 'Pile cap details',
      titleAr: 'تفاصيل قاعدة الخازوق',
      state: PlateState.done,
      paper: 'A1',
      scale: '1:20',
    ),
    PlateEntry(
      number: 'S-04',
      title: 'Pile layout',
      titleAr: 'توزيع الخوازيق',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-05',
      title: 'Column plan',
      titleAr: 'بلان الأعمدة',
      state: PlateState.done,
      paper: 'A1',
      scale: '1:50',
    ),
    PlateEntry(
      number: 'S-06',
      title: 'Column details',
      titleAr: 'تفاصيل الأعمدة',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-07',
      title: 'Beam plan',
      titleAr: 'بلان الكمرات',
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
      titleAr: 'بلان البلاطات',
      state: PlateState.partial,
    ),
    PlateEntry(
      number: 'S-10',
      title: 'Stair plan and section',
      titleAr: 'بلان وقطاع السلم',
      state: PlateState.done,
    ),
    PlateEntry(
      number: 'S-11',
      title: 'Wall details',
      titleAr: 'تفاصيل الحوائط',
      state: PlateState.done,
    ),
    PlateEntry(
      number: 'S-12',
      title: 'General bar schedule',
      titleAr: 'جدول حديد التسليح العام',
      state: PlateState.todo,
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
  static String stateMark(PlateState s) => switch (s) {
        PlateState.done => '',
        PlateState.partial => 'ناقصة',
        PlateState.todo => 'لسه',
      };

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
      paperWidthMm: 841,
      paperHeightMm: 594,
    );
    // The columns: the number at the left edge, the two names after it, and the
    // state at the right edge in a column of its own.
    const titleX = 1700.0;
    // The table is as wide as its widest row and a column's air after it: a rule
    // run to 12000 left half the sheet white between a name and its mark, and a
    // column a man has to travel to is not a column he reads across.
    const ruleRight = 7000.0;
    const markX = 6800.0;

    var y = 7000.0;
    doc.text(project, x: 0, y: y, heightMm: textHeightMm * 1.6, layer: 'title');
    y -= textHeightMm * 2.4;
    doc.text('INDEX', x: 0, y: y, heightMm: textHeightMm, layer: 'title');
    // What the marks mean, under the heading: a mark nobody can look up is a
    // word the reader has to guess at.
    y -= textHeightMm * 1.9;
    doc.text('لسه: مش متعملة   ·   ناقصة: بدأت وما كملتش',
        x: 0, y: y, heightMm: textHeightMm * 0.9, layer: 'text');
    y -= textHeightMm * 1.1;
    // A rule above the index and one under it: the block is a table, and the
    // rule under it is also the room the view's label needs - a label set on the
    // last row reads as a row.
    doc.line(0, y, ruleRight, y, layer: 'title');
    y -= rowMm;
    for (final p in plates) {
      doc.text(p.number, x: 0, y: y, heightMm: textHeightMm, layer: 'text');
      doc.text(rowName(p),
          x: titleX, y: y, heightMm: textHeightMm, layer: 'text');
      final mark = stateMark(p.state);
      if (mark.isNotEmpty) {
        doc.text(mark,
            x: markX,
            y: y,
            heightMm: textHeightMm * 0.85,
            layer: 'text',
            align: DxfAlign.right);
      }
      y -= rowMm;
    }
    doc.line(0, y, ruleRight, y, layer: 'title');
    return doc;
  }
}
