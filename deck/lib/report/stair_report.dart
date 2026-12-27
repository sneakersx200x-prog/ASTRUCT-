import 'dart:math' as math;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/stair/stair_detailing.dart';
import '../engine/design/stair/sheet_labels.dart';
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

/// The coarsest a view may print and still be a drawing someone can build from.
///
/// Without this the search traded the side view away to buy the plan a finer
/// scale - 1:100 for 1:25 - and a sum of reciprocals cannot tell that the side
/// view is the drawing the steel is read off. These are floors, not wishes:
/// anything finer is welcome, anything coarser is not a shop drawing.
const Map<String, int> kStairReadableFloor = {
  'SIDE VIEW': 50,
  'PLAN': 50,
  'DETAIL': 10,
};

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
    // The scale is a function of the body alone: the concrete, the steel, the
    // marks and the dimension lines. A label never decides the scale - a scale
    // that depends on its own labels is a drawing that lies to the reader.
    final b = SheetLabelLayout.bodyBounds(v);
    return _Bounds(b.minX, b.minY, b.maxX, b.maxY);
  }
}

/// How the three views sit on the sheet.
enum StairArrangement {
  /// Side view down the left, plan and detail side by side on the right.
  sideLeftPairRow,

  /// Side view down the left, plan above detail on the right.
  sideLeftPairStacked,

  /// Side view across the top, plan and detail side by side under it.
  sideTopPairRow,
}

/// The three views at the scales they took, and how they are arranged.
///
/// [chooseScales] decides all three together. Choosing each view's scale on its
/// own and hoping the sum fits is what lost the detail off the page: every view
/// fitted its own box and the three boxes together did not fit the sheet.
class StairSheetFit {
  const StairSheetFit({
    required this.arrangement,
    required this.side,
    required this.plan,
    required this.detail,
  });

  final StairArrangement arrangement;
  final StairViewScale side;
  final StairViewScale plan;
  final StairViewScale detail;

  List<StairViewScale> get views => [side, plan, detail];

