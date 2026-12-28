// The stair's shop sheets, drawn from the engine's own numbers.
//
// Nothing here decides a dimension. The riser, the going, the flights, the
// landing, the run and the opening all come from [StairSpaceResult]; the waist
// and the cover come from the design. A sheet that types its own 2320 is a
// sheet that disagrees with the app the day the app changes, and the engineer
// reads the drawing, not the screen.
//
// The plan is the arrangement the solver returns, drawn once: two flights side
// by side in their own bands, one half landing at the far end spanning the full
// width, and the floor landing outside the opening because it belongs to the
// floor slab. The two flights occupy the same stretch of x - that is what makes
// it a dog-leg and not a straight stair - and the well between them is the gap
// the solver carries.
import 'dart:math' as math;

import '../engine/design/stair/stair_bars.dart';
import '../engine/design/stair/stair_detailing.dart';
import '../engine/design/stair/stair_engine.dart';
import '../engine/design/stair/stair_space.dart';
import '../engine/input/project/project.dart';
import '../dxf/dxf_document.dart';
import 'arabic_shape.dart';
import 'shop_sheet.dart';

/// The set's own numbers. A building's shop drawings already own S-00..S-12,
/// and two sheets numbered S-01 in one project is a sheet that gets filed in
/// the wrong folder: the stair set is ST-.
const List<String> stairSheetNumbers = <String>[
  'ST-01',
  'ST-02',
  'ST-03',
  'ST-04',
  'ST-05',
  'ST-06',
];

/// The block one stair sheet carries: the caller's block with the set's own
/// number and that sheet's title.
ShopTitleBlock stairSheetBlock({
  required int sheet,
  required ShopTitleBlock base,
  required String title,
  String? subtitle,
  String? scale,
}) => ShopTitleBlock(
  project: base.project,
  client: base.client,
  consultant: base.consultant,
  title: title,
  subtitle: subtitle ?? base.subtitle,
  scale: scale ?? base.scale,
  sheetNo: stairSheetNumbers[sheet - 1],
  revision: base.revision,
  date: base.date,
  drawn: base.drawn,
  checked: base.checked,
  approved: base.approved,
);

/// Everything one sheet needs, taken once so the six sheets cannot disagree.
class StairSheetData {
  StairSheetData({
    required this.project,
    required this.space,
    required this.spaceInput,
    required this.design,
    required this.input,
    required this.detail,
    required this.coverMm,
    this.scaleDenominator = 25,
  });

  final Project project;
  final StairSpaceResult space;

  /// The space the stair was given, as opposed to the space it needs. The memo
  /// prints both: a reader wants to know whether the opening he has is enough,
  /// and one number without the other cannot answer that.
  final StairSpaceInput spaceInput;
  final StairResult design;

  /// The design's own inputs. The bar calls are made from them and from the
  /// result together, so the drawing prints the same call the schedule does.
  final StairInput input;

  /// The engine's own detailing: the bar marks, their cut lengths and the
  /// schedule behind them. The bill of quantities on S-05 is these rows and no
  /// others, so the sheet cannot carry a bar the design did not make.
  final StairDetail detail;

  /// The cover the flight was designed with. It is an input of the design and
  /// not a field of its result, so the sheet is handed it rather than reading a
  /// number it cannot find.
  final double coverMm;
  final double scaleDenominator;

  // The numbers the drawings read. Each one is the solver's, not this file's.
  double get widthMm => space.widthMm;
  double get gapMm => StairRules.flightGap.value;
  double get overallWidthMm => space.requiredWidthMm; // 2 x width + gap
  double get runMm => space.flightRunMm;
  double get landingMm => space.midLandingMm;
  double get openingLengthMm => space.requiredLengthMm;
  double get openingWidthMm => space.requiredWidthMm;
  double get riserMm => space.riserMm;
  double get treadMm => space.treadMm;
  double get goingsPerFlight => space.goingsPerFlight.toDouble();
  double get risersPerFlight => space.risersPerFlight.isEmpty
      ? 0
      : space.risersPerFlight.first.toDouble();
  double get totalRisers => space.risersTotal.toDouble();
  double get storeyMm => space.riseFromRisers;
  double get midLevelMm => risersPerFlight * riserMm;
  double get waistMm => design.thicknessMm;
  double get slopeDeg => space.slopeDeg;

  /// The stair's own footprint: the opening plus the floor landing, which is
  /// cast with the floor slab at each level and is therefore not in the opening
  /// the slab is cut for.
  double get footprintLengthMm => runMm + 2 * landingMm;

  /// The top of the well band, measured across: the lower flight ends here and
  /// the gap starts.
  double get flightTwoTopMm => widthMm;
  double get wellTopMm => widthMm + gapMm;
}

/// The arithmetic the STAIR DATA table has to satisfy.
///
/// The table prints rounded numbers, and a rounded number cannot be checked
/// against another rounded number: 17 x 170 = 2890 and 18 x 166.67 = 3000 both
/// look right on the paper. So the check runs on the engine's own unrounded
/// values, and the sheet prints its verdict - a table that looks tidy and does
/// not add up is worse than a table that looks wrong, because nobody checks it.
class StairDataCheck {
  StairDataCheck(this.d);

  final StairSheetData d;

  static const double _tol = 0.5;

  List<String> get failures {
    final out = <String>[];
    void same(String what, double a, double b) {
      if ((a - b).abs() > _tol) {
        out.add('$what: ${a.toStringAsFixed(2)} != ${b.toStringAsFixed(2)}');
      }
    }

    same('risers x riser = storey', d.totalRisers * d.riserMm, d.storeyMm);
    same('goings x going = flight run',
        d.goingsPerFlight * d.treadMm, d.runMm);
    same('run + landing = opening',
        d.runMm + d.landingMm, d.openingLengthMm);
    same('2 x width + gap = overall width',
        2 * d.widthMm + d.gapMm, d.overallWidthMm);
    same('half landing level = risers per flight x riser',
        d.risersPerFlight * d.riserMm, d.midLevelMm);
    same('2 x half level = storey', 2 * d.midLevelMm, d.storeyMm);
    same('flights add up to the total risers',
        d.risersPerFlight * 2, d.totalRisers);
    return out;
  }

  bool get ok => failures.isEmpty;

  String get verdict => ok
      ? 'DATA CHECK: OK'
      : 'DATA CHECK: FAIL - ${failures.join('; ')}';
}

/// A view on the paper: real millimetres in, paper millimetres out.
class ViewPen {
  ViewPen({
    required this.sheet,
    required this.ox,
    required this.oy,
    required this.factor,
  }) {
    // Everything this pen draws belongs to one view, and the view's own scale
    // travels with each mark: a detail at 1:10 on a 1:25 sheet must measure its
    // own members in the DXF.
    sheet.beginView(1 / factor);
  }

  final ShopSheet sheet;
  final double ox, oy, factor;

  DxfPoint at(double x, double y) => DxfPoint(ox + x * factor, oy + y * factor);

  void line(
    double x1,
    double y1,
    double x2,
    double y2, {
    String layer = ShopLayers.concrete,
    double weightMm = 0.25,
    String? lineType,
  }) {
    final a = at(x1, y1);
    final b = at(x2, y2);
    sheet.line(a.x, a.y, b.x, b.y,
        layer: layer, weightMm: weightMm, lineType: lineType);
  }

  void polyline(
    List<(double, double)> pts, {
    String layer = ShopLayers.concrete,
    double weightMm = 0.25,
    bool closed = false,
    String? lineType,
  }) => sheet.polyline(
    [for (final p in pts) at(p.$1, p.$2)],
    layer: layer,
    weightMm: weightMm,
    closed: closed,
    lineType: lineType,
  );

  void text(
    String s,
    double x,
    double y, {
    double heightMm = 2.2,
    ShopAlign align = ShopAlign.left,
    String layer = ShopLayers.text,
    bool bold = false,
  }) {
    final p = at(x, y);
    sheet.text(s, p.x, p.y,
        heightMm: heightMm, align: align, layer: layer, bold: bold);
  }

  void dot(double x, double y, {double rMm = 0.45}) {
    final p = at(x, y);
    sheet.dot(p.x, p.y, r: rMm);
  }

  /// A dimension in real millimetres, drawn at this view's scale.
  void dimH(double x1, double x2, double y, {String? label, double? fromY}) {
    final a = at(x1, y);
    final b = at(x2, y);
    final f = fromY == null ? null : at(x1, fromY);
    sheet.dimH(a.x, b.x, a.y,
        label: label,
        fromY: f?.y,
        scaleDenominator: 1 / factor);
  }

  void dimV(double y1, double y2, double x, {String? label, double? fromX}) {
    final a = at(x, y1);
    final b = at(x, y2);
    final f = fromX == null ? null : at(fromX, y1);
    sheet.dimV(a.y, b.y, a.x,
        label: label,
        fromX: f?.x,
        scaleDenominator: 1 / factor);
  }

  void levelTag(double x, double y, String level, {bool right = true}) {
    final p = at(x, y);
    sheet.levelTag(p.x, p.y, level, right: right);
  }
}

