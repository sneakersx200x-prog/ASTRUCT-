import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'identity.dart';
import '../engine/design/frame/beam_model.dart';
import '../engine/design/frame/influence_line.dart';
import '../engine/input/project/project.dart';

import 'doc_l10n.dart';
import 'drawing_palette.dart';
import 'report_build.dart';
import 'report_doc.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The combined sheet: every line of one beam drawn on one page, and the values
/// the lines were drawn from collected in a table under them.
///
/// The table and the drawing are one sheet because they are one statement. The
/// drawing shows where a load has to stand, the table gives the number at that
/// place; printed apart, a reader has to carry the position from one sheet to
/// the other.
class InfluenceReport {
  InfluenceReport({
    required this.lang,
    required this.project,
    required this.model,
    required this.set,
    this.sectionX,
    /// Null means the sheet's own name for itself. The dictionary holds
    /// 'Influence lines', and the literal sits in a docTr call below rather
    /// than in a default: a default is a string the sheet prints as given.
    this.member,
    this.revision = 'A',
    this.date,
    this.isDemo = false,
  });

  final String lang;
  final Project project;
  final BeamModel model;
  final InfluenceSet set;
  final double? sectionX;
  final String? member;
  final String revision;
  final DateTime? date;
  final bool isDemo;

  String say(String key) => docTr(lang, key);

  /// The span the lines are drawn over, in metres: every span of the beam, so a
  /// continuous beam is drawn on one axis and not one span at a time.
  double get spanM => model.spans.isEmpty ? 0 : model.spans.fold(0.0, (a, b) => a + b);

  /// The sections the lines were built for. The set carries them; a caller that
  /// passed one position by hand still gets its line marked.
  List<double> get sections =>
      set.sections.isNotEmpty ? set.sections : [if (sectionX != null) sectionX!];

  /// Every line on the sheet, in drawing order.
  List<InfluenceLine> get lines => [
    ...set.reactions,
    ...set.shears,
    ...set.moments,
  ];

  /// Whether the line steps at a section: two positions at the same x with two
  /// different values. Only a shear line does that, and only there are the two
  /// numbers the two sides of the section. A reaction that goes negative on a
  /// continuous beam is not a step - it is one line, and printing it as "right
  /// of the section" named a section it does not have.
  bool _jumps(InfluenceLine l) {
    for (var i = 1; i < l.positions.length; i++) {
      if ((l.positions[i] - l.positions[i - 1]).abs() < 1e-9 &&
          (l.values[i] - l.values[i - 1]).abs() > 1e-9) {
        return true;
      }
    }
    return false;
  }

  String _unit(InfluenceLine l) => l.label.startsWith('M') ? 'm' : '—';

  static String number(double v) {
    final a = v.abs();
    if (a < 1e-9) return '0';
    if (a >= 100) return v.toStringAsFixed(0);
    if (a >= 1) return v.toStringAsFixed(2);
    return v.toStringAsFixed(3);
  }

  List<ReportRow> rows() {
    // No source column. The meta strip above the table already says where the
    // numbers come from, and a column that repeats one phrase on every row is a
    // column without a heading that the reader has to work out for himself.
    final out = <ReportRow>[];
    for (final l in lines) {
      final unit = _unit(l);
      if (_jumps(l)) {
        // The two sides of the section, each named: one row reading
        // `0.500 / -0.500` leaves the reader to guess which number he designs
        // with.
        out.add(ReportRow(
          label: docTrf(lang, '{0} · right of the section', [l.label]),
          value: number(l.maxValue),
          unit: unit,
        ));
        out.add(ReportRow(
          label: docTrf(lang, '{0} · left of the section', [l.label]),
          value: number(l.minValue),
          unit: unit,
        ));
      } else if (l.minValue < -1e-9 && l.maxValue > 1e-9) {
        // A line that crosses zero - a reaction on a continuous beam, a moment
        // that goes hogging - has two governing numbers and neither is the
        // other. Both are printed, and each says which it is.
        out.add(ReportRow(
          label: docTrf(lang, '{0} · max', [l.label]),
          value: number(l.maxValue),
          unit: unit,
        ));
        out.add(ReportRow(
          label: docTrf(lang, '{0} · min', [l.label]),
          value: number(l.minValue),
          unit: unit,
        ));
      } else {
        // One sign: the number that governs is the larger of the two, and the
        // sign it carries says which one that is.
        final shown =
            l.maxValue.abs() >= l.minValue.abs() ? l.maxValue : l.minValue;
        out.add(ReportRow(
          label: l.label,
          value: number(shown),
          unit: unit,
        ));
      }
    }
    return out;
  }

