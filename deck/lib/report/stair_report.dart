import 'dart:math' as math;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/stair/stair_detailing.dart';
import '../engine/design/stair/stair_drawings.dart';
import '../engine/input/project/project.dart';
import 'arabic_shape.dart';
import 'doc_l10n.dart';
import 'drawing_palette.dart';
import 'report_doc.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The stair's sheet, written from the engine's own detail.
///
/// Every number on the page is read off [StairDetail] and the space it was
/// solved in; nothing here is a mock value and nothing is fitted to a box. The
/// drawing prints at a scale the sheet names, and the three statements of that
/// scale - the label beside the view, the transform that draws the geometry,
/// and the bar a reader measures with - come from one object, [StairViewScale].
/// A sheet whose label and bar can disagree is a sheet someone measures off and
/// gets the wrong answer from, so they cannot disagree here: they are one
/// number.

/// The drafting scales a stair view may print at, coarsest last.
///
/// A stair sheet is read with a rule, so the scale has to be one a rule can be
/// set to: the ladder is the drafting ladder, not whatever fills the cell. The
/// sheet takes the first of these that fits, and it prints which one it took.
const List<int> kStairScaleLadder = [10, 15, 20, 25, 30, 40, 50, 75, 100];

/// The scale each view is wanted at, before the sheet has to give way.
///
/// The plan at 1:25 keeps a 300 mm going at 12 mm on the paper, which is a
/// tread a man can see; the side view at 1:20 keeps the slope and the waist
/// legible; the half landing at 1:10 is the only scale at which a 20 mm cover
/// is two millimetres of ink.
const Map<String, int> kStairWantedScale = {
  'PLAN': 25,
  'SIDE VIEW': 20,
  'DETAIL': 10,
};

/// One view at one scale: the label, the transform and the bar, from one place.
class StairViewScale {
  const StairViewScale({
    required this.view,
    required this.denominator,
    required this.bounds,
  });

  final StairView view;

  /// The drafting scale, as the denominator of 1:n.
  final int denominator;

  /// The view's own extent in millimetres, labels included and notes excluded.
  final _Bounds bounds;

  /// Points on the paper per millimetre of the stair. Every length this class
  /// reports - the drawing, the bar, a dimension's offset - multiplies by this
  /// and by nothing else.
  double get ptPerMm => 72 / 25.4 / denominator;

  double get widthPt => bounds.widthMm * ptPerMm;
  double get heightPt => bounds.heightMm * ptPerMm;

  /// What the sheet prints beside the view's name. It is the denominator that
  /// drew the geometry, not a caption chosen separately.
  String get label => '1:$denominator';

  /// The bar: the longest round length, in metres, that stays inside a third of
  /// the view. A bar that reads 1.37 m is a bar nobody checks.
  double get barMetres {
    const steps = [0.25, 0.5, 1.0, 2.0, 5.0];
    final room = widthPt * 0.34 / ptPerMm / 1000;
    var pick = steps.first;
    for (final s in steps) {
      if (s <= room) pick = s;
    }
    return pick;
  }

  /// The bar's drawn length, in points. The test holds this against the same
  /// length measured off a rendered page.
  double get barPt => barMetres * 1000 * ptPerMm;

  /// A millimetre of the stair, in points on the paper: what a reader with a
  /// rule measures. The test divides a known stair length by this.
  double get paperMmPerStairMm => 1 / denominator;
}

/// A view's extent in millimetres.
class _Bounds {
  const _Bounds(this.minX, this.minY, this.maxX, this.maxY);
  final double minX, minY, maxX, maxY;
  double get widthMm => math.max(1, maxX - minX);
  double get heightMm => math.max(1, maxY - minY);