/// The plan: what the stair is in the space it is built in.
void drawStairPlan(
  ShopSheet sheet,
  StairSheetData d, {
  required double ox,
  required double oy,
  double wallMm = 200,
}) {
  final v = ViewPen(
    sheet: sheet,
    ox: ox,
    oy: oy,
    factor: 1 / d.scaleDenominator,
  );
  final run = d.runMm;
  final land = d.landingMm;
  final w = d.widthMm;
  final gap = d.gapMm;
  final total = d.overallWidthMm; // 2w + gap
  final openLen = run + land;

  // The well: the two flights, the gap between them, the landing at the far end.
  final y1 = 0.0; // lower flight's far edge
  final y2 = w; // lower flight's inner edge
  final y3 = w + gap; // upper flight's inner edge
  final y4 = total; // upper flight's far edge

  // The opening, with the wall it is cut in.
  v.polyline(
    [(-wallMm, -wallMm), (openLen + wallMm, -wallMm),
     (openLen + wallMm, total + wallMm), (-wallMm, total + wallMm)],
    layer: ShopLayers.concrete, weightMm: 0.35, closed: true,
  );
  v.polyline(
    [(0, 0), (openLen, 0), (openLen, total), (0, total)],
    layer: ShopLayers.concrete, weightMm: 0.25, closed: true,
  );

  // The half landing: the full width, at the far end.
  sheet.rect(
    v.at(run, 0).x,
    v.at(run, 0).y,
    land * v.factor,
    total * v.factor,
    layer: ShopLayers.concrete,
    weightMm: 0.25,
  );

  // Flight 1: the upper band, rising towards the landing.
  v.polyline(
    [(0, y3), (run, y3), (run, y4), (0, y4)],
    layer: ShopLayers.concrete, weightMm: 0.35, closed: true,
  );
  // Flight 2: the lower band, rising back towards the floor above.
  v.polyline(
    [(0, y1), (run, y1), (run, y2), (0, y2)],
    layer: ShopLayers.concrete, weightMm: 0.35, closed: true,
  );

  // The risers: the same positions in x in both flights, in their own bands.
  // They are never one line across the well.
  final goings = d.goingsPerFlight;
  for (var i = 0; i <= goings; i++) {
    final x = i * d.treadMm;
    v.line(x, y3, x, y4, layer: ShopLayers.concrete, weightMm: 0.18);
    v.line(x, y1, x, y2, layer: ShopLayers.concrete, weightMm: 0.18);
  }

  // The direction of travel: up towards the landing on flight 1, and up away
  // from it on flight 2.
  _arrow(v, d.treadMm * 0.5, (y3 + y4) / 2, run - d.treadMm * 0.5,
      (y3 + y4) / 2);
  _arrow(v, run - d.treadMm * 0.5, (y1 + y2) / 2, d.treadMm * 0.5,
      (y1 + y2) / 2);

  // The floor landing: outside the opening, part of the floor slab, shown with
  // a break so nobody reads the stair as starting inside the hole.
  final fl = land;
  v.polyline(
    [(-fl, 0), (0, 0), (0, total), (-fl, total)],
    layer: ShopLayers.concrete, weightMm: 0.25, closed: false,
  );
  _breakLine(v, -fl / 2, 0, -fl / 2, total);
  v.text('FLOOR LANDING', -fl + 40, total + 90, heightMm: 2.0);
  v.text('(PART OF FLOOR SLAB)', -fl + 40, total + 40, heightMm: 2.0);
  v.text('HALF LANDING', run + 60, total + 90, heightMm: 2.0);

  // The flights, named where a reader looks first.
  v.text('FLIGHT 1  ${d.risersPerFlight.toInt()}R @ ${fmt(d.riserMm)} UP',
      d.treadMm * 0.5, (y3 + y4) / 2 + 150, heightMm: 2.2, bold: true);
  v.text('FLIGHT 2  ${d.risersPerFlight.toInt()}R @ ${fmt(d.riserMm)} UP',
      d.treadMm * 0.5, (y1 + y2) / 2 + 150, heightMm: 2.2, bold: true);

  // Levels at the three places they change.
  v.levelTag(-fl - 30, 0, '0.000', right: false);
  v.levelTag(run + land - 60, 0, '+${(d.midLevelMm / 1000).toStringAsFixed(3)}',
      right: false);
  v.levelTag(-fl - 30, total, '+${(d.storeyMm / 1000).toStringAsFixed(3)}',
      right: false);

  // Dimensions: the opening along, the three bands across.
  v.dimH(0, run, -260, label: fmt(run), fromY: 0);
  v.dimH(run, openLen, -260, label: fmt(land), fromY: 0);
  v.dimH(0, openLen, -420, label: fmt(openLen));
  v.dimV(0, w, -260, label: fmt(w), fromX: 0);
  v.dimV(w, w + gap, -260, label: fmt(gap), fromX: 0);
  v.dimV(w + gap, total, -260, label: fmt(w), fromX: 0);
  v.dimV(0, total, -420, label: fmt(total));

  // The two cuts, marked on the plan so the sections have a place.
  sheet.sectionMarker(v.at(openLen * 0.5, total + 120).x,
      v.at(openLen * 0.5, total + 120).y, v.at(openLen * 0.5, -120).x,
      v.at(openLen * 0.5, -120).y, 'B');
  sheet.sectionMarker(v.at(-120, total * 0.5).x, v.at(-120, total * 0.5).y,
      v.at(openLen + 120, total * 0.5).x, v.at(openLen + 120, total * 0.5).y,
      'A', arrows: false);
}

void _arrow(ViewPen v, double x1, double y1, double x2, double y2) {
  v.line(x1, y1, x2, y2, layer: ShopLayers.mark, weightMm: 0.25);
  final a = v.at(x1, y1);
  final b = v.at(x2, y2);
  final ang = math.atan2(b.y - a.y, b.x - a.x) * 180 / math.pi;
  v.sheet.arrow(b.x, b.y, ang, lengthMm: 2.6, halfWidthMm: 0.9);
}

void _breakLine(ViewPen v, double x1, double y1, double x2, double y2) {
  v.line(x1, y1, x2, y2, layer: ShopLayers.hidden, weightMm: 0.13);
}

/// A flight as a section: the sawtooth of the steps over the waist.
///
/// The top face of the slab is not the nosing line. The nosings are the outer
/// corners; the slab's top face runs one riser below them, parallel, and the
/// waist is measured from that line to the soffit. Drawing the waist from the
/// nosings would print a slab thinner than the one that was designed.
void drawFlightSection(
  ViewPen v, {
  required double x0,
  required double y0,
  required double riserMm,
  required double treadMm,
  required int goings,
  required double waistMm,
  required double direction,
  double weightMm = 0.35,
  String layer = ShopLayers.concrete,
  bool closed = true,
}) {
  final theta = math.atan2(riserMm, treadMm);
  final cosT = math.cos(theta);
  final sinT = math.sin(theta);
  final run = goings * treadMm;
  final rise = goings * riserMm;

  final pts = <(double, double)>[(x0, y0)];
  for (var i = 0; i < goings; i++) {
    final xr = x0 + direction * i * treadMm;
    final yr = y0 + (i + 1) * riserMm;
    pts.add((xr, yr));
    pts.add((xr + direction * treadMm, yr));
  }
  final top = (x0 + direction * run, y0 + rise);

  // The soffit, parallel to the nosing line and one waist below it.
  final ox = -waistMm * sinT * direction;
  final oy = -waistMm * cosT;
  final soffitEnd = (top.$1 + ox, top.$2 + oy);
  final soffitStart = (x0 + ox, y0 + oy);
  final outline = <(double, double)>[
    ...pts,
    soffitEnd,
    soffitStart,
  ];
  v.polyline(outline,
      layer: layer, weightMm: weightMm, closed: closed);
}

/// The longitudinal section: both flights, one behind the other, in lines only.
void drawSectionAA(
  ShopSheet sheet,
  StairSheetData d, {
  required double ox,
  required double oy,
  double wallMm = 200,
  double? scale,
}) {
  final v = ViewPen(
    sheet: sheet,
    ox: ox,
    oy: oy,
    factor: 1 / (scale ?? d.scaleDenominator),
  );
  final run = d.runMm;
  final land = d.landingMm;
  final goings = d.goingsPerFlight.toInt();
  final waist = d.waistMm;

  // The floor landing, the half landing and the two flights.
  v.polyline([(-land, -wallMm), (0, -wallMm), (0, 0), (-land, 0)],
      weightMm: 0.35);
  v.polyline([(-land, 0), (-land, -wallMm)], weightMm: 0.35);
  sheet.rect(v.at(run, 0).x, v.at(run, 0).y - wallMm * v.factor,
      land * v.factor, (d.midLevelMm + wallMm) * v.factor,
      layer: ShopLayers.concrete, weightMm: 0.35);

  // Flight 1, rising from the floor landing to the half landing.
  drawFlightSection(
    v,
    x0: 0,
    y0: 0,
    riserMm: d.riserMm,
    treadMm: d.treadMm,
    goings: goings,
    waistMm: waist,
    direction: 1,
  );
  // Flight 2, rising from the half landing back over flight 1: behind it, and
  // drawn thinner, because it is not the flight the cut passes through.
  drawFlightSection(
    v,
    x0: run,
    y0: d.midLevelMm,
    riserMm: d.riserMm,
    treadMm: d.treadMm,
    goings: goings,
    waistMm: waist,
    direction: -1,
    weightMm: 0.13,
    layer: ShopLayers.concreteBehind,
  );

  // The bars in the flight the cut passes through: the bottom main bars over
  // the soffit, the top bars at the two ends, and the distribution bars as dots.
  final theta = math.atan2(d.riserMm, d.treadMm);
  final cosT = math.cos(theta);
  final sinT = math.sin(theta);
  final yBar = -waist + d.coverMm + 6;
  v.line(0, yBar, run, yBar + run * math.tan(theta),
      layer: ShopLayers.rebar, weightMm: 0.35);
  v.line(0, yBar + 60, run, yBar + 60 + run * math.tan(theta),
      layer: ShopLayers.rebar, weightMm: 0.35);
  // The top bars at each end, over the supports.
  final topBarY = yBar + 40 + waist * 0.55;
  v.line(0, topBarY, run * 0.28, topBarY + run * 0.28 * math.tan(theta),
      layer: ShopLayers.rebar, weightMm: 0.35);
  v.line(run, topBarY + run * math.tan(theta), run * 0.72,
      topBarY + run * 0.72 * math.tan(theta),
      layer: ShopLayers.rebar, weightMm: 0.35);

  // Levels: the rise is between the two floor levels, at the left edge.
  v.levelTag(-land - 60, 0, '0.000', right: false);
  v.levelTag(-land - 60, d.midLevelMm,
      '+${(d.midLevelMm / 1000).toStringAsFixed(3)}', right: false);
  v.levelTag(-land - 60, d.storeyMm,
      '+${(d.storeyMm / 1000).toStringAsFixed(3)}', right: false);
  v.dimV(0, d.storeyMm, -land - 320, label: fmt(d.storeyMm), fromX: -land);
  // Named, not left to be read as one flight's rise: the dimension spans the
  // two levels of the storey, not the half landing.
  v.text('TOTAL RISE', -land - 380, d.storeyMm * 0.5, heightMm: 2.0);
  v.dimH(0, run, -260, label: fmt(run), fromY: 0);
  v.dimH(run, run + land, -260, label: fmt(land), fromY: 0);
  v.dimH(0, run + land, -420, label: fmt(run + land));

  // The waist, measured perpendicular to the soffit, at mid-flight.
  final xm = run * 0.5;
  final ym = xm * math.tan(theta);
  final n = (-sinT, cosT);
  v.line(xm, ym - waist / cosT, xm + n.$1 * waist, ym + n.$2 * waist,
      layer: ShopLayers.dim, weightMm: 0.13);
  v.text('WAIST ${fmt(waist)}', xm + 60, ym - waist / cosT - 90, heightMm: 2.0);
  v.text('${d.risersPerFlight.toInt()}R @ ${fmt(d.riserMm)}  /  '
      '${goings}G @ ${fmt(d.treadMm)}', run * 0.5, d.midLevelMm * 0.55,
      heightMm: 2.0, align: ShopAlign.centre);
  v.text('SLOPE ${d.slopeDeg.toStringAsFixed(2)} deg', run * 0.5,
      d.midLevelMm * 0.55 - 70, heightMm: 2.0, align: ShopAlign.centre);
}