  ReportDoc get doc => ReportDoc(
    projectName: project.name,
    title: say('INFLUENCE LINES'),
    subtitle: model.spans.length > 1
        ? docTrf(lang, 'One beam · {0} spans · {1} m · ordinates per unit load',
            ['${model.spans.length}', spanM.toStringAsFixed(2)])
        : docTrf(lang, 'One beam · span {0} m · ordinates per unit load',
            [spanM.toStringAsFixed(2)]),
    meta: [
      ReportRow(label: say('Source'), value: say('engine · influence line')),
    ],
    sections: [ReportSection(say('Values'), rows())],
    verdictWord: '',
    verdictNote: '',
    drawingNote: docTr(
        lang,
        'Every line of the set over the span, drawn to the scale printed beside '
        'it, with the value at the peak written on the line it belongs to. The '
        'ordinates are per unit load; the table carries the same numbers.'),
  );

  /// The scale the drawing is printed at, chosen from the width the page gives
  /// it: the largest of the standard scales at which the span fits. The number
  /// printed is the number drawn - a drawing that is stretched to fit its box
  /// carries a scale that is not true.
  double denominatorFor(double widthPt) {
    const standard = [10.0, 20.0, 25.0, 50.0, 100.0, 200.0, 250.0, 500.0];
    final spanMm = spanM * 1000;
    for (final d in standard) {
      if (spanMm / d <= widthPt) return d;
    }
    return standard.last;
  }

  /// How many panels one page holds at a height the numbers on them can still
  /// be read at. Past this the sheet splits.
  static const int panelsPerPage = 6;

  List<pw.Widget> _flow(ReportFonts f) => [
    for (final s in doc.sections) ...[
      ReportShell.heading(f, lang, s.heading),
      pw.SizedBox(height: 2),
      for (final r in s.rows)
        ReportShell.row(f, lang, r.label, r.value, r.unit, r.source, r.tag),
      pw.SizedBox(height: 8),
    ],
  ];

  pw.Page _shell(
    ReportFonts f, {
    PdfPageFormat? paper,
    required List<pw.Widget> flow,
    required List<InfluenceLine> panelLines,
    required String note,
    required int sheetNumber,
    required int sheetCount,
    bool showDrawing = true,
  }) {
    final contentWidth =
        (paper?.width ?? ReportShell.pageWidth) - ReportShell.sideMargin * 2;
    return ReportShell.page(
      f: f,
      lang: lang,
      member: say(member ?? 'Influence lines'),
      subtitle: doc.subtitle,
      projectName: doc.projectName,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: [for (final m in doc.meta) (m.label, m.value)],
      flow: flow,
      drawing: (height) => _InfluenceDrawing(
        f: f,
        lang: lang,
        model: model,
        lines: panelLines,
        height: height,
        width: contentWidth,
        sections: sections,
      ).build(),
      showDrawing: showDrawing,
      note: note,
      documentTitle: doc.title,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
      minDrawingHeight: 120,
      paper: paper,
    );
  }