  /// Every primitive's own extent, not [StairView.widthMm]: a label printed
  /// above the geometry is part of the view, and a box fitted to the lines
  /// alone puts that label on top of the next view. Notes are excluded - they
  /// are set as text on the sheet, not drawn with the geometry.
  static _Bounds of(StairView v) {
    var minX = double.infinity, maxX = -double.infinity;
    var minY = double.infinity, maxY = -double.infinity;
    void see(double x, double y, [double r = 0]) {
      minX = math.min(minX, x - r);
      maxX = math.max(maxX, x + r);
      minY = math.min(minY, y - r);
      maxY = math.max(maxY, y + r);
    }

    for (final s in v.segs) {
      see(s.a.x, s.a.y);
      see(s.b.x, s.b.y);
    }
    for (final c in v.circles) {
      see(c.centre.x, c.centre.y, c.diaMm / 2);
    }
    for (final a in v.arrows) {
      see(a.from.x, a.from.y);
      see(a.to.x, a.to.y);
    }
    for (final d in v.dims) {
      see(d.a.x, d.a.y);
      see(d.b.x, d.b.y);
    }
    for (final t in v.texts) {
      if (t.isNote) continue;
      final halfW = t.text.length * t.heightMm * 0.32;
      final left = switch (t.align) {
        SheetAlign.left => t.at.x,
        SheetAlign.centre => t.at.x - halfW,
        SheetAlign.right => t.at.x - halfW * 2,
      };
      see(left, t.at.y - t.heightMm * 0.8);
      see(left + halfW * 2, t.at.y + t.heightMm * 1.4);
    }
    if (minX > maxX) {
      return _Bounds(0, 0, v.widthMm, v.heightMm);
    }
    return _Bounds(minX, minY, maxX, maxY);
  }
}

/// The three views this sheet prints, at the scale each one took.
class StairSheetLayout {
  const StairSheetLayout(this.views);
  final List<StairViewScale> views;

  /// One scale for a row of views, from the finest drafting scale at which the
  /// whole row still fits the width and every view still fits the height.
  ///
  /// A row is the honest layout for a drawing area the height of a page's
  /// remainder: three views stacked take three times the height, and the only
  /// way to fit them is to print each one at a scale so coarse the sheet has
  /// gained nothing. Side by side they share one scale and one line of
  /// dimension, which is also how a stair is read on site.
  static StairSheetLayout chooseRow(
    StairSheets sheets, {
    required double maxWidth,
    required double maxHeight,
  }) {
    final views = <StairView>[sheets.side, sheets.plan, sheets.detail];
    final bounds = [for (final v in views) _Bounds.of(v)];
    for (final d in kStairScaleLadder) {
      final ptPerMm = 72 / 25.4 / d;
      final totalW = bounds.fold<double>(0, (a, b) => a + b.widthMm * ptPerMm);
      final tallest = bounds.fold<double>(0, (a, b) => math.max(a, b.heightMm));
      if (totalW <= maxWidth && tallest * ptPerMm <= maxHeight) {
        return StairSheetLayout([
          for (var i = 0; i < views.length; i++)
            StairViewScale(view: views[i], denominator: d, bounds: bounds[i]),
        ]);
      }
    }
    final coarsest = kStairScaleLadder.last;
    final totalMm =
        bounds.fold<double>(0, (a, b) => a + b.widthMm) / coarsest;
    throw StateError(
      'the three views do not fit the sheet side by side at any drafting '
      'scale: they need ${totalMm.toStringAsFixed(0)} mm at 1:$coarsest and '
      'the sheet has ${(maxWidth / (72 / 25.4)).toStringAsFixed(0)} mm wide '
      'by ${(maxHeight / (72 / 25.4)).toStringAsFixed(0)} mm tall',
    );
  }