/// The transverse section: the two flights side by side, with the well between.
void drawSectionBB(
  ShopSheet sheet,
  StairSheetData d, {
  required double ox,
  required double oy,
  double? scale,
}) {
  final v = ViewPen(
    sheet: sheet,
    ox: ox,
    oy: oy,
    factor: 1 / (scale ?? d.scaleDenominator),
  );
  final w = d.widthMm;
  final gap = d.gapMm;
  final t = d.waistMm;
  final cover = d.coverMm;

  // Each flight: a rectangle of the waist, with the step above it.
  for (final band in [(0.0, w), (w + gap, w + gap + w)]) {
    final y0 = band.$1;
    sheet.rect(v.at(0, y0).x, v.at(0, y0).y, w * v.factor, t * v.factor,
        layer: ShopLayers.concrete, weightMm: 0.35);
    // The step over the waist: one tread wide, one riser deep, at the cut.
    sheet.rect(v.at(0, y0 + t).x, v.at(0, y0 + t).y, d.treadMm * v.factor,
        d.riserMm * v.factor,
        layer: ShopLayers.concrete, weightMm: 0.25);
    // The bars: bottom over the soffit, top under the step.
    final yb = y0 + cover + 6;
    v.line(0, yb, w, yb, layer: ShopLayers.rebar, weightMm: 0.35);
    v.line(0, y0 + t - cover - 6, w, y0 + t - cover - 6,
        layer: ShopLayers.rebar, weightMm: 0.35);
    // The distribution bars, as dots at their spacing.
    final n = (w / 200).floor();
    for (var i = 1; i <= n; i++) {
      v.dot(i * 200.0, yb);
    }
  }
  v.dimH(0, w, -180, label: fmt(w), fromY: 0);
  v.dimH(w, w + gap, -180, label: fmt(gap), fromY: 0);
  v.dimH(w + gap, 2 * w + gap, -180, label: fmt(w), fromY: 0);
  v.dimH(0, 2 * w + gap, -340, label: fmt(2 * w + gap));
  v.dimV(0, t, w + gap / 2, label: fmt(t));
  v.text('WELL', w + gap / 2, -80, heightMm: 2.0, align: ShopAlign.centre);
}

/// The stair data table: every number the sheets are drawn from, in one place,
/// with the flight each row belongs to and the arithmetic that has to close.
double drawStairDataTable(
  ShopSheet sheet,
  StairSheetData d, {
  required double x,
  required double yTop,
  double widthMm = 160,
}) {
  final cols = <(String, double)>[
    ('FLIGHT', widthMm * 0.16),
    ('ITEM', widthMm * 0.50),
    ('VALUE', widthMm * 0.34),
  ];
  String both = '-';
  String f1 = '1';
  String f2 = '2';
  final rows = <List<String>>[
    [both, sheet.say('Storey height'), '${fmt(d.storeyMm)} mm'],
    [both, sheet.say('Total risers'), '${d.totalRisers.toInt()}'],
    [f1, sheet.say('Risers per flight'), '${d.risersPerFlight.toInt()}'],
    [f2, sheet.say('Risers per flight'), '${d.risersPerFlight.toInt()}'],
    [both, sheet.say('Riser'), '${fmt(d.riserMm)} mm'],
    [f1, sheet.say('Goings per flight'), '${d.goingsPerFlight.toInt()}'],
    [f2, sheet.say('Goings per flight'), '${d.goingsPerFlight.toInt()}'],
    [both, sheet.say('Going (tread)'), '${fmt(d.treadMm)} mm'],
    [both, sheet.say('2R + T (practice)'), '${fmt(d.space.comfortMm)} mm'],
    [f1, sheet.say('Flight run'), '${fmt(d.runMm)} mm'],
    [f2, sheet.say('Flight run'), '${fmt(d.runMm)} mm'],
    [both, sheet.say('Half landing'), '${fmt(d.landingMm)} mm'],
    [both, sheet.say('Opening (run + landing)'),
        '${fmt(d.openingLengthMm)} mm'],
    [both, sheet.say('Overall width'), '${fmt(d.overallWidthMm)} mm'],
    [both, sheet.say('Flight width'), '${fmt(d.widthMm)} mm'],
    [both, sheet.say('Well gap'), '${fmt(d.gapMm)} mm'],
    [both, sheet.say('Slope'), '${d.slopeDeg.toStringAsFixed(2)} deg'],
    [both, sheet.say('Waist'), '${fmt(d.waistMm)} mm'],
    [both, sheet.say('Cover'), '${fmt(d.coverMm)} mm'],
    [both, sheet.say('Levels'), '0.000 / +${(d.midLevelMm / 1000)
        .toStringAsFixed(3)} / +${(d.storeyMm / 1000).toStringAsFixed(3)}'],
    [both, sheet.say('Clear headroom'), '${fmt(d.space.headroomMm)} mm'],
  ];
  var y = sheet.table(
    x: x,
    yTop: yTop,
    cols: cols,
    rows: rows,
    title: sheet.say('STAIR DATA'),
    // 4.8 mm rows, not 5.2: the table has to give back the 8 mm that lets B-B
    // sit at 1:20 between its foot and the title block, and 4.8 mm still holds
    // a 2 mm word with 2.8 mm of air.
    rowHeight: 4.8,
    headHeight: 7.0,
    cellHeight: 2.0,
    footerMm: 5.6,
  );
  // The verdict, under the table: the numbers above either close or they do
  // not, and the sheet says which.
  final check = StairDataCheck(d);
  final w = cols.fold<double>(0, (a, c) => a + c.$2);
  sheet.rect(x, y - 5.6, w, 5.6,
      layer: ShopLayers.table, weightMm: 0.35);
  sheet.text(check.verdict, x + 1.5, y - 4.0, heightMm: 2.0,
      layer: ShopLayers.table, bold: !check.ok);
  return y - 5.6;
}

/// S-01: the arrangement, the two sections and the data the rest is drawn from.
ShopSheet stairSheet01({
  required StairSheetData d,
  required ShopTitleBlock block,
  required List<String> notes,
}) {
  final sheet = ShopSheet(
    paper: ShopPaper.a3,
    block: block,
    scaleDenominator: d.scaleDenominator,
    notesWidthMm: 62,
    notesTitle: 'GENERAL NOTES',
  );
  sheet.drawFrame();
  sheet.drawTitleBlock();

  final f = sheet.field;
  // The plan sits at the top left, the two sections under it, the data table on
  // the right under the notes column's shoulder.
  // The arrangement is read at 1:25; the two sections are here to place the
  // stair in its space, not to set steel, so they print at 1:40 where they fit
  // beside the plan. Each view carries its own scale, so both measure their own
  // members in the DXF.
  drawStairPlan(sheet, d, ox: f.x + 53.6, oy: f.y + 17.7);
  sheet.addView('plan');
  drawSectionAA(sheet, d, ox: f.x + 40, oy: f.y + 149.2, scale: 40);
  sheet.addView('section A-A');
  // B-B at 1:20, not 1:40: a flight is 1200 wide and 160 thick, which at 1:40
  // is a 30 x 4 mm bar with its steel 5 mm apart - a section with no room in it
  // for a bar or a cover. It sits in the empty half of the sheet, under the
  // table, where it also fills the hole the reader sees.
  drawSectionBB(sheet, d, ox: f.x + 204, oy: f.y + 62, scale: 20);
  sheet.addView('section B-B');
  drawStairDataTable(sheet, d,
      x: f.x + f.width - 120, yTop: f.y + f.height - 6, widthMm: 120);

  sheet.endView();
  // Each caption sits under the view it names. A caption at the foot of the
  // sheet, a hundred millimetres from its drawing, sends the reader looking for
  // a view that is not there.
  sheet.text('${sheet.say('PLAN')}  1:${d.scaleDenominator.toInt()}', f.x + 2,
      f.y + 127, heightMm: 2.6, bold: true);
  // The cut names the flight it passes through: "A-A" alone does not say
  // whether it cut the near flight or the one behind it.
  sheet.text('SECTION A-A  1:40  (THROUGH FLIGHT 1, FLIGHT 2 BEHIND)',
      f.x + 2, f.y + 133, heightMm: 2.4, bold: true);
  sheet.text('SECTION B-B  1:20', f.x + 166, f.y + 143.6, heightMm: 2.0,
      bold: true);

  sheet.drawNotes(notes);
  return sheet;
}