  /// The footprint of the chosen set, in points, with the label bands and the
  /// captions counted. The test uses this to prove the set fits.
  (double width, double height) footprint({
    required double band,
    required double captionH,
    required double barBand,
    double gap = 14,
  }) {
    double w(StairViewScale v) => v.widthPt + 2 * band;
    double h(StairViewScale v) => v.heightPt + 2 * band + captionH + barBand;
    return switch (arrangement) {
      StairArrangement.sideLeftPairRow => (
          w(side) + gap + w(plan) + gap + w(detail),
          math.max(h(side), math.max(h(plan), h(detail))),
        ),
      StairArrangement.sideLeftPairStacked => (
          w(side) + gap + math.max(w(plan), w(detail)),
          math.max(h(side), h(plan) + gap + h(detail)),
        ),
      StairArrangement.sideTopPairRow => (
          math.max(w(side), w(plan) + gap + w(detail)),
          h(side) + gap + math.max(h(plan), h(detail)),
        ),
    };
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

  /// One view at one drafting scale, with its body measured. Public so a test
  /// can ask what a set of scales would measure without rebuilding the sheet.
  static StairViewScale scaleOf(StairView view, int denominator) =>
      StairViewScale(
        view: view,
        denominator: denominator,
        bounds: _Bounds.of(view),
      );

  /// All three scales at once: the finest set that fits the sheet, searched
  /// over every arrangement and every scale on the ladder.
  ///
  /// The readable floor is the engineering in this function. A sum of
  /// reciprocals cannot tell that the side view is the drawing the steel is
  /// read off and the plan is the drawing the layout is read off: left to
  /// itself it will print the side view at 1:100 to buy the plan 1:25, and the
  /// sheet will look optimised and be unbuildable. The floor is what tells the
  /// search what matters. It is a floor, not a wish: finer is welcome.
  ///
  /// The sheet has one budget, not three. Each view's cell is its body at the
  /// view's scale plus the label band on both sides, the caption above and the
  /// scale bar; the arrangement decides how those cells add up, so the
  /// arrangement is part of the search. The finest set wins: the sum of the
  /// three reciprocal denominators is the readability the sheet gets for its
  /// paper, and the arrangement earlier in [StairArrangement] wins a tie
  /// because a pair side by side reads better than a pair stacked.
  static StairSheetFit chooseScales(
    StairSheets sheets, {
    required double width,
    required double height,
    required double band,
    required double captionH,
    required double barBand,
    double gap = 14,
  }) {
    final views = <String, StairView>{
      'SIDE VIEW': sheets.side,
      'PLAN': sheets.plan,
      'DETAIL': sheets.detail,
    };
    final bounds = {
      for (final e in views.entries) e.key: _Bounds.of(e.value),
    };
    StairViewScale at(String name, int d) => StairViewScale(
      view: views[name]!,
      denominator: d,
      bounds: bounds[name]!,
    );

    StairSheetFit? best;
    double bestScore = -1;
    for (final a in StairArrangement.values) {
      for (final ds in kStairScaleLadder) {
        for (final dp in kStairScaleLadder) {
          for (final dd in kStairScaleLadder) {
            final fit = StairSheetFit(
              arrangement: a,
              side: at('SIDE VIEW', ds),
              plan: at('PLAN', dp),
              detail: at('DETAIL', dd),
            );
            final (w, h) = fit.footprint(
              band: band,
              captionH: captionH,
              barBand: barBand,
              gap: gap,
            );
            if (w > width || h > height) continue;
            // A set that keeps every view readable beats a set that buys one
            // view a finer scale with another view's legibility.
            final aboveFloor = ds <= kStairReadableFloor['SIDE VIEW']! &&
                dp <= kStairReadableFloor['PLAN']! &&
                dd <= kStairReadableFloor['DETAIL']!;
            final score = (aboveFloor ? 10 : 0) + 1 / ds + 1 / dp + 1 / dd;
            if (score > bestScore) {
              bestScore = score;
              best = fit;
            }
          }
        }
      }
    }
    if (best == null) {
      final coarsest = kStairScaleLadder.last;
      final ptPerMm = 72 / 25.4 / coarsest;
      throw StateError(
        'the three views do not fit the sheet at any drafting scale in any '
        'arrangement: at 1:$coarsest they need '
        '${((bounds['SIDE VIEW']!.widthMm + bounds['PLAN']!.widthMm) * ptPerMm).toStringAsFixed(0)}'
        ' pt across and the sheet has ${width.toStringAsFixed(0)} by '
        '${height.toStringAsFixed(0)} pt',
      );
    }
    return best;
  }

  /// Picks a scale per view, from [kStairWantedScale] if it fits and from
  /// [kStairScaleLadder] if it does not, and refuses by name when nothing fits.
  ///
  /// The refusal is the point: a view that cannot print at any drafting scale
  /// inside [maxWidth] is a view the sheet cannot carry, and printing it smaller
  /// than the smallest scale is the same defect as printing it at a scale the
  /// label does not name.
  /// One view, at the largest scale on the ladder that fits its box.
  ///
  /// The sheet used to choose a scale for a row of three views and then print
  /// every label at a size clamped to 8 pt: the geometry scaled with the view
  /// and the text did not, so at 1:75 the plan's labels printed on top of one
  /// another. A view's scale is now chosen against the box it is given, and the
  /// box is the page.
  static StairViewScale chooseOne(
    StairView view,
    String name, {
    required double maxWidth,
    required double maxHeight,
  }) {
    final b = _Bounds.of(view);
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
        'the box has ${(maxWidth / (72 / 25.4)).toStringAsFixed(0)} mm wide '
        'by ${(maxHeight / (72 / 25.4)).toStringAsFixed(0)} mm tall',
      );
    }
    // The largest scale that fits: the page is the budget, and a view printed
    // at 1:75 in a box that would take 1:40 is a drawing nobody can read off.
    return StairViewScale(view: view, denominator: fit.first, bounds: b);
  }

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
        // The header prints the sheet number already; a second copy under it
        // was the same fact twice on one page.
        ('Date', (date ?? DateTime.now()).toIso8601String().substring(0, 10)),
      ],
      flow: const [],
      drawing: (height) => _StairSheet(
        f: f,
        sheets: StairDrawing.sheets(detail),
        marks: detail.marks,
        width: _StairSheet.usableWidth,
        height: height,
      ).build(),
      // A sheet of views prints on the paper views are printed on. A4 portrait
      // cannot hold an 8.3 m unfolded stair, a plan and a detail with their
      // labels: it holds them by shrinking the scale, which is a drawing that
      // fits the paper by being wrong about itself.
      paper: ReportShell.viewSheetPaper,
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
    required this.marks,
    required this.width,
    required this.height,
  });

  final ReportFonts f;
  final StairSheets sheets;

  /// The bars this sheet draws, from the same detail the views are drawn from.
  /// The schedule under the views reads these and nothing else, so the table
  /// and the drawing cannot disagree about a diameter or a count.
  final List<StairBarMark> marks;
  final double width;
  final double height;

  /// The page's own drawing width, in points: A4 less its margins, as the
  /// shell lays it out.
  static const double usableWidth = 1114.0;

  /// The room each view keeps under itself for its name, its scale and its bar.
  static const double _captionH = 26.0;

  /// A band above the drawing for the scale bar, so the bar is never drawn on
  /// the view's own top line. Moving the bar from the bottom to the top only
  /// moved the collision: it needs a band of its own.
  static const double _barBand = 15.0;

  /// The room the labels get on each side of the drawing, in points of paper.
  /// A paper measure, so it does not move when the scale does - which is what
  /// keeps the scale a function of the body alone.
  static const double _labelBand = 46.0;
  static const double _pad = 6.0;

  /// The bar schedule under the views: one row a mark, plus its header.
  double get _scheduleHeight => 16 + marks.length * 11.5 + 6;

  pw.Widget build() {
    const gap = 14.0;
    // The schedule is part of the sheet, so its height comes out of the box the
    // views are fitted into. Placed after the fact it would print over the
    // drawing, and the drawing would be laid out for paper it does not have.
    final blockH = marks.isEmpty ? 0.0 : _scheduleHeight;
    final fit = StairSheetLayout.chooseScales(
      sheets,
      width: width,
      height: height - blockH,
      band: _labelBand,
      captionH: _captionH,
      barBand: _barBand,
      gap: gap,
    );
    final side = fit.side;
    final plan = fit.plan;
    final detail = fit.detail;
    final views = switch (fit.arrangement) {
      StairArrangement.sideLeftPairRow => pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _cell(side),
          pw.SizedBox(width: gap),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _cell(plan),
              pw.SizedBox(width: gap),
              _cell(detail),
            ],
          ),
        ],
      ),
      StairArrangement.sideLeftPairStacked => pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _cell(side),
          pw.SizedBox(width: gap),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _cell(plan),
              pw.SizedBox(height: gap),
              _cell(detail),
            ],
          ),
        ],
      ),
      StairArrangement.sideTopPairRow => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _cell(side),
          pw.SizedBox(height: gap),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _cell(plan),
              pw.SizedBox(width: gap),
              _cell(detail),
            ],
          ),
        ],
      ),
    };
    if (marks.isEmpty) return views;
    // The schedule sits at the foot of the drawing area, where a shop drawing
    // puts it: the views take the room above it and the white paper falls
    // between the two, not under the whole sheet.
    return pw.SizedBox(
      height: height,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          views,
          _schedule(),
        ],
      ),
    );
  }

  /// The bar schedule: mark, count, diameter, spacing, cut length, mass.
  ///
  /// Every number here is read off [marks], which is the same list the views
  /// are drawn from. A schedule typed beside a drawing is the defect this
  /// avoids: the wall sheet said Ø8 in its table and Ø10 in its note, and both
  /// were written by hand.
  pw.Widget _schedule() {
    pw.Widget cell(String text, double w, {bool head = false}) => pw.SizedBox(
      width: w,
      child: pw.Text(
        text,
        style: f.t(head ? 6.2 : 6.0, color: DrawingPalette.ink),
        maxLines: 1,
        softWrap: false,
      ),
    );
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'BAR SCHEDULE',
          style: f.t(6.5, color: DrawingPalette.ink),
        ),
        pw.SizedBox(height: 3),
        pw.Row(children: [
          cell('MARK', 44, head: true),
          cell('WHAT IT DOES', 250, head: true),
          cell('DIA', 30, head: true),
          cell('@ mm', 40, head: true),
          cell('NO.', 34, head: true),
          cell('CUT mm', 52, head: true),
          cell('kg', 44, head: true),
        ]),
        pw.SizedBox(height: 2),
        for (final m in marks)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2.5),
            child: pw.Row(children: [
              cell(m.mark, 44),
              cell(m.role, 250),
              cell('Ø${m.diameterMm.round()}', 30),
              cell(m.spacingMm.round().toString(), 40),
              cell('${m.count}', 34),
              cell(m.cutLengthMm.round().toString(), 52),
              cell(m.massKg.toStringAsFixed(2), 44),
            ]),
          ),
      ],
    );
  }

  pw.Widget _cell(StairViewScale v) {
    final layout = SheetLabelLayout.of(
      v.view,
      widthPt: v.widthPt,
      heightPt: v.heightPt,
      ptPerMm: v.ptPerMm,
      band: _labelBand,
    );
    final w = v.widthPt + 2 * _labelBand + 2 * _pad;
    final h = v.heightPt + 2 * _labelBand + _captionH + 2 * _pad;
    return pw.SizedBox(
      width: w,
      height: h,
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: _pad + _labelBand,
            top: _pad + _captionH + _labelBand,
            child: pw.CustomPaint(
              size: PdfPoint(v.widthPt, v.heightPt + _barBand),
              painter: (canvas, size) => _paint(canvas, v, layout),
            ),
          ),
          ..._labels(v, layout),
          // The caption goes ABOVE the view. Under it, it landed on the view's
          // own bottom label - `SIDE VIEW` printed on the scale bar - because a
          // view's own text reaches the bottom of its box.
          pw.Positioned(
            left: _pad,
            top: _pad,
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
  void _paint(PdfGraphics g, StairViewScale v, SheetLabelLayout layout) {
    final b = v.bounds;
    PdfPoint at(SheetPoint p) => PdfPoint(
      (p.x - b.minX) * v.ptPerMm,
      _barBand + v.heightPt - (p.y - b.minY) * v.ptPerMm,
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

    // The dimensions. Their lines and their numbers were both missing: the
    // dims were read for the view's bounds and never drawn, so the sheet had
    // dimension lines with no figures - worse than an empty sheet, because it
    // looks measured.
    for (final d in v.view.dims) {
      final dx = d.b.x - d.a.x, dy = d.b.y - d.a.y;
      final len = math.sqrt(dx * dx + dy * dy);
      if (len < 1e-6) continue;
      final nx = -dy / len, ny = dx / len;
      final a = SheetPoint(d.a.x + nx * d.offset, d.a.y + ny * d.offset);
      final b = SheetPoint(d.b.x + nx * d.offset, d.b.y + ny * d.offset);
      final pa = at(a), pb = at(b);
      g
        ..setColor(DrawingPalette.ink)
        ..setLineWidth(DrawingPalette.strokeDim)
        ..setLineDashPattern()
        ..moveTo(pa.x, pa.y)
        ..lineTo(pb.x, pb.y)
        ..strokePath();
      for (final (from, tick) in [(d.a, pa), (d.b, pb)]) {
        final pf = at(from);
        g
          ..moveTo(pf.x, pf.y)
          ..lineTo(tick.x, tick.y)
          ..strokePath();
        g
          ..moveTo(tick.x - 2.4, tick.y - 2.4)
          ..lineTo(tick.x + 2.4, tick.y + 2.4)
          ..strokePath();
      }
    }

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
      // A head, not a dimension tick. The plan's direction-of-travel lines
      // were drawn with a tick at each end, which is how a dimension line is
      // drawn: the reader saw a dimension with no figure on it.
      final dx = p1.x - p0.x, dy = p1.y - p0.y;
      final len = math.sqrt(dx * dx + dy * dy);
      if (len > 1e-6) {
        final ux = dx / len, uy = dy / len;
        const head = 6.0;
        const spread = 0.42;
        for (final sgn in [1.0, -1.0]) {
          final ax = ux * math.cos(spread * sgn) - uy * math.sin(spread * sgn);
          final ay = ux * math.sin(spread * sgn) + uy * math.cos(spread * sgn);
          g
            ..moveTo(p1.x, p1.y)
            ..lineTo(p1.x - ax * head, p1.y - ay * head);
        }
        g.strokePath();
      }
    }

    // The bar: a length a reader can measure with, drawn from the same
    // ptPerMm as the geometry above it.
    // At the TOP of the box, under the caption. At the bottom it landed on the
    // view's own lowest label, which is where every view puts its last line.

    // A label with no line to its point is the defect the user named: the
    // reader cannot tell what it belongs to. Every placed label gets a leader
    // from its own box to its own anchor, and nothing is hand-placed.
    for (final l in layout.placed) {
      final boxH = l.size * 1.25;
      final cx = l.anchorX.clamp(l.left, l.left + l.width);
      final cy = l.anchorY.clamp(l.top, l.top + boxH);
      if (cx == l.anchorX && cy == l.anchorY) continue;
      g
        ..setColor(DrawingPalette.ink)
        ..setLineWidth(0.35)
        ..setLineDashPattern()
        ..moveTo(cx, cy)
        ..lineTo(l.anchorX, l.anchorY)
        ..strokePath();
    }
  }

  /// The view's own labels, as widgets so the sheet's faces set them.
  List<pw.Widget> _labels(StairViewScale v, SheetLabelLayout layout) {
    final out = <pw.Widget>[];
    for (final l in layout.placed) {
      if (l.isBalloon) {
        out.add(pw.Positioned(
          left: _pad + l.left - 5,
          top: _pad + _captionH + l.top - 5,
          child: pw.Container(
            width: 10,
            height: 10,
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              border: pw.Border.all(color: DrawingPalette.ink, width: 0.6),
              color: PdfColors.white,
            ),
            alignment: pw.Alignment.center,
            child: pw.Text(
              '${l.balloon}',
              style: f.t(4.6, color: DrawingPalette.ink),
            ),
          ),
        ));
        continue;
      }
      final text = pw.Text(
        l.text,
        style: f.t(l.size, color: DrawingPalette.ink),
        maxLines: 1,
        softWrap: false,
        textAlign: pw.TextAlign.center,
      );
      out.add(pw.Positioned(
        left: _pad + _labelBand + l.left,
        top: _pad + _captionH + _labelBand + l.top,
        child: pw.SizedBox(
          width: l.width,
          // A dimension's figure sits on its line: it gets a white box so the
          // line does not print through the digits.
          child: l.mask
              ? pw.Container(color: PdfColors.white, child: text)
              : text,
        ),
      ));
    }
    if (layout.listed.isNotEmpty) {
      // The table the balloons point at. Every word that did not fit the band
      // is here in full: a label is never cut to fit.
      out.add(pw.Positioned(
        left: _pad,
        top: _pad + _captionH + _labelBand + v.heightPt + _barBand + 2,
        child: pw.SizedBox(
          width: v.widthPt + 2 * _labelBand,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final line in layout.listed)
                pw.Text(
                  line,
                  style: f.t(5.6, color: DrawingPalette.ink),
                  maxLines: 1,
                  softWrap: false,
                ),
            ],
          ),
        ),
      ));
    }
    // The bar, in the caption's own band at the right-hand end of the view:
    // a scale in the corner of the drawing it measures, never over it.
    final metres = v.barMetres;
    final barLabel = '${metres.toStringAsFixed(metres < 1 ? 2 : 0)} m';
    final labelW = barLabel.length * 6 * 0.55;
    final barLeft = _pad + math.max(2.0, v.widthPt - v.barPt - labelW - 6);
    out.add(pw.Positioned(
      left: barLeft,
      top: _pad + 2,
      child: pw.SizedBox(
        width: v.barPt,
        height: 10,
        child: pw.CustomPaint(
          size: PdfPoint(v.barPt, 10),
          painter: (g, size) {
            g
              ..setColor(DrawingPalette.ink)
              ..setLineWidth(DrawingPalette.strokeDim)
              ..moveTo(0, 4)
              ..lineTo(v.barPt, 4)
              ..moveTo(0, 1)
              ..lineTo(0, 7)
              ..moveTo(v.barPt, 1)
              ..lineTo(v.barPt, 7)
              ..strokePath();
          },
        ),
      ),
    ));
    out.add(pw.Positioned(
      left: barLeft + v.barPt + 4,
      top: _pad + 1,
      child: pw.Text(
        barLabel,
        style: f.t(6, color: DrawingPalette.ink),
      ),
    ));
    return out;
  }
}