  /// Picks a scale per view, from [kStairWantedScale] if it fits and from
  /// [kStairScaleLadder] if it does not, and refuses by name when nothing fits.
  ///
  /// The refusal is the point: a view that cannot print at any drafting scale
  /// inside [maxWidth] is a view the sheet cannot carry, and printing it smaller
  /// than the smallest scale is the same defect as printing it at a scale the
  /// label does not name.
  static StairSheetLayout choose(
    StairSheets sheets, {
    required double maxWidth,
    required double maxHeight,
  }) {
    final wanted = <(StairView, String)>[
      (sheets.side, 'SIDE VIEW'),
      (sheets.plan, 'PLAN'),
      (sheets.detail, 'DETAIL'),
    ];
    final picked = <StairViewScale>[];
    for (final (view, name) in wanted) {
      final b = _Bounds.of(view);
      final want = kStairWantedScale[name]!;
      final fit = kStairScaleLadder.where((d) {
        final ptPerMm = 72 / 25.4 / d;
        return b.widthMm * ptPerMm <= maxWidth &&
            b.heightMm * ptPerMm <= maxHeight;
      }).toList();
      if (fit.isEmpty) {
        final coarsest = kStairScaleLadder.last;
        throw StateError(
          'the $name does not fit the sheet at any drafting scale: it needs '
          '${(b.widthMm / coarsest).toStringAsFixed(0)} mm at 1:$coarsest and '
          'the sheet has ${(maxWidth / (72 / 25.4)).toStringAsFixed(0)} mm wide '
          'by ${(maxHeight / (72 / 25.4)).toStringAsFixed(0)} mm tall',
        );
      }
      // The wanted scale if it is among the ones that fit, else the finest that
      // does - never a scale finer than the view's own wanted scale, because a
      // view drawn finer than the sheet wants is a view drawn at a scale the
      // caption was not written for.
      final chosen = fit.contains(want)
          ? want
          : fit.firstWhere((d) => d >= want, orElse: () => fit.last);
      picked.add(StairViewScale(view: view, denominator: chosen, bounds: b));
    }
    return StairSheetLayout(picked);
  }
}

class StairReport {
  StairReport({
    required this.lang,
    required this.project,
    required this.detail,
    this.member = 'Stair',
    this.revision = 'A',
    this.isDemo = false,
    this.date,
    this.sheetNumber = 1,
    this.sheetCount = 1,
  });

  final String lang;
  final Project project;
  final StairDetail detail;
  final String member;
  final String revision;
  final bool isDemo;
  final DateTime? date;
  final int sheetNumber;
  final int sheetCount;

  String get projectName => project.name;

  /// The worst flight: the one the sheet's numbers are about, because a stair
  /// with two flights has two of everything and only one of them governs.
  StairFlight? get worst {
    for (final f in detail.flights) {
      if (f.isWorst) return f;
    }
    return detail.flights.isEmpty ? null : detail.flights.first;
  }

  String get verdictWord {
    if (detail.checks.any((c) => !c.passes && !c.notApplicable && !c.qualitative)) {
      return 'NOT SAFE';
    }
    if (detail.checks.any((c) => c.unverified)) return 'REVIEW';
    return 'SAFE';
  }

  String get verdictNote {
    final failed = detail.checks
        .where((c) => !c.passes && !c.notApplicable && !c.qualitative)
        .map((c) => c.name)
        .toList();
    if (failed.isNotEmpty) {
      return docTr(lang, 'Failing') + ': ' + failed.join(', ');
    }
    final unverified = detail.checks.where((c) => c.unverified).length;
    if (unverified > 0) return '$unverified checks still need review';
    return docTr(lang, 'all checks passed');
  }

  String _f(double v) => v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(1);

  String _tag(String source) =>
      source.contains('CODE') || source.contains('code') ? 'CODE-VERIFIED' : 'ARITHMETIC ONLY';

  /// Every Arabic string the sheet prints goes through the shaper here, once:
  /// a heading or a label handed to the shell unshaped prints its letters
  /// isolated and in the wrong order, which reads as a broken sheet rather than
  /// a broken font.
  List<ReportSection> get sections => [
    for (final s in _rawSections)
      ReportSection(
        shapeArabic(s.heading),
        [
          for (final r in s.rows)
            ReportRow(
              label: shapeArabic(r.label),
              value: r.value,
              unit: r.unit,
              source: shapeArabic(r.source),
              tag: r.tag,
              note: shapeArabic(r.note),
            ),
        ],
        note: shapeArabic(s.note),
      ),
  ];