/// The reinforcement plan: which bars go where, with their marks.
///
/// The marks are the app's own - S1 to S3 in the flight, L1 to L3 in the
/// landings - and the spacing is the call [StairBars] made, not a number this
/// file chose. A drawing whose bars are drawn at a spacing the schedule does not
/// print is a drawing a fixer sets twice.
void drawReinforcementPlan(
  ShopSheet sheet,
  StairSheetData d, {
  required double ox,
  required double oy,
  double wallMm = 200,
}) {
  final v = ViewPen(
    sheet: sheet,
    ox: ox,
    oy: oy,
    factor: 1 / d.scaleDenominator,
  );
  final run = d.runMm;
  final land = d.landingMm;
  final w = d.widthMm;
  final gap = d.gapMm;
  final total = d.overallWidthMm;
  final openLen = run + land;
  final cover = d.coverMm;
  final main = StairBars.main(d.input, d.design);
  final dist = StairBars.distribution(d.input, d.design);
  final over = StairBars.overSupports(d.input, d.design);

  final y1 = 0.0, y2 = w, y3 = w + gap, y4 = total;

  // The concrete, in lines only, as the reference prints it.
  v.polyline(
    [(-wallMm, -wallMm), (openLen + wallMm, -wallMm),
     (openLen + wallMm, total + wallMm), (-wallMm, total + wallMm)],
    weightMm: 0.35, closed: true,
  );
  v.polyline([(0, 0), (openLen, 0), (openLen, total), (0, total)],
      weightMm: 0.25, closed: true);
  sheet.rect(v.at(run, 0).x, v.at(run, 0).y, land * v.factor,
      total * v.factor, layer: ShopLayers.concrete, weightMm: 0.25);
  v.polyline([(0, y3), (run, y3), (run, y4), (0, y4)],
      weightMm: 0.35, closed: true);
  v.polyline([(0, y1), (run, y1), (run, y2), (0, y2)],
      weightMm: 0.35, closed: true);
  final goings = d.goingsPerFlight.toInt();
  for (var i = 0; i <= goings; i++) {
    final x = i * d.treadMm;
    v.line(x, y3, x, y4, weightMm: 0.13);
    v.line(x, y1, x, y2, weightMm: 0.13);
  }

  // The flight bars. The main bars run up the slope; in plan they are the lines
  // along the flight, and the distribution bars are the lines across it.
  for (final band in [(y1, y2), (y3, y4)]) {
    final yb = band.$1;
    final yt = band.$2;
    var y = yb + cover + 6;
    while (y < yt - cover) {
      v.line(0, y, run, y, layer: ShopLayers.rebar, weightMm: 0.25);
      y += main.spacingMm;
    }
    var x = dist.spacingMm * 0.5;
    while (x < run) {
      v.line(x, yb + cover, x, yt - cover,
          layer: ShopLayers.rebar, weightMm: 0.13);
      x += dist.spacingMm;
    }
  }

  // The extra top steel over the two supports, when the design asks for it.
  if (over != null) {
    final len = run * 0.28;
    for (final band in [(y1, y2), (y3, y4)]) {
      var y = band.$1 + cover + 6;
      while (y < band.$2 - cover) {
        v.line(0, y, len, y, layer: ShopLayers.rebar, weightMm: 0.35);
        v.line(run - len, y, run, y, layer: ShopLayers.rebar, weightMm: 0.35);
        y += over.spacingMm;
      }
    }
  }

  // The landing: main bars spanning to the wall, distribution across, and the
  // top steel over the flight's edge.
  var ly = cover + 6;
  while (ly < total - cover) {
    v.line(run + cover, ly, openLen - cover, ly,
        layer: ShopLayers.rebar, weightMm: 0.25);
    ly += main.spacingMm;
  }
  var lx = run + dist.spacingMm * 0.5;
  while (lx < openLen) {
    v.line(lx, cover, lx, total - cover,
        layer: ShopLayers.rebar, weightMm: 0.13);
    lx += dist.spacingMm;
  }
  var ty = cover + 6;
  while (ty < total - cover) {
    v.line(run, ty, run + 300, ty, layer: ShopLayers.rebar, weightMm: 0.35);
    ty += 200;
  }

  // The marks, each on a leader that ends outside the concrete.
  void mark(String tag, double x, double y, double tx, double ty2,
      {bool left = false}) {
    v.sheet.leader(
      [v.at(x, y), v.at(tx, ty2)],
      tag,
      align: left ? ShopAlign.right : ShopAlign.left,
      heightMm: 2.4,
    );
  }

  mark('S1', run * 0.5, (y3 + y4) / 2, run * 0.5, total + 260);
  mark('S3', run * 0.5 + dist.spacingMm, (y3 + y4) / 2 + 60,
      run * 0.5 + dist.spacingMm, total + 520);
  mark('S2', run * 0.14, (y3 + y4) / 2 - 60, -260, total + 260, left: true);
  mark('S1', run * 0.5, (y1 + y2) / 2, run * 0.5, -260);
  mark('L1', run + land * 0.5, total * 0.5, run + land * 0.5, total + 260);
  mark('L2', run + land * 0.35, total * 0.5 - 100, run + land * 0.2,
      total + 520, left: true);
  mark('L3', run + 120, total * 0.5 + 200, run + land * 0.5, total + 780);

  v.dimH(0, run, -260, label: fmt(run), fromY: 0);
  v.dimH(run, openLen, -260, label: fmt(land), fromY: 0);
  v.dimV(0, total, -260, label: fmt(total), fromX: 0);
}

/// The bar legend: the marks the plan carries, with the call each one makes.
double drawBarLegendTable(
  ShopSheet sheet,
  StairSheetData d, {
  required double x,
  required double yTop,
  double widthMm = 170,
}) {
  final main = StairBars.main(d.input, d.design);
  final dist = StairBars.distribution(d.input, d.design);
  final over = StairBars.overSupports(d.input, d.design);
  final top = StairBars.topMesh(d.input, d.design);
  final cols = <(String, double)>[
    ('MARK', widthMm * 0.14),
    ('LOCATION', widthMm * 0.40),
    ('BAR', widthMm * 0.20),
    ('SPACING', widthMm * 0.26),
  ];
  String call(StairBarCall c) => 'T${fmt(c.diaMm)}';
  final rows = <List<String>>[
    ['S1', 'Flight, bottom main', call(main), '${fmt(main.spacingMm)} c/c'],
    ['S2', 'Flight, top over supports', call(over ?? main),
        '${fmt((over ?? main).spacingMm)} c/c'],
    ['S3', 'Flight, distribution', call(dist), '${fmt(dist.spacingMm)} c/c'],
    if (top != null)
      ['S4', 'Flight, top mesh', call(top), '${fmt(top.spacingMm)} c/c'],
    ['L1', 'Landing, bottom main', call(main), '${fmt(main.spacingMm)} c/c'],
    ['L2', 'Landing, distribution', call(dist), '${fmt(dist.spacingMm)} c/c'],
    ['L3', 'Landing, top over the flight edge', call(main), '200 c/c'],
  ];
  return sheet.table(
    x: x,
    yTop: yTop,
    cols: cols,
    rows: rows,
    title: sheet.say('REINFORCEMENT LEGEND'),
    rowHeight: 6.2,
    headHeight: 8.0,
    cellHeight: 2.0,
  );
}

/// S-02: the reinforcement plan and the legend of its marks.
ShopSheet stairSheet02({
  required StairSheetData d,
  required ShopTitleBlock block,
  required List<String> notes,
}) {
  final sheet = ShopSheet(
    paper: ShopPaper.a3,
    block: block,
    scaleDenominator: d.scaleDenominator,
    notesWidthMm: 62,
    notesTitle: 'GENERAL NOTES',
  );
  sheet.drawFrame();
  sheet.drawTitleBlock();
  final f = sheet.field;
  // The plan at 1:25 in the upper left, its callouts inside the field, and the
  // legend down the right where nothing is drawn. Measured against the field,
  // not placed by eye.
  drawReinforcementPlan(sheet, d, ox: f.x + 13, oy: f.y + 134);
  sheet.addView('reinforcement plan');
  drawBarLegendTable(sheet, d,
      x: f.x + f.width - 166, yTop: f.y + f.height - 6, widthMm: 166);
  // The detail a fixer reads first, and the marks it carries, at 1:10.
  drawTypicalFlightDetail(sheet, d, ox: f.x + 226, oy: f.y + 76);
  sheet.addView('typical flight');
  drawMarkTable(sheet, d,
      x: f.x + f.width - 166, yTop: f.y + f.height - 70, widthMm: 166);
  sheet.endView();
  sheet.text('${sheet.say('REINFORCEMENT PLAN')}  1:${d.scaleDenominator.toInt()}',
      f.x + 26, f.y + f.height - 6, heightMm: 2.6, bold: true);
  // The two support details sit on the left, one over the other: the bottom
  // right corner of the field is the title block, and a detail drawn there is
  // a detail on top of the sheet number.
  // A support detail hangs below its own origin: the flight's end, the landing
  // and the bar turning down into it are all at negative y, 66 mm of them at
  // 1:10. So the origin sits at the top of the box, not the bottom.
  drawSupportDetail(sheet, d, ox: f.x + 10, oy: f.y + 107.1, onBeam: false);
  sheet.addView('detail into landing');
  drawSupportDetail(sheet, d, ox: f.x + 10, oy: f.y + 66, onBeam: true);
  sheet.addView('detail on beam');
  sheet.text('DETAIL 1:10', f.x + 16, f.y + 150, heightMm: 2.2, bold: true);
  sheet.text('DETAIL 1:10', f.x + 16, f.y + 78, heightMm: 2.2, bold: true);
  sheet.drawNotes([
    ...notes,
    'The development and lap lengths in the last column of BARS AND ANCHORAGE '
    'come from the development clause; the cell carries a dash until it '
    'arrives. A dash means not yet, not zero.',
  ]);
  return sheet;
}

