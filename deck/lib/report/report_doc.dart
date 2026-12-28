import '../engine/input/tools/bar_schedule.dart';

import '../engine/input/tools/eq_node.dart';

// What a report is, before how it is drawn.
//
// One member, on one page: what it was designed on, what came out, what it was
// checked against, and the verdict. The rows carry where each number came from
// and whether the check behind it is code-verified or only arithmetic, because
// that difference is what makes the sheet something he can sign.

class ReportRow {
  const ReportRow({
    required this.label,
    required this.value,
    this.unit = '',
    this.source = '',
    this.tag = '',
    this.note = '',
    this.shape,
    this.shapeDiaMm = 0,
    this.shapeBarCount = 0,
  });
  final String label;
  final String value;
  final String unit;
  final String source;

  /// CODE-VERIFIED, ARITHMETIC ONLY, REVIEW, INVALID INPUT, or empty.
  final String tag;
  final String note;

  /// The bar this row is, when the row is a bar: the sheet draws it beside the
  /// number. Null for a row that is a quantity - an area, a ratio, a spacing -
  /// because a shape on one of those claims a bar that nobody counted.
  final ScheduleShape? shape;
  final double shapeDiaMm;

  /// How many bars the row describes. Zero means the row prints without a
  /// shape, the same rule the section sheets use.
  final int shapeBarCount;
}

class ReportSection {
  const ReportSection(
    this.heading,
    this.rows, {
    this.note = '',
    this.eqs = const [],
  });
  final String heading;
  final List<ReportRow> rows;
  final String note;

  /// The laws this section is built on, as parts, each with its clause and
  /// page. The page draws them with the same renderer the screens use, so a
  /// fraction is a fraction on paper too.
  final List<EqRef> eqs;
}

class ReportDoc {
  const ReportDoc({
    required this.projectName,
    required this.title,
    required this.subtitle,
    required this.meta,
    required this.sections,
    required this.verdictWord,
    required this.verdictNote,
    this.drawingNote = '',
    this.source = '',
  });

  final String projectName;
  final String title;
  final String subtitle;
  final List<ReportRow> meta;
  final List<ReportSection> sections;
  final String verdictWord;
  final String verdictNote;

  /// What the drawing on the page is, said in words under it.
  final String drawingNote;

  /// Which part of the engine produced the numbers. It is data, not paper: a
  /// sheet that goes to a site is read by a man who does not need the name of a
  /// module, and a Latin key in an Arabic header reads as a leak.
  final String source;

  /// Every verification state that appears on the page, so the reader knows what
  /// the tags mean without being told.
  List<String> get tags => {
    for (final s in sections)
      for (final r in s.rows)
        if (r.tag.isNotEmpty) r.tag,
  }.toList()..sort();
}