  List<ReportSection> get _rawSections {
    final s = detail.space;
    final w = worst;
    return [
      ReportSection(docTr(lang, 'Dimensions'), [
        ReportRow(label: docTr(lang, 'Going'), value: _f(s.treadMm), unit: 'mm',
            source: docTr(lang, 'solved space')),
        ReportRow(label: docTr(lang, 'Riser'), value: _f(s.riserMm), unit: 'mm',
            source: docTr(lang, 'solved space')),
        ReportRow(label: docTr(lang, 'Risers'), value: '${s.totalRisers}', unit: '',
            source: docTr(lang, 'solved space')),
        ReportRow(label: docTr(lang, 'Stair width'), value: _f(s.widthMm), unit: 'mm',
            source: 'Landing ${_f(s.midLandingMm)}'),
      ]),
      if (w != null)
        ReportSection(docTr(lang, 'Governing flight'), [
          ReportRow(label: docTr(lang, 'Flight'), value: '${w.index}', unit: '',
              source: docTr(lang, 'the longer flight')),
          ReportRow(label: docTr(lang, 'Span'), value: _f(w.spanMm), unit: 'mm',
              source: docTr(lang, 'stair geometry')),
          ReportRow(label: docTr(lang, 'Thickness'), value: _f(w.thicknessMm), unit: 'mm',
              source: w.thicknessRaisedFromMm == null
                  ? docTr(lang, 'design')
                  : 'raised from ${_f(w.thicknessRaisedFromMm!)}'),
          ReportRow(label: docTr(lang, 'Moment'), value: _f(w.design.momentDesignKnmPerM),
              unit: 'kN.m/m', source: 'ARITHMETIC ONLY'),
        ]),
      ReportSection(docTr(lang, 'Reinforcement'), [
        for (final m in detail.marks)
          ReportRow(
            label: m.mark,
            value: 'Ø${_f(m.diameterMm)} @ ${_f(m.spacingMm)}',
            unit: 'mm',
            source: '${m.role} · ${m.count} × ${_f(m.cutLengthMm)} mm',
            tag: _tag(m.source),
          ),
        ReportRow(label: 'L_d', value: _f(detail.ldMm), unit: 'mm',
            source: docTr(lang, 'Buried length'), tag: 'CODE-VERIFIED'),
      ]),
      // The sheet names the checks that did not pass and counts the ones that
      // did: forty rows of PASS is a sheet nobody reads, and a check that fails
      // buried in the middle of them is a check nobody sees. Nothing is hidden -
      // the count is printed, and the engine still holds every row.
      ReportSection(docTr(lang, 'Checks'), [
        for (final c in detail.checks.where(
          (c) => (!c.passes && !c.notApplicable && !c.qualitative) || c.unverified,
        ))
          ReportRow(
            label: c.name,
            value: c.qualitative
                ? 'FAIL'
                : c.notApplicable
                    ? docTr(lang, 'not applicable')
                    : '${c.value} / ${c.limit}',
            unit: '',
            source: c.source,
            tag: c.unverified ? 'REVIEW' : 'CODE-VERIFIED',
          ),
        ReportRow(
          label: docTr(lang, 'Other checks'),
          value: '${detail.checks.where((c) => c.passes && !c.unverified).length}',
          unit: docTr(lang, 'passed'),
          source: docTr(lang, 'every check that did not pass is named above'),
        ),
      ]),
    ];
  }

  ReportDoc get doc => ReportDoc(
    projectName: projectName,
    title: docTrf(lang, 'Stair sheet', const []),
    subtitle: docTrf(
      lang,
      'ECP 203-2025 · stair · {0} risers · going {1} mm · riser {2} mm',
      ['${detail.space.totalRisers}', _f(detail.space.treadMm), _f(detail.space.riserMm)],
    ),
    meta: [
      ReportRow(label: 'Sheets', value: '$sheetNumber / $sheetCount'),
      ReportRow(
        label: 'Date',
        value: (date ?? DateTime.now()).toIso8601String().substring(0, 10),
      ),
    ],
    sections: sections,
    source: 'engine · stair',
    verdictWord: verdictWord,
    verdictNote: verdictNote,
    drawingNote: shapeArabic(docTr(
        lang,
        'The three views are drawn at the scale printed beside each name, and '
        'the bar under each view is drawn at that same scale: a reader who '
        'measures with the bar must read back the number in the table.',
      )),
  );