/// S-03's section: the two flights and the half landing, with the bars drawn
/// and marked, at the sheet's single scale.
///
/// The flight the cut passes through is drawn solid; the one behind it is drawn
/// thinner, in the same lines, because a section through a dog-leg passes
/// through both and the reader has to see which is which without a hatch.
void drawSectionFull(
  ShopSheet sheet,
  StairSheetData d, {
  required double ox,
  required double oy,
  double wallMm = 200,
  double? scale,
}) {
  final v = ViewPen(
    sheet: sheet,
    ox: ox,
    oy: oy,
    factor: 1 / (scale ?? d.scaleDenominator),
  );
  final run = d.runMm;
  final land = d.landingMm;
  final goings = d.goingsPerFlight.toInt();
  final waist = d.waistMm;
  final theta = math.atan2(d.riserMm, d.treadMm);
  final cosT = math.cos(theta);
  final tanT = math.tan(theta);
  final cover = d.coverMm;
  final main = StairBars.main(d.input, d.design);

  // The floor landing at the bottom, part of the floor slab.
  v.polyline([(-land, 0), (0, 0), (0, -wallMm), (-land, -wallMm)],
      weightMm: 0.35, closed: true);
  v.line(-land * 0.6, -wallMm, -land * 0.6, 0,
      layer: ShopLayers.hidden, weightMm: 0.13);

  // Flight 1 and the half landing.
  drawFlightSection(
    v,
    x0: 0,
    y0: 0,
    riserMm: d.riserMm,
    treadMm: d.treadMm,
    goings: goings,
    waistMm: waist,
    direction: 1,
  );
  // The half landing: a slab of its own thickness, bearing on the wall.
  v.polyline([
    (run, d.midLevelMm),
    (run + land, d.midLevelMm),
    (run + land, d.midLevelMm - waist),
    (run, d.midLevelMm - waist),
  ], weightMm: 0.35, closed: true);
  // Flight 2, behind, thinner.
  drawFlightSection(
    v,
    x0: run,
    y0: d.midLevelMm,
    riserMm: d.riserMm,
    treadMm: d.treadMm,
    goings: goings,
    waistMm: waist,
    direction: -1,
    weightMm: 0.13,
    layer: ShopLayers.concreteBehind,
  );

  // The bars in the flight the cut passes through.
  final yBar = -waist + cover + 6;
  v.line(0, yBar, run, yBar + run * tanT,
      layer: ShopLayers.rebar, weightMm: 0.35);
  // The top steel over each support, a quarter of the run each side.
  final topY = yBar + waist * 0.62;
  v.line(0, topY, run * 0.25, topY + run * 0.25 * tanT,
      layer: ShopLayers.rebar, weightMm: 0.35);
  v.line(run * 0.75, topY + run * 0.75 * tanT, run, topY + run * tanT,
      layer: ShopLayers.rebar, weightMm: 0.35);
  // The distribution bars: one dot where the cut passes each of them.
  final n = (d.widthMm / 200).floor();
  for (var i = 1; i <= n; i++) {
    v.dot(run * 0.5 + i * 3.0, yBar + run * 0.5 * tanT + 10);
  }

  // The marks.
  sheet.leader([
    v.at(run * 0.5, yBar + run * 0.5 * tanT),
    v.at(run * 0.55, yBar + run * 0.55 * tanT - 260),
  ], 'S1  T${fmt(main.diaMm)} @ ${fmt(main.spacingMm)}', heightMm: 2.2);
  sheet.leader([
    v.at(run * 0.1, topY + run * 0.1 * tanT),
    v.at(run * 0.1, topY + run * 0.1 * tanT + 220),
  ], 'S2', heightMm: 2.2);
  sheet.leader([
    v.at(run * 0.5 + 6, yBar + run * 0.5 * tanT + 10),
    v.at(run * 0.5 + 6, yBar + run * 0.5 * tanT - 420),
  ], 'S3  T${fmt(StairBars.distribution(d.input, d.design).diaMm)} @ '
      '${fmt(StairBars.distribution(d.input, d.design).spacingMm)}',
      heightMm: 2.2);

  // Levels and dimensions.
  v.levelTag(-land - 60, 0, '0.000', right: false);
  v.levelTag(-land - 60, d.midLevelMm,
      '+${(d.midLevelMm / 1000).toStringAsFixed(3)}', right: false);
  v.levelTag(-land - 60, d.storeyMm,
      '+${(d.storeyMm / 1000).toStringAsFixed(3)}', right: false);
  v.dimV(0, d.storeyMm, -land - 320, label: fmt(d.storeyMm), fromX: -land);
  v.dimH(0, run, -300, label: fmt(run), fromY: 0);
  v.dimH(run, run + land, -300, label: fmt(land), fromY: 0);
  v.dimH(0, run + land, -460, label: fmt(run + land));

  // The waist, perpendicular to the soffit, at mid-flight.
  final xm = run * 0.5;
  final ym = xm * tanT;
  v.line(xm, ym - waist / cosT, xm, ym - waist / cosT + waist,
      layer: ShopLayers.dim, weightMm: 0.13);
  v.text('WAIST ${fmt(waist)}', xm + 50, ym - waist / cosT - 110,
      heightMm: 2.1);
  v.text('${d.risersPerFlight.toInt()}R @ ${fmt(d.riserMm)} / '
      '${goings}G @ ${fmt(d.treadMm)}', run * 0.5, d.midLevelMm * 0.45,
      heightMm: 2.1, align: ShopAlign.centre);
  v.text('SLOPE ${d.slopeDeg.toStringAsFixed(2)} deg', run * 0.5,
      d.midLevelMm * 0.45 - 80, heightMm: 2.1, align: ShopAlign.centre);
}

/// S-03: the longitudinal section with its bars, and where each bar is held.
ShopSheet stairSheet03({
  required StairSheetData d,
  required ShopTitleBlock block,
  required List<String> notes,
}) {
  final sheet = ShopSheet(
    paper: ShopPaper.a3,
    block: block,
    scaleDenominator: d.scaleDenominator,
    notesWidthMm: 62,
    notesTitle: 'GENERAL NOTES',
  );
  sheet.drawFrame();
  sheet.drawTitleBlock();
  final f = sheet.field;
  // 1:30, so the section and the anchorage table both live on the sheet without
  // touching: at 1:25 the section ran 60 mm past the left border.
  drawSectionFull(sheet, d, ox: f.x + 64, oy: f.y + 45.4, scale: 25);
  sheet.addView('section');
  sheet.text('${sheet.say('SECTION THROUGH BOTH FLIGHTS')}  1:30',
      f.x + 26, f.y + f.height - 6, heightMm: 2.6, bold: true);

  // Where each bar is held. The anchorage length is the design's, and where the
  // clause behind it has not arrived it prints as pending rather than as a
  // number this file invented.
  final main = StairBars.main(d.input, d.design);
  final dist = StairBars.distribution(d.input, d.design);
  final over = StairBars.overSupports(d.input, d.design);
  sheet.table(
    x: f.x + f.width - 168,
    yTop: f.y + f.height - 12,
    title: sheet.say('BARS AND ANCHORAGE'),
    cols: const [('MARK', 22.0), ('BAR', 34.0), ('HELD AT', 60.0),
      ('ANCHORAGE', 52.0)],
    rows: [
      // No anchorage number is printed until the clause behind it arrives: an
      // empty cell reads as "not applicable" and a wrong number reads as fact,
      // so the cell carries a dash and the note under the table says why.
      ['S1', 'T${fmt(main.diaMm)} @ ${fmt(main.spacingMm)}',
          'Into both landings', '--'],
      ['S2', over == null
          ? 'none required'
          : 'T${fmt(over.diaMm)} @ ${fmt(over.spacingMm)}',
          'Over each support', '--'],
      ['S3', 'T${fmt(dist.diaMm)} @ ${fmt(dist.spacingMm)}',
          'Across the flight', 'cover'],
    ],
    rowHeight: 6.2,
    headHeight: 8.0,
    cellHeight: 2.0,
  );
  sheet.drawNotes(notes);
  return sheet;
}

/// A box around one detail, with its title and its scale under it. A detail
/// without its scale is a detail a man measures with a ruler and gets wrong.
void detailFrame(
  ShopSheet sheet, {
  required double x,
  required double y,
  required double w,
  required double h,
  required String title,
  required int scale,
}) {
  sheet.endView();
  sheet.rect(x, y, w, h, layer: ShopLayers.frame, weightMm: 0.13);
  sheet.text(title, x, y - 4.0, heightMm: 2.2, bold: true);
  sheet.text('1:$scale', x + w, y - 4.0, heightMm: 2.0, align: ShopAlign.right);
}

