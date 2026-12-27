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
import '../engine/design/stair/stair_engine.dart';
import '../engine/design/stair/stair_space.dart';
import '../engine/input/project/project.dart';
import '../dxf/dxf_document.dart';
import 'shop_sheet.dart';

/// Everything one sheet needs, taken once so the six sheets cannot disagree.
class StairSheetData {
  StairSheetData({
    required this.project,
    required this.space,
    required this.design,
    required this.input,
    required this.coverMm,
    this.scaleDenominator = 25,
  });

  final Project project;
  final StairSpaceResult space;
  final StairResult design;

  /// The design's own inputs. The bar calls are made from them and from the
  /// result together, so the drawing prints the same call the schedule does.
  final StairInput input;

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

/// A view on the paper: real millimetres in, paper millimetres out.
class ViewPen {
  ViewPen({
    required this.sheet,
    required this.ox,
    required this.oy,
    required this.factor,
  });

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
}) {
  final v = ViewPen(
    sheet: sheet,
    ox: ox,
    oy: oy,
    factor: 1 / d.scaleDenominator,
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
}) {
  final v = ViewPen(
    sheet: sheet,
    ox: ox,
    oy: oy,
    factor: 1 / d.scaleDenominator,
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

/// The stair data table: every number the sheets are drawn from, in one place.
double drawStairDataTable(
  ShopSheet sheet,
  StairSheetData d, {
  required double x,
  required double yTop,
  double widthMm = 150,
}) {
  final cols = <(String, double)>[('ITEM', widthMm * 0.52),
    ('VALUE', widthMm * 0.48)];
  final rows = <List<String>>[
    ['Storey height', '${fmt(d.storeyMm)} mm'],
    ['Total risers', '${d.totalRisers.toInt()}'],
    ['Risers per flight', '${d.risersPerFlight.toInt()} + ${d.risersPerFlight.toInt()}'],
    ['Riser', '${fmt(d.riserMm)} mm'],
    ['Goings per flight', '${d.goingsPerFlight.toInt()}'],
    ['Going (tread)', '${fmt(d.treadMm)} mm'],
    ['2R + T (practice)', '${fmt(d.space.comfortMm)} mm'],
    ['Flight run', '${fmt(d.runMm)} mm'],
    ['Half landing', '${fmt(d.landingMm)} mm'],
    ['Opening (run + landing)', '${fmt(d.openingLengthMm)} mm'],
    ['Overall width', '${fmt(d.overallWidthMm)} mm'],
    ['Flight width', '${fmt(d.widthMm)} mm'],
    ['Well gap', '${fmt(d.gapMm)} mm'],
    ['Slope', '${d.slopeDeg.toStringAsFixed(2)} deg'],
    ['Waist', '${fmt(d.waistMm)} mm'],
    ['Cover', '${fmt(d.coverMm)} mm'],
    ['Levels', '0.000 / +${(d.midLevelMm / 1000).toStringAsFixed(3)} / '
        '+${(d.storeyMm / 1000).toStringAsFixed(3)}'],
    ['Clear headroom', '${fmt(d.space.headroomMm)} mm'],
  ];
  return sheet.table(
    x: x,
    yTop: yTop,
    cols: cols,
    rows: rows,
    title: 'STAIR DATA',
    rowHeight: 5.4,
    headHeight: 7.0,
    cellHeight: 1.9,
  );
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
  drawStairPlan(sheet, d, ox: f.x + 26, oy: f.y + f.height * 0.62);
  drawSectionAA(sheet, d, ox: f.x + 26, oy: f.y + 18);
  drawSectionBB(sheet, d, ox: f.x + 26 + 200, oy: f.y + 22);
  drawStairDataTable(sheet, d, x: f.x + f.width - 152, yTop: f.y + f.height * 0.45);

  sheet.text('PLAN  1:${d.scaleDenominator.toInt()}', f.x + 20,
      f.y + f.height - 6, heightMm: 2.6, bold: true);
  sheet.text('SECTION A-A  1:${d.scaleDenominator.toInt()}', f.x + 20,
      f.y + 2, heightMm: 2.6, bold: true);
  sheet.text('SECTION B-B  1:${d.scaleDenominator.toInt()}', f.x + 220,
      f.y + 2, heightMm: 2.6, bold: true);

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
    title: 'REINFORCEMENT LEGEND',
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
  drawReinforcementPlan(sheet, d, ox: f.x + 34, oy: f.y + f.height * 0.45);
  drawBarLegendTable(sheet, d, x: f.x + f.width - 174, yTop: f.y + f.height - 6);
  sheet.text('REINFORCEMENT PLAN  1:${d.scaleDenominator.toInt()}',
      f.x + 26, f.y + f.height - 6, heightMm: 2.6, bold: true);
  sheet.drawNotes([
    ...notes,
    'أطوال التثبيت والتراكب في العمود الأخير من جدول BARS AND ANCHORAGE '
    'بتتحدد من بند التثبيت، والخانة سايبة شرطة لحد ما البند يوصل. '
    'الشرطة معناها «لسه» مش صفر.',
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
}) {
  final v = ViewPen(
    sheet: sheet,
    ox: ox,
    oy: oy,
    factor: 1 / d.scaleDenominator,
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
  drawSectionFull(sheet, d, ox: f.x + 40, oy: f.y + 60);
  sheet.text('SECTION THROUGH BOTH FLIGHTS  1:${d.scaleDenominator.toInt()}',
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
    title: 'BARS AND ANCHORAGE',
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