  /// The schedule page: the tables a site reads, and no drawing.
  ///
  /// The stair does not fit the slab's one-page shape. A bar schedule, the
  /// governing flight and the checks that did not pass come to more rows than
  /// a page that also carries three drawings can hold, and the shell refuses
  /// the overflow rather than pushing words off the paper. So the set is two
  /// sheets: this one, and [drawingPage].
  pw.Page page(ReportFonts f) {
    final d = doc;
    final flow = <pw.Widget>[
      for (final s in d.sections) ...[
        ReportShell.heading(f, lang, s.heading),
        pw.SizedBox(height: 2),
        for (final r in s.rows)
          ReportShell.row(f, lang, r.label, r.value, r.unit, r.source, r.tag),
        pw.SizedBox(height: 6),
      ],
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTrf(lang, member, const []),
      subtitle: d.subtitle,
      projectName: projectName,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: [for (final m in d.meta) (m.label, m.value)],
      flow: flow,
      drawing: (height) => pw.SizedBox(),
      note: d.drawingNote,
      documentTitle: d.title,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
      showDrawing: false,
    );
  }

  /// The drawing page: the three views, each at the scale it took, and the
  /// legend a reader needs to know what the scale is.
  pw.Page drawingPage(ReportFonts f) {
    final d = doc;
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTrf(lang, member, const []),
      subtitle: docTrf(
        lang,
        'ECP 203-2025 · stair drawings · every view at the scale printed beside it',
        const [],
      ),
      projectName: projectName,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: [
        ('Sheet', '$sheetNumber / $sheetCount'),
        ('Date', (date ?? DateTime.now()).toIso8601String().substring(0, 10)),
      ],
      flow: const [],
      drawing: (height) => _StairSheet(
        f: f,
        sheets: StairDrawing.sheets(detail),
        width: _StairSheet.usableWidth,
        height: height,
      ).build(),
      note: d.drawingNote,
      documentTitle: docTrf(lang, 'Stair drawings', const []),
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
      minDrawingHeight: 150,
    );
  }
}

/// The three views, each at the scale it took, with its bar under it.
class _StairSheet {
  const _StairSheet({
    required this.f,
    required this.sheets,
    required this.width,
    required this.height,
  });

  final ReportFonts f;
  final StairSheets sheets;
  final double width;
  final double height;

  /// The page's own drawing width, in points: A4 less its margins, as the
  /// shell lays it out.
  static const double usableWidth = 519.0;

  /// The room each view keeps under itself for its name, its scale and its bar.
  static const double _captionH = 26.0;
  static const double _pad = 6.0;

