import 'dart:math' as math;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/frame/beam_model.dart';
import '../engine/design/frame/influence_line.dart';
import '../engine/input/project/project.dart';
import 'doc_l10n.dart';
import 'drawing_palette.dart';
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
    this.member = 'Influence lines',
    this.revision = 'A',
    this.date,
    this.isDemo = false,
  });

  final String lang;
  final Project project;
  final BeamModel model;
  final InfluenceSet set;
  final double? sectionX;
  final String member;
  final String revision;
  final DateTime? date;
  final bool isDemo;

  String say(String key) => docTr(lang, key);

  /// The span the lines are drawn over, in metres.
  double get spanM =>
      model.spans.isEmpty ? 0 : model.spans.fold(0.0, (a, b) => a + b);

  /// Every line on the sheet, in drawing order.
  List<InfluenceLine> get lines => [
    ...set.reactions,
    ...set.shears,
    ...set.moments,
  ];

  /// A line whose value jumps at the section is two rows, named by the side
  /// they belong to: one row reading `0.500 / -0.500` leaves the reader to
  /// guess which number he designs with.
  bool _jumps(InfluenceLine l) =>
      l.minValue.abs() > 1e-9 && (l.minValue - l.maxValue).abs() > 1e-9;

  String _unit(InfluenceLine l) => l.label.startsWith('M') ? 'm' : '—';

  static String number(double v) {
    final a = v.abs();
    if (a < 1e-9) return '0';
    if (a >= 100) return v.toStringAsFixed(0);
    if (a >= 1) return v.toStringAsFixed(2);
    return v.toStringAsFixed(3);
  }

  List<ReportRow> rows() {
    final out = <ReportRow>[];
    for (final l in lines) {
      final unit = _unit(l);
      if (_jumps(l)) {
        out.add(ReportRow(
          label: docTrf(lang, '{0} · right of the section', [l.label]),
          value: number(l.maxValue),
          unit: unit,
          source: say('engine · influence line'),
        ));
        out.add(ReportRow(
          label: docTrf(lang, '{0} · left of the section', [l.label]),
          value: number(l.minValue),
          unit: unit,
          source: say('engine · influence line'),
        ));
      } else {
        out.add(ReportRow(
          label: l.label,
          value: number(l.maxValue),
          unit: unit,
          source: say('engine · influence line'),
        ));
      }
    }
    return out;
  }

  ReportDoc get doc => ReportDoc(
    projectName: project.name,
    title: say('INFLUENCE LINES'),
    subtitle: docTrf(lang, 'One beam · span {0} m · ordinates per unit load',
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

  pw.Page page(ReportFonts f, {PdfPageFormat? paper}) {
    final contentWidth =
        (paper?.width ?? ReportShell.pageWidth) - ReportShell.sideMargin * 2;
    final flow = <pw.Widget>[
      for (final s in doc.sections) ...[
        ReportShell.heading(f, lang, s.heading),
        pw.SizedBox(height: 2),
        for (final r in s.rows)
          ReportShell.row(f, lang, r.label, r.value, r.unit, r.source, r.tag),
        pw.SizedBox(height: 8),
      ],
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: say(member),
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
        lines: lines,
        height: height,
        width: contentWidth,
        sectionX: sectionX,
      ).build(),
      note: doc.drawingNote,
      documentTitle: doc.title,
      sheetNumber: 1,
      sheetCount: 1,
      minDrawingHeight: 120,
      paper: paper,
    );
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
    this.sectionX,
  });

  final ReportFonts f;
  final String lang;
  final BeamModel model;
  final List<InfluenceLine> lines;
  final double height;
  final double width;
  final double? sectionX;

  static const double _leftGutter = 34;
  static const double _rightGutter = 96;
  static const double _dimStrip = 30;

  double get _width => width;

  double get _spanMm => model.spans.fold(0.0, (a, b) => a + b) * 1000;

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
          // The span's length, on the dimension that measures it: a dimension
          // without its value is a line.
          pw.Positioned(
            left: _leftGutter + (_x(span) - _leftGutter) / 2 - 12,
            top: _band(lines.length - 1, ph, lines.last).bottom + 21,
            child: pw.Text('${span.toStringAsFixed(2)} m', style: f.t(6.5)),
          ),
          // The scale, right under the span it measures: the number printed is
          // the number drawn.
          pw.Positioned(
            left: _leftGutter,
            top: _band(lines.length - 1, ph, lines.last).bottom + 31,
            child: pw.Text('1:${_denominator.toStringAsFixed(0)}',
                style: f.t(6, color: ReportShell.muted)),
          ),
        ],
      ),
    );
  }

  double get span => model.spans.fold(0.0, (a, b) => a + b);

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
  /// stands on the section line, where the number steps over the rule.
  double _labelX(double peakX, double xEnd) {
    final sx = sectionX == null ? null : _x(sectionX!);
    final right = peakX + 3;
    if (sx != null && right > sx - 13 && right < sx + 34) {
      return math.min(sx + 4, xEnd - 20);
    }
    return math.min(right, xEnd - 26);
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

      // The section the lines were built for, marked on every panel: the two
      // values of a shear line are the two sides of this line.
      final sx = sectionX;
      if (sx != null) {
        g
          ..setLineWidth(DrawingPalette.strokeDim)
          ..moveTo(_x(sx), height - band.top - 2)
          ..lineTo(_x(sx), height - band.bottom + 2)
          ..strokePath();
      }
    }

    // The span, under the last panel: its length and the two supports.
    final dimY = height - _band(lines.length - 1, ph, lines.last).bottom - 18;
    g
      ..setColor(ink)
      ..setLineWidth(DrawingPalette.strokeDim)
      ..moveTo(_x(0), dimY)
      ..lineTo(xEnd, dimY)
      ..moveTo(_x(0), dimY - 3)
      ..lineTo(_x(0), dimY + 3)
      ..moveTo(xEnd, dimY - 3)
      ..lineTo(xEnd, dimY + 3)
      ..strokePath();
    for (final x in [_x(0), xEnd]) {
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
      // The value at the peak, on the line it belongs to - and beside the
      // section line, not on it. A maximum that sits at the section, which is
      // where a shear line's is, used to print the number across the section
      // rule.
      pw.Positioned(
        left: _labelX(peakX, xEnd),
        top: math.max(0, peakY - 10),
        child: pw.Text(InfluenceReport.number(shown), style: f.t(6.5)),
      ),
    ];
  }
}