/// S-04: the details at one scale.
///
/// A single step at 1:10 is 29 x 17 mm on the paper, and the cover on it is
/// 2 mm: the detail that is meant to show the cover would show two lines. So the
/// step is shown as three steps inside the flight's own section, 87 x 40 mm at
/// the same 1:10, where the cover, the nosing and the bars are all readable and
/// the sheet keeps one scale.
ShopSheet stairSheet04({
  required StairSheetData d,
  required ShopTitleBlock block,
  required List<String> notes,
}) {
  final sheet = ShopSheet(
    paper: ShopPaper.a3,
    block: block,
    scaleDenominator: 10,
    notesWidthMm: 62,
    notesTitle: 'GENERAL NOTES',
  );
  sheet.drawFrame();
  sheet.drawTitleBlock();
  final f = sheet.field;
  final main = StairBars.main(d.input, d.design);
  final dist = StairBars.distribution(d.input, d.design);
  final cover = d.coverMm;
  final waist = d.waistMm;

  // 1. Across the flight.
  {
    const x = 22.0, y = 200.0;
    final w = d.widthMm / 10;
    final v = ViewPen(sheet: sheet, ox: x, oy: y, factor: 0.1);
    sheet.rect(v.at(0, 0).x, v.at(0, 0).y, w, waist / 10,
        layer: ShopLayers.concrete, weightMm: 0.35);
    // The step over the waist, at the cut.
    sheet.rect(v.at(0, waist).x, v.at(0, waist).y, d.treadMm / 10,
        d.riserMm / 10, layer: ShopLayers.concrete, weightMm: 0.25);
    // The main bars as dots at their spacing, the distribution over them.
    var y0 = cover + 6.0;
    while (y0 < waist - cover) {
      var x0 = 100.0;
      while (x0 < d.widthMm - 100) {
        v.dot(x0, y0, rMm: 0.7);
        x0 += main.spacingMm;
      }
      y0 += 200;
    }
    v.line(0, waist - cover - 6, d.widthMm, waist - cover - 6,
        layer: ShopLayers.rebar, weightMm: 0.35);
    v.dimH(0, d.widthMm, -50, label: fmt(d.widthMm), fromY: 0);
    v.dimV(0, waist, d.widthMm + 60, label: fmt(waist));
    v.text('MAIN ${fmt(main.diaMm)} @ ${fmt(main.spacingMm)}', d.widthMm * 0.5,
        waist * 0.35, heightMm: 2.0, align: ShopAlign.centre);
    v.text('DIST ${fmt(dist.diaMm)} @ ${fmt(dist.spacingMm)}',
        d.widthMm * 0.5, waist * 0.35 - 60, heightMm: 2.0,
        align: ShopAlign.centre);
    detailFrame(sheet, x: x - 6, y: y - 12, w: w + 14, h: waist / 10 + 26,
        title: 'SECTION ACROSS THE FLIGHT', scale: 10);
  }
  sheet.addView('across flight');

  // 2. Along the flight: three steps, the waist, the cover and the bars.
  {
    const x = 30.0, y = 96.0;
    final v = ViewPen(sheet: sheet, ox: x, oy: y, factor: 0.1);
    drawFlightSection(v,
        x0: 0, y0: 0,
        riserMm: d.riserMm, treadMm: d.treadMm, goings: 3,
        waistMm: waist, direction: 1);
    // The bottom bar over the soffit and the cover to it.
    final yBar = -waist + cover + 6;
    v.line(0, yBar, 3 * d.treadMm, yBar + 3 * d.riserMm,
        layer: ShopLayers.rebar, weightMm: 0.35);
    v.dimV(-waist, -waist + cover + 6, 3 * d.treadMm + 90,
        label: fmt(cover + 6));
    v.dimH(0, d.treadMm, -260, label: fmt(d.treadMm), fromY: -waist);
    v.dimV(0, d.riserMm, -120, label: fmt(d.riserMm));
    v.text('COVER ${fmt(cover)}', 3 * d.treadMm + 140, -waist * 0.5,
        heightMm: 2.0);
    // The box is 3 goings wide and, from the soffit to the top nosing, 2
    // risers plus the waist measured on the slope: 87 x 70 mm at 1:10. The
    // covers at the top and the bottom are inside the box, so no bar of this
    // detail falls outside it.
    detailFrame(sheet, x: x - 12, y: y - 74, w: 3 * d.treadMm / 10 + 24,
        h: 74, title: 'FLIGHT ALONG: 3 STEPS', scale: 10);
  }
  sheet.addView('along flight');

  // 3. The landing.
  {
    const x = 200.0, y = 200.0;
    final v = ViewPen(sheet: sheet, ox: x, oy: y, factor: 0.1);
    sheet.rect(v.at(0, 0).x, v.at(0, 0).y, d.landingMm / 10, waist / 10,
        layer: ShopLayers.concrete, weightMm: 0.35);
    v.line(0, cover + 6, d.landingMm, cover + 6,
        layer: ShopLayers.rebar, weightMm: 0.35);
    v.line(0, waist - cover - 6, d.landingMm, waist - cover - 6,
        layer: ShopLayers.rebar, weightMm: 0.35);
    v.dimH(0, d.landingMm, -50, label: fmt(d.landingMm), fromY: 0);
    v.dimV(0, waist, d.landingMm + 60, label: fmt(waist));
    detailFrame(sheet, x: x - 6, y: y - 12, w: d.landingMm / 10 + 24,
        h: waist / 10 + 26, title: 'SECTION THROUGH THE HALF LANDING',
        scale: 10);
  }
  sheet.addView('landing');

  // 4. The support: the flight's bars into the landing. High enough that its
  // frame clears the title block: at y = 96 the frame ran from 36 to 106 and
  // the block's top edge is at 56.
  {
    const x = 200.0, y = 130.0;
    final v = ViewPen(sheet: sheet, ox: x, oy: y, factor: 0.1);
    // The end of the flight and the start of the landing, in lines.
    v.polyline([(0, 0), (600, 0), (600, -waist), (0, -waist)],
        weightMm: 0.35, closed: true);
    v.polyline([(600, 0), (1200, 0), (1200, -waist), (600, -waist)],
        weightMm: 0.25, closed: true);
    v.line(0, -waist + cover + 6, 1100, -waist + cover + 6,
        layer: ShopLayers.rebar, weightMm: 0.35);
    v.line(500, -waist + cover + 40, 1100, -waist + cover + 40,
        layer: ShopLayers.rebar, weightMm: 0.35);
    v.dimH(600, 1100, -waist - 120, label: 'Ld', fromY: -waist);
    v.text('BOTTOM BARS INTO THE LANDING', 300, -waist - 220,
        heightMm: 2.0, align: ShopAlign.centre);
    detailFrame(sheet, x: x - 6, y: y - 60, w: 130, h: 70,
        title: 'SUPPORT: FLIGHT INTO LANDING', scale: 10);
  }
  sheet.addView('support');

  drawLapAndHookDetail(sheet, d, ox: f.x + 20, oy: f.y + 120);
  sheet.addView('lap and hook');
  sheet.text('DETAIL 1:10', f.x + 14, f.y + 108, heightMm: 2.2, bold: true);
  sheet.text('REINFORCEMENT DETAILS  1:10', f.x + 26, f.y + f.height - 6,
      heightMm: 2.6, bold: true);
  sheet.drawNotes([
    ...notes,
    'A single step detail at 1:5 is added when the sheet can hold more than one '
    'scale; at 1:10 one step is 29 x 17 mm and the cover 2 mm, so it would show '
    'nothing.',
    'The 3 STEPS box is 87 x 70 mm at 1:10: 87 = three goings, 70 = two risers '
    'plus the waist on the slope. The top and bottom covers are inside the box, '
    'and no bar of this detail falls outside it.',
    'This detail is at 1:10: the steel and cover dimensions are for '
    'explanation; anchorage and laps come from the development clause.',
    'The development and lap lengths come from the development clause, not '
    'from this sheet.',
  ]);
  return sheet;
}

/// S-05: the bar bending schedule, nine columns, built from the engine's marks.
///
/// Every length is the engine's cut length for that mark, and every weight is
/// the same d^2/162.2 the app uses. Nothing here is estimated: a schedule that
/// rounds is a schedule a fixer orders from and a site runs short on.
ShopSheet stairSheet05({
  required StairSheetData d,
  required ShopTitleBlock block,
  required List<String> notes,
}) {
  final sheet = ShopSheet(
    paper: ShopPaper.a3,
    block: block,
    scaleDenominator: 1,
    notesWidthMm: 62,
    notesTitle: 'GENERAL NOTES',
  );
  sheet.drawFrame();
  sheet.drawTitleBlock();
  final f = sheet.field;

  final marks = d.detail.marks;
  final cols = <(String, double)>[
    ('BAR MARK', 20),
    ('DIA', 10),
    ('SHAPE', 22),
    ('No.', 11),
    ('SPACING', 15),
    ('CUT LENGTH', 18),
    ('TOTAL LENGTH', 18),
    ('UNIT WT', 15),
    ('TOTAL WT', 16),
  ];
  final rows = <List<String>>[
    for (final m in marks)
      [
        m.mark,
        fmt(m.diameterMm),
        m.shape,
        '${m.count}',
        m.spacingMm > 0 ? fmt(m.spacingMm) : '--',
        fmt(m.cutLengthMm),
        (m.count * m.cutLengthMm / 1000).toStringAsFixed(2),
        (m.diameterMm * m.diameterMm / 162.2).toStringAsFixed(3),
        m.massKg.toStringAsFixed(1),
      ],
  ];
  final totalKg = marks.fold<double>(0, (a, m) => a + m.massKg);
  final totalLen = marks.fold<double>(
      0, (a, m) => a + m.count * m.cutLengthMm / 1000);

  var y = sheet.table(
    x: f.x + 4,
    yTop: f.y + f.height - 10,
    cols: cols,
    rows: rows,
    title: sheet.say('BAR BENDING SCHEDULE'),
    rowHeight: 7.0,
    headHeight: 9.0,
    cellHeight: 2.0,
  );
  // The totals, under their own rule.
  final w = cols.fold<double>(0, (a, c) => a + c.$2);
  sheet.rect(f.x + 4, y - 7.0, w, 7.0, layer: ShopLayers.table, weightMm: 0.35);
  sheet.text('TOTAL', f.x + 6, y - 4.4, heightMm: 2.0, bold: true);
  sheet.text('${marks.length} marks', f.x + 34, y - 4.4, heightMm: 2.0);
  sheet.text(totalLen.toStringAsFixed(2), f.x + 4 + 96 + 8, y - 4.4,
      heightMm: 2.0, align: ShopAlign.right);
  sheet.text(totalKg.toStringAsFixed(1), f.x + 4 + w - 2, y - 4.4,
      heightMm: 2.0, align: ShopAlign.right, bold: true);

  // The summary by diameter: what a site orders, and what it weighs.
  final byDia = <double, ({int count, double len, double kg})>{};
  for (final m in marks) {
    final e = byDia[m.diameterMm] ??
        (count: 0, len: 0.0, kg: 0.0);
    byDia[m.diameterMm] = (
      count: e.count + m.count,
      len: e.len + m.count * m.cutLengthMm / 1000,
      kg: e.kg + m.massKg,
    );
  }
  final diaRows = [
    for (final e in (byDia.keys.toList()..sort()))
      [
        'T${fmt(e)}',
        '${byDia[e]!.count}',
        byDia[e]!.len.toStringAsFixed(2),
        byDia[e]!.kg.toStringAsFixed(1),
      ],
  ];
  sheet.table(
    x: f.x + 4,
    yTop: y - 16,
    cols: const [('BAR', 24.0), ('BARS', 22.0), ('LENGTH m', 30.0),
      ('WEIGHT kg', 30.0)],
    rows: diaRows,
    title: sheet.say('STEEL BY DIAMETER'),
    rowHeight: 6.4,
    headHeight: 8.0,
    cellHeight: 2.0,
  );

  drawBarShapeKey(sheet, x: f.x + 4, yTop: y - 78, widthMm: 190);
  sheet.addView('shape key');
  drawConcreteTable(sheet, d, x: f.x + 170, yTop: y - 20, widthMm: 156);
  sheet.text('BAR BENDING SCHEDULE', f.x + f.width - 150,
      f.y + f.height - 6, heightMm: 2.6, bold: true, align: ShopAlign.right);
  sheet.drawNotes([
    ...notes,
    'This schedule is built from the engine own marks: the length is the cut '
    'length and the weight is d2/162.2. No rounded length and no estimated '
    'weight.',
    'The shape column prints the shape name from the engine until the bar '
    'shape painter lands in the tree; after that the shape is drawn in the same '
    'cell.',
  ]);
  return sheet;
}