  pw.Widget build() {
    final layout = StairSheetLayout.chooseRow(
      sheets,
      maxWidth: width,
      maxHeight: math.max(60, height - _captionH - 2 * _pad),
    );
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final v in layout.views) ...[
          _cell(v),
          pw.SizedBox(width: 10),
        ],
      ],
    );
  }

  pw.Widget _cell(StairViewScale v) {
    final w = v.widthPt + 2 * _pad;
    final h = v.heightPt + _captionH + 2 * _pad;
    return pw.SizedBox(
      width: w,
      height: h,
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: _pad,
            top: _pad,
            child: pw.CustomPaint(
              size: PdfPoint(v.widthPt, v.heightPt),
              painter: (canvas, size) => _paint(canvas, v),
            ),
          ),
          ..._labels(v),
          pw.Positioned(
            left: _pad,
            top: _pad + v.heightPt + 2,
            child: pw.Text(
              '${v.view.title}  ${v.label}',
              style: f.t(6.5, color: DrawingPalette.ink),
            ),
          ),
        ],
      ),
    );
  }

  /// The geometry, drawn at [StairViewScale.ptPerMm] and nothing else.
  void _paint(PdfGraphics g, StairViewScale v) {
    final b = v.bounds;
    PdfPoint at(SheetPoint p) => PdfPoint(
      (p.x - b.minX) * v.ptPerMm,
      v.heightPt - (p.y - b.minY) * v.ptPerMm,
    );

    PdfColor colorOf(SheetLayer layer) => switch (layer) {
      SheetLayer.rebar => DrawingPalette.mainSteel,
      SheetLayer.concrete => DrawingPalette.ink,
      SheetLayer.hidden => DrawingPalette.mesh,
      SheetLayer.dim => DrawingPalette.ink,
      _ => DrawingPalette.ink,
    };

    for (final s in v.view.segs) {
      final a = at(s.a), c = at(s.b);
      g
        ..setColor(colorOf(s.layer))
        ..setLineWidth(s.strong
            ? DrawingPalette.strokeMain
            : s.layer == SheetLayer.dim
                ? DrawingPalette.strokeDim
                : DrawingPalette.strokeOutline);
      if (s.dashed) {
        g.setLineDashPattern([2.6, 1.8]);
      } else {
        g.setLineDashPattern();
      }
      g
        ..moveTo(a.x, a.y)
        ..lineTo(c.x, c.y)
        ..strokePath();
    }
    g.setLineDashPattern();

    for (final c in v.view.circles) {
      final p = at(c.centre);
      final r = c.diaMm / 2 * v.ptPerMm;
      g
        ..setColor(colorOf(c.layer))
        ..setLineWidth(DrawingPalette.strokeOutline)
        ..drawEllipse(p.x, p.y, r, r)
        ..strokePath();
    }

    for (final a in v.view.arrows) {
      final p0 = at(a.from), p1 = at(a.to);
      g
        ..setColor(DrawingPalette.ink)
        ..setLineWidth(DrawingPalette.strokeDim)
        ..moveTo(p0.x, p0.y)
        ..lineTo(p1.x, p1.y)
        ..strokePath();
      _tick(g, p0, p1);
    }

    // The bar: a length a reader can measure with, drawn from the same
    // ptPerMm as the geometry above it.
    final barY = 6.0;
    final barX = 4.0;
    final barPt = v.barPt;
    g
      ..setColor(DrawingPalette.ink)
      ..setLineWidth(DrawingPalette.strokeDim)
      ..moveTo(barX, barY)
      ..lineTo(barX + barPt, barY)
      ..moveTo(barX, barY - 3)
      ..lineTo(barX, barY + 3)
      ..moveTo(barX + barPt, barY - 3)
      ..lineTo(barX + barPt, barY + 3)
      ..strokePath();
  }

  void _tick(PdfGraphics g, PdfPoint a, PdfPoint b) {
    final dx = b.x - a.x, dy = b.y - a.y;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 1e-6) return;
    final ux = dx / len, uy = dy / len;
    const s = 3.0;
    for (final p in [a, b]) {
      g
        ..moveTo(p.x - uy * s, p.y + ux * s)
        ..lineTo(p.x + uy * s, p.y - ux * s);
    }
    g.strokePath();
  }

  /// The view's own labels, as widgets so the sheet's faces set them.
  List<pw.Widget> _labels(StairViewScale v) {
    final b = v.bounds;
    final out = <pw.Widget>[];
    for (final t in v.view.texts) {
      if (t.isNote) continue;
      final x = (t.at.x - b.minX) * v.ptPerMm;
      final y = v.heightPt - (t.at.y - b.minY) * v.ptPerMm;
      final size = math.max(4.5, math.min(t.heightMm * v.ptPerMm, 8.0));
      final style = f.t(size, color: DrawingPalette.ink);
      final w = math.max(20.0, t.text.length * size * 0.55);
      final left = switch (t.align) {
        SheetAlign.left => x,
        SheetAlign.centre => x - w / 2,
        SheetAlign.right => x - w,
      };
      out.add(pw.Positioned(
        left: _pad + left,
        top: _pad + y - size,
        child: pw.SizedBox(
          width: w,
          child: pw.Text(
            t.text,
            style: style,
            textAlign: switch (t.align) {
              SheetAlign.left => pw.TextAlign.left,
              SheetAlign.centre => pw.TextAlign.center,
              SheetAlign.right => pw.TextAlign.right,
            },
          ),
        ),
      ));
    }
    // The bar's own label: the length it measures, at the same scale.
    final metres = v.barMetres;
    out.add(pw.Positioned(
      left: _pad + 4 + v.barPt + 4,
      top: _pad + v.heightPt - 7,
      child: pw.Text(
        '${metres.toStringAsFixed(metres < 1 ? 2 : 0)} m',
        style: f.t(6, color: DrawingPalette.ink),
      ),
    ));
    return out;
  }
}