  /// One sheet: the values and the whole set drawn, when the set fits.
  pw.Page page(ReportFonts f, {PdfPageFormat? paper}) => _shell(
    f,
    paper: paper,
    flow: _flow(f),
    panelLines: lines,
    note: doc.drawingNote,
    sheetNumber: 1,
    sheetCount: 1,
  );

  /// The set as the pages it takes: one sheet when the lines fit on one, and
  /// otherwise the values first and then the panels, six to a page.
  ///
  /// A set that does not fit used to throw, and a report that refuses to print
  /// on the ordinary case - a continuous beam with a section per span - is
  /// worse than a report that runs to more sheets. The panels are not shrunk to
  /// fit instead: a drawing squeezed until its numbers cannot be read is not a
  /// drawing, so the panels keep their height and the sheets multiply.
  List<pw.Page> pages(ReportFonts f, {PdfPageFormat? paper}) {
    if (lines.length <= panelsPerPage) return [page(f, paper: paper)];
    final chunks = <List<InfluenceLine>>[];
    for (var i = 0; i < lines.length; i += panelsPerPage) {
      chunks.add(lines.sublist(i, math.min(i + panelsPerPage, lines.length)));
    }
    final total = chunks.length + 1;
    return [
      // The values on their own sheet: a reader who wants a number should not
      // have to open a drawing to find it, and a table that shares a page with
      // four panels is the first thing to be pushed off it.
      _shell(
        f,
        paper: paper,
        flow: _flow(f),
        panelLines: const [],
        note: doc.drawingNote,
        sheetNumber: 1,
        sheetCount: total,
        showDrawing: false,
      ),
      for (var i = 0; i < chunks.length; i++)
        _shell(
          f,
          paper: paper,
          flow: const [],
          panelLines: chunks[i],
          note: docTrf(
            lang,
            'Lines {0} to {1} of {2} · the values are on sheet 1',
            [
              '${i * panelsPerPage + 1}',
              '${i * panelsPerPage + chunks[i].length}',
              '${lines.length}',
            ],
          ),
          sheetNumber: i + 2,
          sheetCount: total,
        ),
    ];
  }
}

/// The lines, one panel each, on one span axis and at one scale.
class _InfluenceDrawing {
  _InfluenceDrawing({
    required this.f,
    required this.lang,
    required this.model,
    required this.lines,
    required this.height,
    required this.width,
    required this.sections,
  });

  final ReportFonts f;
  final String lang;
  final BeamModel model;
  final List<InfluenceLine> lines;
  final double height;
  final double width;

  /// Where the lines were cut: marked on every panel, because the two values of
  /// a shear line are the two sides of one of these.
  final List<double> sections;

  static const double _leftGutter = 34;
  static const double _rightGutter = 96;
  static const double _dimStrip = 30;

  double get _width => width;

  /// Every span of the beam, end to end: the lines are drawn over the whole
  /// beam, so a continuous beam is one axis and not one span at a time.
  double get span => model.spans.fold(0.0, (a, b) => a + b);

  double get _spanMm => span * 1000;

  List<double> get _spanEnds => model.spanEnds;

  bool get _manySpans => model.spans.length > 1;

  double get _denominator {
    final room = _width - _leftGutter - _rightGutter;
    const standard = [10.0, 20.0, 25.0, 50.0, 100.0, 200.0, 250.0, 500.0];
    for (final d in standard) {
      if (_spanMm / d <= room) return d;
    }
    return standard.last;
  }

  /// One panel per line, sharing the room the sheet leaves equally. A panel
  /// held to a fixed height left the foot of the drawing empty and squeezed
  /// the ordinates into a band across the top of a box the reader could see
  /// was taller.
  double get _panelH => (height - _dimStrip) / math.max(1, lines.length);

  double _x(double positionM) => _leftGutter + positionM * 1000 / _denominator;