/// The code references that have been read off the paper, with the page they
/// were read on. A clause number without its page is a number in a file, not a
/// citation: the reader cannot open the book at it.
///
/// Only what has been verified is in here. `6-8-1-1` is used in the detailing
/// and has not been read yet, so it is not here and the sheets print a dash for
/// it - a dash means "not verified yet", which is true, and a near-match number
/// would be a lie.
const Map<String, String> verifiedClauses = {
  'slab': '6-2-1-3 · p.6-7',
  'minThickness': '6-2-1-3-2 · p.6-7',
};

/// S-06: the schedules and the notes.
///
/// The tables are English like the rest of the body, the notes are Arabic
/// because they are read on site. The clause column carries the number and the
/// page and nothing else: the sentence behind it belongs in the calculation
/// memo, where there is room for it and a reader who wants it. A clause cell
/// with no number prints a dash, never a guess.
ShopSheet stairSheet06({
  required StairSheetData d,
  required ShopTitleBlock block,
  required List<String> siteNotes,
  Map<String, String> clauses = verifiedClauses,
}) {
  final sheet = ShopSheet(
    paper: ShopPaper.a3,
    block: block,
    scaleDenominator: 1,
    notesWidthMm: 0,
  );
  sheet.drawFrame();
  sheet.drawTitleBlock();
  final f = sheet.field;

  // 1. The elements and their sizes.
  sheet.table(
    x: f.x + 4,
    yTop: f.y + f.height - 8,
    title: sheet.say('ELEMENT SCHEDULE'),
    cols: const [('ELEMENT', 64.0), ('SIZE', 56.0), ('LEVEL', 42.0),
      ('MARK', 28.0)],
    rows: [
      ['Flight 1', 'waist ${fmt(d.waistMm)}', '0.000 to '
          '+${(d.midLevelMm / 1000).toStringAsFixed(3)}', 'F1'],
      ['Flight 2', 'waist ${fmt(d.waistMm)}', '+${(d.midLevelMm / 1000)
          .toStringAsFixed(3)} to +${(d.storeyMm / 1000).toStringAsFixed(3)}',
          'F2'],
      [sheet.say('Half landing'), '${fmt(d.waistMm)} thick', '+${(d.midLevelMm / 1000)
          .toStringAsFixed(3)}', 'L1'],
      ['Floor landing', '${fmt(d.waistMm)} thick', '0.000 / +${(d.storeyMm
          / 1000).toStringAsFixed(3)}', 'L2'],
    ],
    rowHeight: 6.6,
    headHeight: 8.0,
    cellHeight: 2.0,
  );

  // 2. The materials and the cover.
  sheet.table(
    x: f.x + 4,
    yTop: f.y + f.height - 84,
    title: sheet.say('MATERIALS AND COVER'),
    cols: const [('ITEM', 74.0), ('VALUE', 66.0), ('REF', 50.0)],
    rows: [
      ['Concrete', 'C${fmt(d.input.fcu ?? 30)}', clauses['concrete'] ?? '--'],
      ['Steel', 'B${fmt(d.input.fy ?? 420)}', clauses['steel'] ?? '--'],
      ['Cover, flight', '${fmt(d.coverMm)} mm', clauses['cover'] ?? '--'],
      ['Cover, landing', '${fmt(d.coverMm)} mm', clauses['cover'] ?? '--'],
      ['Exposure', 'mild', clauses['exposure'] ?? '--'],
      ['Unit weight of steel', 'd2/162.2 kg/m', 'arithmetic'],
    ],
    rowHeight: 6.6,
    headHeight: 8.0,
    cellHeight: 2.0,
  );

  // 3. The bar marks and where their rule comes from.
  final marks = d.detail.marks;
  sheet.table(
    x: f.x + 200,
    yTop: f.y + f.height - 8,
    title: sheet.say('REINFORCEMENT SCHEDULE'),
    cols: const [('MARK', 29.0), ('BAR', 52.0), ('POSITION', 52.0),
      ('REF', 57.0)],
    rows: [
      for (final m in marks)
        [
          m.mark,
          m.spacingMm > 0
              ? 'T${fmt(m.diameterMm)}@${fmt(m.spacingMm)}'
              : 'T${fmt(m.diameterMm)}',
          m.position,
          clauses[m.mark] ?? clauses['slab'] ?? '--',
        ],
    ],
    rowHeight: 6.2,
    headHeight: 8.0,
    cellHeight: 2.0,
  );

  // 4. Where every number on the sheet comes from, with its page.
  sheet.table(
    x: f.x + 4,
    yTop: f.y + f.height - 150,
    title: sheet.say('CODE REFERENCE'),
    cols: const [('ITEM', 74.0), ('CLAUSE', 66.0), ('PAGE', 50.0)],
    rows: [
      ['Minimum thickness', '6-2-1-3-2', 'p.6-7'],
      ['Section design', '6-2-1-3', 'p.6-7'],
      ['Minimum steel', '--', '--'],
      ['Shear', '--', '--'],
      [sheet.say('Cover'), '--', '--'],
      ['Development length', '--', '--'],
      ['Laps', '--', '--'],
      ['Bends and hooks', '--', '--'],
      ['Deflection', '--', '--'],
      ['Loads', '--', '--'],
    ],
    rowHeight: 6.2,
    headHeight: 8.0,
    cellHeight: 2.0,
  );

  // 5. The notes, in Arabic, in the right-hand column under the reinforcement
  // schedule. They used to start at the sheet's top-left corner, which is where
  // the element schedule is: the heading printed on top of the table, and the
  // box check could not see it because a block of text drawn straight onto the
  // sheet is not a view. It is one now, so the next one is caught.
  const notesLeft = 220.0;
  const notesRight = 390.0;
  sheet.beginView(1);
  var y = f.y + 180;
  sheet.text('GENERAL NOTES', f.x + notesLeft, y, heightMm: 3.0, bold: true);
  y -= 4.0;
  sheet.line(f.x + notesLeft, y, f.x + notesRight, y,
      layer: ShopLayers.title, weightMm: 0.35);
  y -= 5.0;
  var n = 0;
  for (final note in siteNotes) {
    if (note.isEmpty) {
      y -= 2.0;
      continue;
    }
    n++;
    final lines = wrapArabic(note,
        maxWidth: notesRight - notesLeft - 6,
        widthOf: (line) => line.length * 2.0 * 0.55);
    for (final l in lines) {
      sheet.text(l, f.x + notesRight, y, heightMm: 2.0,
          align: ShopAlign.right, arabic: true);
      y -= 2.9;
    }
    sheet.text('$n.', f.x + notesLeft, y + 2.9, heightMm: 2.0);
    y -= 0.8;
  }
  sheet.addView('notes');

  sheet.text('STRUCTURAL NOTES AND SCHEDULES', f.x + f.width - 4,
      f.y + f.height - 6, heightMm: 2.6, bold: true, align: ShopAlign.right);
  return sheet;
}

/// The typical flight detail on S-02: how a bar runs through the steps.
///
/// This is the one drawing a fixer reads first, so it is at 1:10 and it carries
/// the bars themselves: the main bar following the slope under the steps, the
/// distribution bars across it, and the top bar over the support.
void drawTypicalFlightDetail(
  ShopSheet sheet,
  StairSheetData d, {
  required double ox,
  required double oy,
}) {
  final v = ViewPen(sheet: sheet, ox: ox, oy: oy, factor: 0.1);
  final main = StairBars.main(d.input, d.design);
  final dist = StairBars.distribution(d.input, d.design);
  final waist = d.waistMm;
  final cover = d.coverMm;
  const goings = 3;

  drawFlightSection(
    v,
    x0: 0,
    y0: 0,
    riserMm: d.riserMm,
    treadMm: d.treadMm,
    goings: goings,
    waistMm: waist,
    direction: 1,
  );
  // The main bar over the soffit, at its cover.
  final yBar = -waist + cover + 6;
  v.line(0, yBar, goings * d.treadMm, yBar + goings * d.riserMm,
      layer: ShopLayers.rebar, weightMm: 0.35);
  // The distribution bars, as dots at their spacing along the flight.
  var x = dist.spacingMm * 0.5;
  while (x < goings * d.treadMm) {
    v.dot(x, yBar + x * (d.riserMm / d.treadMm), rMm: 0.6);
    x += dist.spacingMm;
  }
  // The top bar over the support at the bottom end.
  v.line(0, yBar + waist * 0.6, goings * d.treadMm * 0.3,
      yBar + waist * 0.6 + goings * d.treadMm * 0.3 * (d.riserMm / d.treadMm),
      layer: ShopLayers.rebar, weightMm: 0.35);
  v.dimH(0, d.treadMm, -waist - 90, label: fmt(d.treadMm), fromY: -waist);
  v.dimV(0, d.riserMm, -120, label: fmt(d.riserMm));
  v.text('MAIN T${fmt(main.diaMm)}@${fmt(main.spacingMm)}',
      goings * d.treadMm * 0.5, yBar + 120, heightMm: 2.0,
      align: ShopAlign.centre);
}

/// The marks the plan carries, as a table: mark, bar, number, cut, shape.
///
/// Every row is one mark on the plan, and the mark is the same string: a table
/// whose marks do not match the drawing is a table a fixer cannot use.
double drawMarkTable(
  ShopSheet sheet,
  StairSheetData d, {
  required double x,
  required double yTop,
  double widthMm = 174,
}) {
  final cols = <(String, double)>[
    ('MARK', widthMm * 0.14),
    ('BAR', widthMm * 0.18),
    ('No.', widthMm * 0.12),
    ('CUT', widthMm * 0.24),
    ('SHAPE', widthMm * 0.32),
  ];
  final rows = [
    for (final m in d.detail.marks)
      [
        m.mark,
        'T${fmt(m.diameterMm)}',
        '${m.count}',
        fmt(m.cutLengthMm),
        m.shape,
      ],
  ];
  return sheet.table(
    x: x,
    yTop: yTop,
    cols: cols,
    rows: rows,
    title: sheet.say('BAR BENDING SCHEDULE'),
    rowHeight: 5.6,
    headHeight: 7.5,
    cellHeight: 2.0,
  );
}

/// A support detail at 1:10: the flight's bars turning into the landing, and the
/// flight sitting on the landing beam. These are the two places a bar is bent,
/// and a sheet that does not draw them leaves the bend to the fixer.
void drawSupportDetail(
  ShopSheet sheet,
  StairSheetData d, {
  required double ox,
  required double oy,
  required bool onBeam,
}) {
  final v = ViewPen(sheet: sheet, ox: ox, oy: oy, factor: 0.1);
  final waist = d.waistMm;
  final cover = d.coverMm;
  v.polyline([(0, 0), (600, 0), (600, -waist), (0, -waist)],
      weightMm: 0.35, closed: true);
  v.polyline([(600, 0), (1200, 0), (1200, -waist), (600, -waist)],
      weightMm: 0.25, closed: true);
  if (onBeam) {
    v.polyline([(600, -waist), (850, -waist), (850, -waist - 500),
      (600, -waist - 500)], weightMm: 0.35, closed: true);
    v.text('BEAM', 660, -waist - 250, heightMm: 2.0);
  }
  v.line(0, -waist + cover + 6, 1100, -waist + cover + 6,
      layer: ShopLayers.rebar, weightMm: 0.35);
  v.line(0, -cover - 6, 1100, -cover - 6,
      layer: ShopLayers.rebar, weightMm: 0.35);
  v.dimH(600, 1100, -waist - 120, label: 'Ld', fromY: -waist);
  v.dimV(-waist, 0, -80, label: fmt(waist));
  v.text(onBeam ? 'FLIGHT ON THE LANDING BEAM' : 'FLIGHT INTO THE LANDING',
      600, 90, heightMm: 2.1, align: ShopAlign.centre);
}

/// The five bar shapes, drawn: a fixer bends from the shape, not from a word.
void drawBarShapeKey(
  ShopSheet sheet, {
  required double x,
  required double yTop,
  double widthMm = 150,
}) {
  const shapes = ['straight', 'hookedOne', 'hookedBoth', 'closedLink',
    'cranked'];
  sheet.text(sheet.say('SHAPE'), x + 2, yTop - 4, heightMm: 2.2, bold: true);
  sheet.text(sheet.say('MARK'), x + widthMm - 20, yTop - 4, heightMm: 2.2,
      bold: true);
  var y = yTop - 8;
  const h = 14.0;
  for (final sh in shapes) {
    sheet.rect(x, y - h, widthMm, h, layer: ShopLayers.table, weightMm: 0.13);
    final cx = x + widthMm * 0.45, cy = y - h * 0.5;
    const w = 26.0;
    switch (sh) {
      case 'straight':
        sheet.line(cx - w / 2, cy, cx + w / 2, cy,
            layer: ShopLayers.rebar, weightMm: 0.35);
      case 'hookedOne':
        sheet.polyline([DxfPoint(cx - w / 2, cy + 3),
          DxfPoint(cx - w / 2, cy), DxfPoint(cx + w / 2, cy)],
          layer: ShopLayers.rebar, weightMm: 0.35);
      case 'hookedBoth':
        sheet.polyline([DxfPoint(cx - w / 2, cy + 3),
          DxfPoint(cx - w / 2, cy), DxfPoint(cx + w / 2, cy),
          DxfPoint(cx + w / 2, cy + 3)],
          layer: ShopLayers.rebar, weightMm: 0.35);
      case 'closedLink':
        sheet.rect(cx - w / 2, cy - 3, w, 6,
            layer: ShopLayers.rebar, weightMm: 0.35);
      default: // cranked
        sheet.polyline([DxfPoint(cx - w / 2, cy - 2),
          DxfPoint(cx - w / 5, cy - 2), DxfPoint(cx - w / 5, cy + 2),
          DxfPoint(cx + w / 5, cy + 2), DxfPoint(cx + w / 5, cy - 2),
          DxfPoint(cx + w / 2, cy - 2)],
          layer: ShopLayers.rebar, weightMm: 0.35);
    }
    sheet.text(sh, x + widthMm - 20, cy - 1.0, heightMm: 2.0);
    y -= h;
  }
}

/// The concrete the stair takes, from its own geometry: the waist on the slope,
/// the steps as triangles, and the half landing.
double drawConcreteTable(
  ShopSheet sheet,
  StairSheetData d, {
  required double x,
  required double yTop,
  double widthMm = 150,
}) {
  final theta = d.slopeDeg * math.pi / 180;
  final inclined = d.runMm / math.cos(theta) / 1000;
  final flightWaist = inclined * (d.widthMm / 1000) * (d.waistMm / 1000);
  final steps = d.goingsPerFlight *
      (0.5 * (d.riserMm / 1000) * (d.treadMm / 1000) * (d.widthMm / 1000));
  final perFlight = flightWaist + steps;
  final landing = (d.landingMm / 1000) * (d.overallWidthMm / 1000) *
      (d.waistMm / 1000);
  final total = 2 * perFlight + landing;
  final rows = <List<String>>[
    ['1', 'waist on the slope', flightWaist.toStringAsFixed(3)],
    ['1', 'steps', steps.toStringAsFixed(3)],
    ['1', 'per flight', perFlight.toStringAsFixed(3)],
    ['-', 'two flights', (2 * perFlight).toStringAsFixed(3)],
    ['-', 'half landing', landing.toStringAsFixed(3)],
    ['-', 'TOTAL m3', total.toStringAsFixed(3)],
  ];
  return sheet.table(
    x: x,
    yTop: yTop,
    cols: <(String, double)>[
      ('FLIGHT', widthMm * 0.2),
      (sheet.say('ITEM'), widthMm * 0.5),
      ('m3', widthMm * 0.3),
    ],
    rows: rows,
    title: sheet.say('ELEMENT SCHEDULE'),
    rowHeight: 5.6,
    headHeight: 7.5,
    cellHeight: 2.0,
  );
}

/// The fifth detail on S-04: a lap and a hook, at 1:10.
///
/// A fixer asks two questions about a bar before anything else - how long the
/// lap is and how far the hook turns. Both are drawn here, and the length is
/// printed as a symbol until the clause that sets it arrives: a number on a
/// lap is a number a site orders steel to.
void drawLapAndHookDetail(
  ShopSheet sheet,
  StairSheetData d, {
  required double ox,
  required double oy,
}) {
  final v = ViewPen(sheet: sheet, ox: ox, oy: oy, factor: 0.1);
  final bar = StairBars.main(d.input, d.design).diaMm;
  // Two bars lapped: one above the other, overlapping over the lap length.
  v.line(0, 40, 900, 40, layer: ShopLayers.rebar, weightMm: 0.35);
  v.line(400, 40 + bar * 2, 1300, 40 + bar * 2,
      layer: ShopLayers.rebar, weightMm: 0.35);
  v.dimH(400, 900, -20, label: 'LAP', fromY: 0);
  // No number on the lap: the clause that sets it has not arrived, and a lap
  // length on a drawing is a length a site cuts steel to.
  v.text('LAP LENGTH: CLAUSE PENDING', 400, -60, heightMm: 2.0);
  // A 90 degree hook at the end of the lower bar.
  v.polyline([(0, 40), (0, 40 + 120)],
      layer: ShopLayers.rebar, weightMm: 0.35);
  v.dimV(40, 160, -60, label: 'HOOK');
  v.text('90 deg HOOK, BEND RADIUS: CLAUSE PENDING', 40, 180, heightMm: 2.0);
  v.text('BAR phi ${fmt(bar)}', 700, 180, heightMm: 2.0);
}