  pw.Widget build() {
    if (lines.isEmpty) return pw.SizedBox(height: height);
    final ph = _panelH;
    final lastBottom = _band(lines.length - 1, ph, lines.last).bottom;
    return pw.SizedBox(
      width: _width,
      height: height,
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: 0,
            top: 0,
            child: pw.CustomPaint(
              size: PdfPoint(_width, height),
              painter: (canvas, size) => _paint(canvas, ph),
            ),
          ),
          for (var i = 0; i < lines.length; i++) ..._labels(i, ph),
          ..._spanDims(lastBottom),
          // The scale, right under the span it measures: the number printed is
          // the number drawn.
          pw.Positioned(
            left: _leftGutter,
            top: lastBottom + 31,
            child: pw.Text('1:${_denominator.toStringAsFixed(0)}',
                style: f.t(6, color: ReportShell.muted)),
          ),
        ],
      ),
    );
  }

  /// The length of each span, on the dimension that measures it: a dimension
  /// without its value is a line. A continuous beam is measured span by span -
  /// the spans are what a fixer sets out - and the unit is written once, on the
  /// last one.
  List<pw.Widget> _spanDims(double lastBottom) {
    final ends = _spanEnds;
    if (ends.length < 2) return const [];
    return [
      for (var i = 0; i < ends.length - 1; i++)
        pw.Positioned(
          left: (_x(ends[i]) + _x(ends[i + 1])) / 2 - 12,
          top: lastBottom + 21,
          child: pw.Text(
            _manySpans
                ? '${(ends[i + 1] - ends[i]).toStringAsFixed(2)}'
                    '${i == ends.length - 2 ? ' m' : ''}'
                : '${span.toStringAsFixed(2)} m',
            style: f.t(6.5),
          ),
        ),
    ];
  }

  /// The band one line is drawn in, and the axis inside it.
  ///
  /// A shear line carries both signs, because its two values at the section
  /// are the two sides of it. A panel scaled to the larger of them alone drew
  /// the negative half under the panel's own axis and into the panel below,
  /// and the two drawings crossed. The band holds the line's whole range and
  /// the axis sits where zero falls in it.
  ({double top, double bottom, double axis, double scale}) _band(
    int i,
    double ph,
    InfluenceLine l,
  ) {
    final top = ph * i + 2;
    final bottom = ph * (i + 1) - 12;
    final lo = math.min(0.0, l.minValue);
    final hi = math.max(0.0, l.maxValue);
    final range = hi - lo;
    final room = math.max(1.0, bottom - top - 12);
    final scale = range < 1e-12 ? 0.0 : room / range;
    return (top: top, bottom: bottom, axis: bottom + lo * scale, scale: scale);
  }

  /// Where the peak's number goes: to the right of the peak, unless the peak
  /// stands on a section line, where the number steps over the rule.
  double _labelX(double peakX, double xEnd) {
    for (final s in sections) {
      final sx = _x(s);
      final right = peakX + 3;
      if (right > sx - 13 && right < sx + 34) return math.min(sx + 4, xEnd - 20);
    }
    return math.min(peakX + 3, xEnd - 26);
  }

  void _paint(PdfGraphics g, double ph) {
    final ink = DrawingPalette.ink;
    final xEnd = _x(span);
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      final band = _band(i, ph, l);
      final baseY = height - band.axis;

      g
        ..setColor(ink)
        ..setLineWidth(DrawingPalette.strokeDim)
        ..moveTo(_x(0), baseY)
        ..lineTo(xEnd, baseY)
        ..strokePath();

      g.setLineWidth(DrawingPalette.strokeOutline);
      var started = false;
      for (var k = 0; k < l.positions.length; k++) {
        final x = _x(l.positions[k]);
        final y = baseY + l.values[k] * band.scale;
        if (!started) {
          g.moveTo(x, y);
          started = true;
        } else {
          g.lineTo(x, y);
        }
      }
      if (started) g.strokePath();

      // Every section the set was built for, marked on every panel.
      for (final s in sections) {
        g
          ..setLineWidth(DrawingPalette.strokeDim)
          ..moveTo(_x(s), height - band.top - 2)
          ..lineTo(_x(s), height - band.bottom + 2)
          ..strokePath();
      }
    }

    // The span, under the last panel: one dimension per span, and a support at
    // every position the beam actually rests on.
    final lastBottom = _band(lines.length - 1, ph, lines.last).bottom;
    final dimY = height - lastBottom - 18;
    final ends = _spanEnds;
    g
      ..setColor(ink)
      ..setLineWidth(DrawingPalette.strokeDim);
    for (var i = 0; i < ends.length - 1; i++) {
      final xa = _x(ends[i]);
      final xb = _x(ends[i + 1]);
      g
        ..moveTo(xa, dimY)
        ..lineTo(xb, dimY)
        ..moveTo(xa, dimY - 3)
        ..lineTo(xa, dimY + 3)
        ..moveTo(xb, dimY - 3)
        ..lineTo(xb, dimY + 3)
        ..strokePath();
    }
    for (final s in model.supportPositions) {
      final x = _x(s);
      g
        ..moveTo(x - 4, dimY + 1)
        ..lineTo(x, dimY + 9)
        ..lineTo(x + 4, dimY + 1)
        ..strokePath();
    }
  }

  List<pw.Widget> _labels(int i, double ph) {
    final l = lines[i];
    final band = _band(i, ph, l);
    // The number written on the line is its extreme, whichever sign it is on:
    // a line that only goes negative has its peak below the axis.
    final shown =
        l.maxValue.abs() >= l.minValue.abs() ? l.maxValue : l.minValue;
    final peakY = band.axis - shown * band.scale;
    final peakX = _x(shown == l.maxValue ? l.xAtMaxValue : l.xAtMinValue);
    final xEnd = _x(span);
    return [
      // The name of the line, beside the span it is drawn over.
      pw.Positioned(
        left: xEnd + 6,
        top: math.max(0, (band.top + band.bottom) / 2 - 4),
        child: pw.Text(l.label, style: f.t(7)),
      ),
      // The value at the peak, on the line it belongs to - and beside a section
      // line, not on it. A maximum that sits at the section, which is where a
      // shear line's is, used to print the number across the section rule.
      pw.Positioned(
        left: _labelX(peakX, xEnd),
        // Above a peak, below a trough: a number written over the line it
        // belongs to is a number the reader has to pick out of the line.
        top: math.max(0, peakY + (shown < 0 ? 3 : -10)),
        child: pw.Text(InfluenceReport.number(shown), style: f.t(6.5)),
      ),
    ];
  }
}

/// The influence sheet as a document, without adding a method to [ReportBuild].
///
/// `ReportBuild` is another agent's file: a sheet builder that belongs to this
/// one is an extension here, so the shared file is not touched for one sheet.
/// The influence sheet as a document, for a caller that has no [ReportBuild] to
/// hand: the sheet builder is the report's, and it is called from the report's
/// own tests and from the screen.
Future<Uint8List> influenceSheetDocument({
  required String lang,
  required Project project,
  required BeamModel model,
  required InfluenceSet set,
  double? sectionX,
  String? member,
  String revision = 'A',
  bool isDemo = false,
  DateTime? date,
  bool compress = true,
  PdfPageFormat? paper,
}) async {
  final ReportFonts f = await ReportFonts.load();
  final pw.Document doc = pw.Document(
    theme: f.theme(),
    compress: compress,
    title: '${docTr(lang, member ?? 'Influence lines')} — ${project.name}',
    author: kAppName,
    creator: kAppName,
    producer: kAppName,
  );
  final InfluenceReport report = InfluenceReport(
    lang: lang,
    project: project,
    model: model,
    set: set,
    sectionX: sectionX,
    member: member,
    revision: revision,
    date: date,
    isDemo: isDemo,
  );
  for (final pw.Page page in report.pages(f, paper: paper)) {
    doc.addPage(page);
  }
  return doc.save();
}
