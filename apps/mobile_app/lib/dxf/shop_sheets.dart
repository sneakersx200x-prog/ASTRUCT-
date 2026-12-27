// The building's own sheets: a cover that indexes them, the general notes, and
// the foundation plan. Each is one ShopSheet, so the frame, the title block,
// the schedule and the notes are in the same place on every one of them.

import 'dart:math' as math;

import '../bar_spacing.dart';
import '../report/column_drawing.dart';
import '../report/set_from_model.dart' show twoWayDesignFor;
import '../beam_design.dart';
import '../beam_loads.dart';
import '../building_model.dart';
import '../column_engine.dart';
import '../cover_inputs.dart';
import 'dxf_document.dart' show DxfDocument;
import '../footing_engine.dart';
import '../levels.dart';
import '../slab_two_way.dart';
import '../wall_engine.dart';
import '../app_state.dart';
import '../bar_schedules.dart';
import 'beam_dxf.dart';
import 'footing_dxf.dart';
import 'column_dxf.dart'
    show
        ColumnDxf,
        ColumnPart,
        DxfLayers,
        bentHookFactor,
        columnScheduleRow,
        lapFactor;
import '../stair_cover.dart';
import 'dxf_document.dart';
import 'shop_sheet.dart';

/// The twelve sheets the set is made of, in the order they are read.
const List<({String number, String title})> shopSheetList = [
  (number: 'S-00', title: 'COVER AND SHEET INDEX'),
  (number: 'S-01', title: 'GENERAL NOTES'),
  (number: 'S-02', title: 'FOUNDATION PLAN'),
  (number: 'S-03', title: 'FOUNDATION DETAILS'),
  (number: 'S-04', title: 'COLUMN PLAN'),
  (number: 'S-05', title: 'COLUMN DETAILS'),
  (number: 'S-06', title: 'BEAM FRAME PLAN'),
  (number: 'S-07', title: 'BEAM DETAILS'),
  (number: 'S-08', title: 'SLAB PLAN'),
  (number: 'S-09', title: 'STAIR DETAILS'),
  (number: 'S-10', title: 'WALLS'),
  (number: 'S-11', title: 'BAR BENDING SCHEDULE'),
];

/// S-00: the cover, with the index of the other eleven.
DxfDocument coverSheet({
  required String projectName,
  required String scaleNote,
  required String levelNote,
  required String coverNote,
  required List<({String number, String title})> sheets,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
}) {
  final sheet = ShopSheet(
    projectName: projectName,
    number: 'S-00',
    title: 'COVER AND SHEET INDEX',
    scale: 100,
    revision: revision,
    date: date,
    isDemo: isDemo,
  );
  final doc = sheet.build(
    notes: [
      'Every number on every sheet is the designed value for this project, and '
          'every bar call prints the area it provides beside the area it was '
          'designed for.',
    ],
    notesAr: [
      'كل رقم على كل لوحة هو القيمة المصمَّمة لهذا المشروع، وكل نداء سيخ مطبوع بجانبه المساحة التي يوفّرها والمساحة المصمَّمة عليها.',
    ],
    levelLine: levelNote,
    coverLine: coverNote,
  );

  // The index, in the middle of the drawing area, large enough to read on an
  // A3 print: a cover whose index is a caption is not a cover.
  final area = sheet.drawnArea;
  final size = sheet.textMm * 1.4;
  var y = area.y1 - size * 4;
  final x = area.x0 + size * 2;
  doc.text(
    // The title is the project's own name, and the one place it is written
    // large enough to be the first thing read: an Arabic-Indic digit here is
    // not a style question, it is the digit the plate prints.
    latinDigits(projectName),
    x: x,
    y: y,
    heightMm: size * 2.2,
    layer: DxfLayers.title,
  );
  y -= size * 4;
  doc.text(
    'SHOP DRAWINGS   -   SHEET INDEX   -   ${sheets.length} SHEETS',
    x: x,
    y: y,
    heightMm: size * 1.3,
    layer: DxfLayers.title,
  );
  doc.text(
    scaleNote,
    x: x,
    y: y - size * 1.6,
    heightMm: size,
    layer: DxfLayers.text,
  );
  y -= size * 4;
  for (final s in sheets) {
    doc.text(
      '${s.number}     ${s.title}',
      x: x,
      y: y,
      heightMm: size,
      layer: DxfLayers.text,
    );
    y -= size * 2.1;
  }
  return doc;
}

/// S-01: the notes that apply to the whole set, each one a decision the sheets
/// below rely on.
DxfDocument generalNotesSheet({
  required String projectName,
  required String levelNote,
  required String coverNote,
  required String concreteNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
}) {
  final sheet = ShopSheet(
    projectName: projectName,
    number: 'S-01',
    title: 'GENERAL NOTES',
    scale: 100,
    // The notes are printed in Arabic and English; the column has to be wide
    // enough to hold both at the sheet's own text size without packing them.
    notesWmm: 385.0,
    revision: revision,
    date: date,
    isDemo: isDemo,
  );
  final doc = sheet.build(
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'Concrete: $concreteNote. Design to ECP 203-2025 unless a sheet says otherwise.',
      'Cover to the outermost bar as stated on each sheet; where a sheet is '
          'silent, the durability cover of the exposure class governs.',
      'Bar marks are unique across the set; a mark that appears on two sheets is '
          'the same bar and is counted once in the bar bending schedule.',
      'Laps and anchorage follow ECP 203-2025; no lap is shown on these sheets.',
      'Every dimension is in millimetres unless the sheet says metres.',
      'Every bar call is written as diameter @ spacing c/c, with the area it '
          'provides and the area it was designed for printed beside it.',
      'A sheet that cannot state a number the design needs says so on the sheet; '
          'no value is printed that the project did not set.',
      'Where a design clause does not exist - stairs in the 2025 print - the '
          'sheet names the clauses the design was carried out under instead.',
    ],
    notesAr: [
      'الخرسانة: $concreteNote. التصميم على الكود المصري ECP 203-2025 إلا إذا '
          'ذكرت اللوحة غير ذلك.',
      'التغطية للسيخ الخارجي كما هو مكتوب على كل لوحة؛ وإذا سكتت اللوحة يحكمها '
          'غطاء فئة التعرض للدوام.',
      'علامات الأسياخ موحَّدة على الطقم كله؛ والعلامة التي تظهر على لوحتين هي نفس '
          'السيخ وتُحسب مرة واحدة في جدول حديد التسليح.',
      'الأطوال والتماسك على الكود المصري ECP 203-2025؛ ولا يُرسم أي تراكب على هذه '
          'اللوحات.',
      'كل الأبعاد بالمليمتر إلا إذا ذكرت اللوحة المتر.',
      'كل نداء سيخ يُكتب قطر @ مسافة c/c، ومعه المساحة التي يوفّرها والمساحة '
          'المصمَّم عليها.',
      'اللوحة التي لا تستطيع ذكر رقم يحتاجه التصميم تقول ذلك على اللوحة؛ ولا '
          'يُطبع رقم لم يحدده المشروع.',
      'حيث لا يوجد بند في الكود — السلالم في طبعة 2025 — تذكر اللوحة البنود التي '
          'صُمِّم عليها بدلًا منه.',
    ],
  );
  return doc;
}

/// S-02: every footing on one plan, at its column's grid position, with its
/// mark, its size and the level it sits at, and the set's footing bars in the
/// sheet's own schedule.
DxfDocument foundationPlanSheet({
  required BuildingModel model,
  required FootingsDesign footings,
  required String projectName,
  required String levelNote,
  required String coverNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
  // The paper and the drawing scale are parameters so a test can print the same
  // plan at 1:100 and at 1:50 and compare what the dimensions say. A null paper
  // is the set's own paper, so this sheet follows the project's setting like
  // every other sheet in the set.
  SheetPaper? paper,
  int? drawingScale,
}) {
  final rows = <BarRow>[];
  for (final f in footings.results) {
    rows.add(
      BarRow(
        mark: '${f.code} MAIN',
        diaMm: footings.config.footingBarMm,
        count: f.barsB,
        spacingMm: f.spacingB,
        lengthMm: f.barLengthB * 1000,
        purpose: 'bottom, B direction',
      ),
    );
    rows.add(
      BarRow(
        mark: '${f.code} DIST',
        diaMm: footings.config.footingBarMm,
        count: f.barsL,
        spacingMm: f.spacingL,
        lengthMm: f.barLengthL * 1000,
        purpose: 'bottom, L direction',
      ),
    );
  }

  final sheet = ShopSheet(
    projectName: projectName,
    number: 'S-02',
    title: 'FOUNDATION PLAN',
    scale: 100,
    // The column layout: notes, schedule and title block down the right, so the
    // plan gets the sheet's full height and is drawn at 1:50.
    columnLayout: true,
    paper: paper,
    drawingScale: drawingScale ??
        planDrawingScale(
          model,
          paper ?? ShopSheet.defaultPaper,
          columnLayout: true,
        ),
    revision: revision,
    date: date,
    isDemo: isDemo,
  );
  final doc = sheet.build(
    bars: BarRow.merged(rows),
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'Footings are set out on the grid lines shown; every size is the designed size.',
      'The level is the underside of the footing; the lean concrete is below it.',
      'Bars are bottom only unless the schedule carries a top mark for that footing.',
      // The setting-out tolerance is a site note, and it is the one number on
      // this plan a surveyor measures against: without it he has the grid and
      // no statement of how close is close enough.
      'Setting out: plus or minus 5 mm per 6.00 m in any direction, and not '
          'more than 25 mm overall (clause 9-9).',
    ],
    notesAr: [
      'القواعد محدَّدة على محاور الشبكة المرسومة؛ وكل مقاس هو المقاس المصمَّم.',
      'المنسوب هو وش القاعدة السفلي، والخرسانة العادية تحته.',
      'الحديد سفلي فقط، إلا إذا كان جدول الحديد يحمل علامة حديد علوي لهذه القاعدة.',
      'التربيع والتوقيع: التفاوت 5 مم لكل 6.00 م في أي اتجاه، وبحد أقصى 25 مم للبُعد الكلي (بند 9-9).',
    ],
  );

  // The largest footing's half-size, so the bubbles stand outside the
  // footings and not inside them.
  var reachMm = 0.0;
  for (final f in footings.results) {
    final half = math.max(f.sizeBM, f.sizeLM) * 1000 / 2;
    if (half > reachMm) reachMm = half;
  }
  final g = drawGrid(doc, sheet, model, outerMm: reachMm);

  // The footings, each at its column's own position, with its mark under it.
  // A footing's mark is its column's id with the footing's own suffix, so the
  // two are matched on the id: C1-G1 is drawn at column C1.
  final byId = {for (final c in model.columns) c.id: c};
  for (final f in footings.results) {
    final c = byId[f.code.split('-').first];
    if (c == null) continue;
    final wMm = f.sizeBM * 1000 * g.fit;
    final lMm = f.sizeLM * 1000 * g.fit;
    final cx = g.px(c.xM * 1000);
    final cy = g.py(c.yM * 1000);
    doc.rect(cx - wMm / 2, cy - lMm / 2, wMm, lMm, layer: DxfLayers.concrete);
    // The mark goes under the footing, not through it: on the grid line it is
    // read through the grid.
    // The mark sits at the footing's top right corner, clear of both grid
    // lines: under the footing it falls among the dimension chain, and on the
    // grid line it is read through the line.
    // The mark and the size, right-aligned against the footing's left edge and
    // above it: inside the footing they sit on the two grid lines that cross
    // there, and to the right of the last axis they run into its bubbles.
    // The callout stands clear of the member: above its top edge and to the
    // right of its own axis, never on the edge and never on the grid line. A
    // fixed offset from the axis, not from the footing's corner, so a 3.1 m
    // footing and a 2.25 m one print their callouts in the same place and the
    // two never meet.
    final labelX = cx + sheet.smallMm * 1.0;
    const labelAlign = DxfAlign.left;
    doc.text(
      f.code,
      x: labelX,
      // The mark on top, the size under it: the plan is read mark first, then
      // the size the man setting the footing out works to.
      y: cy + lMm / 2 + sheet.smallMm * 2.6,
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
      align: labelAlign,
    );
    doc.text(
      '${(f.sizeBM * 1000).round()}x${(f.sizeLM * 1000).round()}',
      x: labelX,
      y: cy + lMm / 2 + sheet.smallMm * 1.1,
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
      align: labelAlign,
    );
  }

  final scaleText = (sheet.scale / g.fit).round();
  doc.text(
    'FOUNDATION PLAN   1:$scaleText',
    x: g.ox,
    // Under the plan, above the schedule: at the top it lands on the grid's
    // own bubbles, and a title read through a bubble is a title nobody reads.
    y: sheet.drawnArea.y0 + sheet.textMm * 0.6,
    heightMm: sheet.textMm * 1.2,
    layer: DxfLayers.title,
  );
  return doc;
}

/// The grid, drawn once and used by every plan sheet: a line per axis with a
/// bubble at its head, the span between each pair dimensioned, and the
/// transform that puts a model position on the sheet at one uniform scale.
class PlanGrid {
  const PlanGrid({
    required this.ox,
    required this.oy,
    required this.fit,
    required this.xs,
    required this.ys,
  });

  final double ox, oy, fit;

  /// The grid lines, in model millimetres from the model's own origin.
  final List<double> xs, ys;

  double px(double xMm) => ox + xMm * fit;
  double py(double yMm) => oy + yMm * fit;
}

/// The scales a drawing is read at. A sheet is drawn at one of these and the
/// SCALE cell prints that same number; anything between two of them is a scale
/// nobody has a bar for.
const List<int> kStandardScales = [10, 20, 25, 50, 100, 200, 250, 500];

/// The largest standard scale at or below [fit] (sheet units per model mm).
/// [unitScale] is the sheet's own units per paper millimetre.
double standardFit(double fit, double unitScale) {
  if (fit <= 0) return fit;
  final needed = unitScale / fit; // the 1:n this fit works out to
  for (final s in kStandardScales) {
    if (s >= needed) return unitScale / s;
  }
  return unitScale / kStandardScales.last;
}

/// The largest standard scale at which [model]'s grid fits [paper]'s drawing
/// zone. One place decides a plan's scale: the sheet header and the geometry
/// both read this, so a plan is never drawn at one scale and labelled at another.
int planDrawingScale(
  BuildingModel model,
  SheetPaper paper, {
  bool columnLayout = false,
}) {
  // The column layout leaves the drawing the full height of the sheet and a
  // width of about 380 mm on A2; the strip layout took a third of the height
  // for the schedule. Two layouts, two usable areas - a scale chosen for the
  // strip layout caps a column-layout plan at 1:100 for ever.
  final usableW = columnLayout
      ? paper.widthMm - 2 * kSheetMarginMm - 185.0 - 4.0
      : paper.widthMm - 28.0 - 7.0 - 88.0 - 14.0;
  final usableH = columnLayout
      ? paper.heightMm - 2 * kSheetMarginMm - 45.0
      : paper.heightMm - 7.0 - 7.0 - 40.0 - 20.0;
  // The members stand outside the axes - a footing reaches half its size past
  // its grid line - so the plan is wider than the building by that much on
  // both sides. 1.3 is the allowance for it; the grid's own fit is the final
  // word.
  final xMm = model.xSpans.fold<double>(0, (a, b) => a + b) * 1000 * 1.3;
  final yMm = model.ySpans.fold<double>(0, (a, b) => a + b) * 1000 * 1.3;
  for (final s in kStandardScales) {
    if (xMm / s <= usableW && yMm / s <= usableH) return s;
  }
  return kStandardScales.last;
}

/// Draws [model]'s grid inside [sheet]'s drawing area and returns the transform.
/// [outerMm] is how far the members reach beyond the axes, in model
/// millimetres: a footing of 2250 mm stands 1125 mm past its grid line, and a
/// bubble placed just outside the axis lands inside that footing. The grid's
/// frame is the members' frame, and the bubbles stand outside it.
PlanGrid drawGrid(
  DxfDocument doc,
  ShopSheet sheet,
  BuildingModel model, {
  double outerMm = 0,
}) {
  final area = sheet.drawnArea;
  final totalX = model.xSpans.fold<double>(0, (a, b) => a + b) * 1000;
  final totalY = model.ySpans.fold<double>(0, (a, b) => a + b) * 1000;
  final availW = (area.x1 - area.x0) - sheet.textMm * 1;
  final availH = (area.y1 - area.y0) - sheet.textMm * 3;
  // The bands the plan carries - bubbles at both ends, the dimension chain, the
  // title under it - are subtracted before the scale is chosen. Choosing the
  // scale on the plan alone and then clamping the annotations put the plan's
  // own bubbles outside the sheet when the members reached past the axes.
  final padUp = sheet.smallMm * (3.6 + 0.6);
  final padDown = sheet.smallMm * (4.6 + 3.4) + sheet.textMm * 1.6;
  // The bands measured off the drawing: the chain down the left with its
  // numbers, and the bubbles down the right. Nothing is added twice - the
  // members' own reach past the axes is the outerMm term.
  final padLeft = sheet.smallMm * 7.6;
  final padRight = sheet.smallMm * 4.2;
  final fitW = (availW - padLeft - padRight) / (totalX + 2 * outerMm);
  final fitH = (availH - padUp - padDown) / (totalY + 2 * outerMm);
  final rawFit = math.min(fitW, fitH);
  // The drawn scale is the sheet's declared drawing scale, so the geometry and
  // the SCALE cell are one number. rawFit is only a guard: a sheet that cannot
  // hold its plan at that scale steps down to the next standard scale, never to
  // 1:58 - a drawing is read at the scales on the scale bar, and a number
  // between two of them is a number nobody can measure against.
  final fit = standardFit(math.min(rawFit, sheet.fitUnits), sheet.scale.toDouble());
  var ox = area.x0 + sheet.textMm * 3 + (availW - totalX * fit) / 2;
  var oy = area.y0 + sheet.textMm * 14 + (availH - totalY * fit) / 2;
  // The grid carries more than its lines: a row of bubbles above it and the
  // dimension chain below and to the left. Centring the grid alone puts the
  // bubbles over the frame on a plan that fills its zone, so the grid is pulled
  // back inside the room its own annotations need.
  // The grid's own annotations are sheet distances, not model distances: a
  // bubble 1400 model mm above the grid prints 28 mm above it at 1:50 and
  // 14 mm at 1:100, so a plan that fits its zone at one scale overruns it at
  // the next. Every offset below is measured on the paper.
  final ext = sheet.smallMm * 1.2;
  final bubbleAt = sheet.smallMm * 3.6;
  final dimAt = sheet.smallMm * 4.6;
  // A bubble stands outside the frame on every axis, at both ends: clear of
  // the plan's own edge, and on the sides that carry a dimension chain, clear
  // of that too. Drawn inside, a circle lands in a footing and its letter is
  // read through the footing's bars.
  final outer = outerMm * fit;
  final bubbleFar = outer + dimAt + sheet.smallMm * 3.4;
  final bubbleUp = outer + bubbleAt + sheet.smallMm * 0.6;
  final bubbleRight = outer + bubbleAt + sheet.smallMm * 0.9;
  final chainDown = bubbleFar;
  final chainLeft = bubbleFar;
  if (oy + totalY * fit + bubbleUp > area.y1) {
    oy = area.y1 - bubbleUp - totalY * fit;
  }
  if (ox + totalX * fit + bubbleRight > area.x1) {
    ox = area.x1 - bubbleRight - totalX * fit;
  }
  if (ox - chainLeft < area.x0) {
    ox = area.x0 + chainLeft;
  }
  if (oy - chainDown < area.y0 + sheet.textMm * 1.6) {
    oy = area.y0 + sheet.textMm * 1.6 + chainDown;
  }

  double px(double xMm) => ox + xMm * fit;
  double py(double yMm) => oy + yMm * fit;

  var x = 0.0;
  final xs = <double>[0];
  for (final sp in model.xSpans) {
    x += sp * 1000;
    xs.add(x);
  }
  var y = 0.0;
  final ys = <double>[0];
  for (final sp in model.ySpans) {
    y += sp * 1000;
    ys.add(y);
  }

  for (var i = 0; i < xs.length; i++) {
    // The axis is the light dash-dot line and it stops at its bubbles: a solid
    // axis drawn heavier than the members reads as an edge of the building, and
    // one drawn through its own bubble cuts the letter in half.
    doc.line(
      px(xs[i]),
      py(0) - bubbleFar + sheet.smallMm * 0.6 + sheet.smallMm * 1.1,
      px(xs[i]),
      py(totalY) + outer + bubbleAt - sheet.smallMm * 1.1,
      layer: DxfLayers.centre,
    );
    // Both ends: the top of the axis and, below the dimension chain, its foot.
    for (final atY in [
      py(totalY) + outer + bubbleAt,
      py(0) - bubbleFar + sheet.smallMm * 0.6,
    ]) {
      doc.circle(px(xs[i]), atY, sheet.smallMm * 0.9, layer: DxfLayers.dims);
      doc.text(
        String.fromCharCode(65 + i),
        x: px(xs[i]) - sheet.smallMm * 0.5,
        y: atY - sheet.smallMm * 0.6,
        heightMm: sheet.smallMm,
        layer: DxfLayers.dims,
      );
    }
  }
  for (var j = 0; j < ys.length; j++) {
    doc.line(
      px(0) - bubbleFar + sheet.smallMm * 0.6 + sheet.smallMm * 1.1,
      py(ys[j]),
      px(totalX) + outer + bubbleAt - sheet.smallMm * 1.1,
      py(ys[j]),
      layer: DxfLayers.centre,
    );
    // Outside the dimension chain on the left, outside the plan on the right.
    for (final atX in [
      px(0) - bubbleFar + sheet.smallMm * 0.6,
      px(totalX) + outer + bubbleAt,
    ]) {
      doc.circle(atX, py(ys[j]), sheet.smallMm * 0.9, layer: DxfLayers.dims);
      doc.text(
        '${j + 1}',
        x: atX - sheet.smallMm * 0.5,
        y: py(ys[j]) - sheet.smallMm * 0.6,
        heightMm: sheet.smallMm,
        layer: DxfLayers.dims,
      );
    }
  }
  for (var i = 0; i < model.xSpans.length; i++) {
    doc.dimension(
      a: DxfPoint(px(xs[i]), py(0) - ext),
      b: DxfPoint(px(xs[i + 1]), py(0) - ext),
      axis: DxfDimAxis.x,
      lineAtMm: py(0) - dimAt,
      layer: DxfLayers.dims,
      textHeightMm: sheet.dimTextMm,
      // 2.25 mm on the paper: a dimension's arrowhead is read at arm's length
      // on a site copy, and a 0.9 mm triangle is a dot.
      arrowMm: sheet.smallMm * 0.9,
      // The printed number is the building's own millimetres, read from the
      // model before any scaling: a dimension that measures the drawing
      // doubles when the drawing scale changes, and a bay of 5 m reads 10 m.
      textOverride: (model.xSpans[i] * 1000).round().toString(),
    );
  }
  for (var j = 0; j < model.ySpans.length; j++) {
    doc.dimension(
      a: DxfPoint(px(0) - dimAt, py(ys[j])),
      b: DxfPoint(px(0) - dimAt, py(ys[j + 1])),
      axis: DxfDimAxis.y,
      lineAtMm: px(0) - dimAt,
      layer: DxfLayers.dims,
      textHeightMm: sheet.dimTextMm,
      // 2.25 mm on the paper: a dimension's arrowhead is read at arm's length
      // on a site copy, and a 0.9 mm triangle is a dot.
      arrowMm: sheet.smallMm * 0.9,
      textOverride: (model.ySpans[j] * 1000).round().toString(),
    );
  }
  return PlanGrid(ox: ox, oy: oy, fit: fit, xs: xs, ys: ys);
}

/// S-04: the columns on the plan, each at its grid position with its mark, and
/// every column group's bars in the sheet's own schedule.
DxfDocument columnPlanSheet({
  required BuildingModel model,
  required ColumnsDesign columns,
  required String projectName,
  required String levelNote,
  required String coverNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
}) {
  // Which columns each group actually carries. A group is one size and one
  // bar call for several columns, and a schedule that prints only the group's
  // own code leaves the man taking off steel unable to say which columns the
  // weight belongs to.
  final members = <String, List<String>>{};
  final groupOfColumn = <String, String>{};
  for (final grp in columns.groups) {
    final id = grp.code.split('-').first;
    groupOfColumn.putIfAbsent(id, () => grp.code);
  }
  for (final c in model.columns) {
    final code = groupOfColumn[c.id];
    if (code == null) continue;
    members.putIfAbsent(code, () => []).add(c.id);
  }
  // C1,C3,C6,C9,C12 prints as C1,3,6,9,12: the prefix is the same on every id
  // and the column is 185 mm wide.
  String membersOf(String code) {
    final list = members[code];
    if (list == null || list.isEmpty) return '';
    final head = list.first.substring(0, 1);
    final rest = list.map((e) => e.substring(1)).join(',');
    return '$head$rest';
  }

  final rows = <BarRow>[];
  for (final g in columns.groups) {
    final height = g.groupHeightM * 1000;
    final who = membersOf(g.code);
    rows.add(
      BarRow(
        mark: '${g.code} MAIN',
        diaMm: g.barDiaMm,
        count: g.barCount,
        spacingMm: 0,
        lengthMm: height,
        purpose: 'main bars, full height',
      ),
    );
    // The links: the two end zones at the tight spacing and the middle at the
    // wide one, counted the way the drawing spaces them.
    final endZone = g.confineLengthMm;
    // A spacing of zero is not a count: dividing by it gives Infinity, and
    // Infinity.toInt() is the crash the guard test was failing on.
    final endCount =
        g.stirrupEndMm <= 0 ? 0 : (endZone / g.stirrupEndMm).ceil() * 2;
    final midCount = endZone <= 0 || g.stirrupMidMm <= 0
        ? 0
        : ((height - 2 * endZone) / g.stirrupMidMm).ceil();
    rows.add(
      BarRow(
        mark: '${g.code} LINKS',
        diaMm: g.stirrupDiaMm,
        count: endCount + midCount,
        spacingMm: g.stirrupMidMm,
        lengthMm: 2 * (g.bMm + g.hMm) + 2 * 10 * g.stirrupDiaMm,
        purpose: 'links',
        shape: BarShape.stirrup,
        legsMm: [g.bMm, g.hMm],
        hookMm: 10 * g.stirrupDiaMm,
      ),
    );
  }

  final sheet = ShopSheet(
    projectName: projectName,
    number: 'S-04',
    title: 'COLUMN PLAN',
    scale: 100,
    // The column layout: the schedule and the notes stand in the column down
    // the right, so the plan gets the sheet's full height and can be drawn at
    // 1:50.
    columnLayout: true,
    drawingScale: planDrawingScale(
      model,
      ShopSheet.defaultPaper,
      columnLayout: true,
    ),
    revision: revision,
    date: date,
    isDemo: isDemo,
  );
  final doc = sheet.build(
    bars: BarRow.merged(rows),
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'A column is named by the grid intersection it stands on, and a schedule '
          'row is that name plus the group it belongs to: C2-G1 is column C2, '
          'not a bar mark of its own.',
      'Setting out: plus or minus 5 mm per 6.00 m in any direction, and not '
          'more than 25 mm overall (clause 9-9).',
      'A column whose section changes prints every section it has, in the '
          'order the groups run up the building: G1 is floors 1 to 3 and G2 is '
          'floors 4 to 5, and the first size is the one drawn.',
    ],
    notesAr: [
      'العمود اسمه تقاطع المحاور اللي واقف عليه، وصف الجدول هو الاسم ده زائد المجموعة: C2-G1 يعني العمود C2، مش علامة سيخ مستقلة.',
      'التربيع والتوقيع: التفاوت 5 مم لكل 6.00 م في أي اتجاه، وبحد أقصى 25 مم للبُعد الكلي (بند 9-9).',
      'العمود اللي بيتغيّر مقاسه بيتكتب بكل مقاساته بالترتيب من تحت لفوق: G1 من الدور الأول للتالت وG2 من الرابع للخامس، والمقاس الأول هو المرسوم.',
    ],
  );

    // Half the widest column: the bubbles stand outside the columns.
  var reachMm = 0.0;
  for (final g in columns.groups) {
    final half = math.max(g.bMm, g.hMm) / 2;
    if (half > reachMm) reachMm = half;
  }
  final g = drawGrid(doc, sheet, model, outerMm: reachMm);
  // Every group a column carries, not the first one: a column that changes
  // section above floor 3 has two sizes, and a plan that prints one of them
  // sends the man on the floor to pour the ground size all the way up.
  final byId = <String, List<ColumnGroupResult>>{};
  for (final grp in columns.groups) {
    byId.putIfAbsent(grp.code.split('-').first, () => []).add(grp);
  }
  for (final c in model.columns) {
    final grps = byId[c.id] ?? const <ColumnGroupResult>[];
    final grp = grps.isEmpty ? null : grps.first;
    final bMm = (grp?.bMm ?? 500) * g.fit;
    final hMm = (grp?.hMm ?? 500) * g.fit;
    // The sections in the order the groups run up the building, a repeated
    // size printed once.
    final sizes = <String>[];
    for (final one in grps) {
      final size = '${one.bMm.round()}x${one.hMm.round()}';
      if (!sizes.contains(size)) sizes.add(size);
    }
    final cx = g.px(c.xM * 1000);
    final cy = g.py(c.yM * 1000);
    doc.rect(cx - bMm / 2, cy - hMm / 2, bMm, hMm, layer: DxfLayers.concrete);
    // Mark and size, right-aligned above the column: inside it a 400 mm column
    // prints 4 mm wide at 1:100 and the label is wider than the member.
    final labelX = cx + sheet.smallMm * 1.0;
    const labelAlign = DxfAlign.left;
    // On the top row the callout goes below the column: above it is the axis
    // bubble, and a callout that leans on a bubble is a callout read as part of
    // the bubble.
    final topRow = (cy - g.py(g.ys.last)).abs() < 1;
    final labelY = topRow ? cy - hMm / 2 : cy + hMm / 2;
    doc.text(
      c.id,
      x: labelX,
      y: labelY + sheet.smallMm * (topRow ? -2.4 : 2.4),
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
      align: labelAlign,
    );
    doc.text(
      sizes.isEmpty ? '500x500' : sizes.join('/'),
      x: labelX,
      y: labelY + sheet.smallMm * (topRow ? -3.9 : 1.0),
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
      align: labelAlign,
    );
  }
  final scaleText = (100 / g.fit).round();
  doc.text(
    'COLUMN PLAN   1:$scaleText',
    x: g.ox,
    // Under the plan, above the schedule: at the top it lands on the grid's
    // own bubbles, and a title read through a bubble is a title nobody reads.
    y: sheet.drawnArea.y0 + sheet.textMm * 0.6,
    heightMm: sheet.textMm * 1.2,
    layer: DxfLayers.title,
  );
  return doc;
}

/// S-06: every beam line on the frame plan, named, with its own bars in the
/// sheet's schedule.
DxfDocument beamFramePlanSheet({
  required BuildingModel model,
  required String projectName,
  required String levelNote,
  required String coverNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
}) {
  final rows = <BarRow>[];
  // The section each line was designed at, so the plan prints the depth the
  // schedule was priced from and not a second opinion.
  final sections = <String, String>{};
  for (final line in model.beamLines) {
    final design = designBeamLineWithLoads(model, line);
    if (design == null) continue;
    sections[line.name] =
        '${design.design.widthMm.round()}x${design.design.depthMm.round()}';
    // The bars are the schedule's, not a second rule's: the same chooser that
    // prices this line is what the plan and the schedule both print.
    final call = drawnBeamCalls(
      beamElementSchedules(model, line, design).first,
    );
    final spanMm = line.totalSpanM * 1000;
    rows.add(
      BarRow(
        mark: '${line.name} BOT',
        diaMm: call.bottomDiaMm,
        count: call.bottomCount,
        spacingMm: 0,
        lengthMm: spanMm,
        purpose: 'bottom bars',
      ),
    );
    rows.add(
      BarRow(
        mark: '${line.name} TOP',
        diaMm: call.topDiaMm,
        count: call.topCount,
        spacingMm: 0,
        lengthMm: spanMm,
        purpose: 'top bars',
      ),
    );
    final links = (spanMm / design.design.stirrupSpacingMm).ceil();
    rows.add(
      BarRow(
        mark: '${line.name} LINKS',
        diaMm: design.design.stirrupBarMm,
        count: links,
        spacingMm: design.design.stirrupSpacingMm,
        lengthMm:
            2 * (design.design.widthMm + design.design.depthMm) +
            2 * 10 * design.design.stirrupBarMm,
        purpose: 'links',
        shape: BarShape.stirrup,
        legsMm: [design.design.widthMm, design.design.depthMm],
        hookMm: 10 * design.design.stirrupBarMm,
      ),
    );
  }

  final sheet = ShopSheet(
    projectName: projectName,
    number: 'S-06',
    title: 'BEAM FRAME PLAN',
    scale: 100,
    columnLayout: true,
    drawingScale: planDrawingScale(
      model,
      ShopSheet.defaultPaper,
      columnLayout: true,
    ),
    revision: revision,
    date: date,
    isDemo: isDemo,
  );
  final doc = sheet.build(
    bars: BarRow.merged(rows),
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'Beam marks are the grid line each beam sits on: X for the lines running '
          'along the X axis, Y for the lines running the other way.',
      'Every beam line is designed continuously over its supports, as one member.',
    ],
    notesAr: [
      'علامة الكمرة هي محور الشبكة الذي تقع عليه: X للمحاور الموازية لاتجاه X، وY للمحاور الموازية للاتجاه الآخر.',
      'كل كمرة مصمَّمة مستمرة على ركائزها كعضو واحد.',
    ],
  );

  final g = drawGrid(doc, sheet, model);
  final totalX = model.xSpans.fold<double>(0, (a, b) => a + b) * 1000;
  final totalY = model.ySpans.fold<double>(0, (a, b) => a + b) * 1000;
  for (final line in model.beamLines) {
    final n = int.tryParse(line.name.substring(1)) ?? 1;
    final horizontal = line.name.startsWith('X');
    final at = horizontal
        ? (n - 1 < g.ys.length ? g.ys[n - 1] : 0.0)
        : (n - 1 < g.xs.length ? g.xs[n - 1] : 0.0);
    if (horizontal) {
      doc.line(
        g.px(0),
        g.py(at),
        g.px(totalX),
        g.py(at),
        layer: DxfLayers.concrete,
      );
      // Inside the panel, just under its own line: at the right end the top
      // beam's name landed on the top vertical beam's name ("Y4" over "X3"),
      // and at the left end it landed on the grid's own bubble.
      // Under its own line, inside the panel - except on the first line, where
      // under it is the dimension chain and the bay numbers are read through
      // the beam's name. There the label goes above the line instead.
      final labelY = at == g.ys.first
          ? g.py(at) + sheet.smallMm * 1.2
          : g.py(at) - sheet.smallMm * 2.4;
      doc.text(
        line.name,
        // Clear of the vertical beam's own label, which stands at the left end
        // of every horizontal line: at 1 mm apart the two were printed on top
        // of each other at the top left corner.
        // Clear of the vertical beam's two lines of text at the left end of
        // every horizontal line: its section ("250x650") runs a hand's width
        // from its own line, and a horizontal name written at 5 mm printed on
        // top of it - "X3" over "250x650", which read as a beam that is not on
        // the plan at all.
        x: g.px(0) + sheet.smallMm * 12.0,
        y: labelY,
        heightMm: sheet.smallMm,
        layer: DxfLayers.text,
      );
      // The section beside the name: b x h, the depth the beam is drawn and
      // scheduled at.
      doc.text(
        sections[line.name] ?? '',
        x: g.px(0) + sheet.smallMm * 15.4,
        y: labelY,
        heightMm: sheet.smallMm,
        layer: DxfLayers.text,
      );
    } else {
      doc.line(
        g.px(at),
        g.py(0),
        g.px(at),
        g.py(totalY),
        layer: DxfLayers.concrete,
      );
      // The name sits to the right of its own grid line, not across it: a
      // vertical line through a two-character label is a line through it.
      // Inside the panel, under the top line: above it the name lands on the
      // axis bubble, and a name read through a bubble is not read.
      doc.text(
        line.name,
        x: g.px(at) + sheet.smallMm * 0.5,
        y: g.py(totalY) - sheet.smallMm * 1.2,
        heightMm: sheet.smallMm,
        layer: DxfLayers.text,
      );
      doc.text(
        sections[line.name] ?? '',
        x: g.px(at) + sheet.smallMm * 0.5,
        y: g.py(totalY) - sheet.smallMm * 2.7,
        heightMm: sheet.smallMm,
        layer: DxfLayers.text,
      );
    }
  }
  final scaleText = (100 / g.fit).round();
  doc.text(
    'BEAM FRAME PLAN   1:$scaleText',
    x: g.ox,
    // Under the plan, above the schedule: at the top it lands on the grid's
    // own bubbles, and a title read through a bubble is a title nobody reads.
    y: sheet.drawnArea.y0 + sheet.textMm * 0.6,
    heightMm: sheet.textMm * 1.2,
    layer: DxfLayers.title,
  );
  return doc;
}

/// The sheets that exist today, as the set's own list: what the cover indexes
/// and what the file carries, from one list so they cannot disagree.
/// S-11: the bar bending schedule for the whole set.
///
/// Every row is a row a sheet prints: the rows come from [sheetBarRows], which
/// each sheet writes as it is built, so this table cannot list a bar no sheet
/// carries or miss one that a sheet does. The SHEET column is the point of it -
/// a row a fixer cannot trace back to a drawing is a row he cannot build.
/// How many rows the whole set's schedule holds: the caller pages by it.
int barScheduleRowCount(List<({String number, String title})> sheets) {
  var n = 0;
  for (final s in sheets) {
    n += (sheetBarRows[s.number] ?? const <BarRow>[]).length;
  }
  return n;
}

DxfDocument barBendingScheduleSheet({
  required List<({String number, String title})> sheets,
  required String projectName,
  required String levelNote,
  required String coverNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
  int page = 0,
  int pages = 1,
  int perPage = 48,
}) {
  final sheet = ShopSheet(
    projectName: projectName,
    number: page == 0 ? 'S-11' : 'S-11${String.fromCharCode(96 + page)}',
    title: pages == 1
        ? 'BAR BENDING SCHEDULE'
        : 'BAR BENDING SCHEDULE (SHEET ${page + 1} OF $pages)',
    scale: 100,
    // A table, not a drawing.
    notToScale: true,
    revision: revision,
    date: date,
    isDemo: isDemo,
  );
  final doc = sheet.build(
    bars: const [],
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'Every row is a row of a sheet: the SHEET column says which sheet lists it.',
      'CUT is the cut length. A, B and C are the bend dimensions of the shape: the legs and the hook, and 2(A+B) + 2C = CUT for a closed link.',
      'The weight is 0.00617 x Ø² kg per metre.',
    ],
    notesAr: [
      'كل صف هو صف على لوحة: عمود SHEET يبيّن اللوحة التي تسرده.',
      'CUT هو طول القطع. وA وB وC أبعاد الانحناء للشكل: الرجلان والخطاف، و2(A+B) + 2C = CUT في الكانة المغلقة.',
      'الوزن على 0.00617 × Ø² كجم لكل متر.',
    ],
  );

  final all = <({String sheet, BarRow row})>[];
  for (final s in sheets) {
    for (final r in sheetBarRows[s.number] ?? const <BarRow>[]) {
      all.add((sheet: s.number, row: r));
    }
  }
  final entries = all.skip(page * perPage).take(perPage).toList();

  final area = sheet.drawnArea;
  final small = sheet.smallMm;
  final rowH = small * 1.75;
  const blocks = 2;
  final blockW = (area.x1 - area.x0) / blocks;
  final perBlock = (entries.length / blocks).ceil();
  // The stations leave SHAPE the room its own heading needs: at 0.45 and 0.52
  // the heading printed over the next column's, and "SHAPENo" is a column a
  // reader cannot find.
  // A, B and C are the bend dimensions of the shape in the SHAPE column: the
  // legs a bender sets his stops at, and the hook. They are the numbers the
  // bending is actually done to, and they sit beside the shape they belong to.
  final cols = [
    0.00,
    0.22,
    0.31,
    0.38,
    0.47,
    0.52,
    0.65,
    0.71,
    0.76,
    0.81,
    0.93,
  ];
  final heads = [
    'MARK',
    'SHEET',
    'BAR',
    'SHAPE',
    'No',
    'SPACING',
    'CUT',
    'A',
    'B',
    'C',
    'kg',
  ];

  void header(double x, double y) {
    for (var i = 0; i < heads.length; i++) {
      doc.text(
        heads[i],
        x: x + blockW * cols[i],
        y: y,
        heightMm: small,
        layer: DxfLayers.title,
      );
    }
    doc.line(
      x,
      y - rowH * 0.3,
      x + blockW,
      y - rowH * 0.3,
      layer: DxfLayers.title,
    );
  }

  for (var b = 0; b < blocks; b++) {
    final x = area.x0 + b * blockW;
    var y = area.y1 - small * 2.4;
    header(x, y);
    y -= rowH;
    final from = b * perBlock;
    final to = math.min(from + perBlock, entries.length);
    for (var i = from; i < to; i++) {
      final e = entries[i];
      final r = e.row;
      doc.text(
        r.mark,
        x: x + blockW * cols[0],
        y: y,
        heightMm: small,
        layer: DxfLayers.text,
      );
      doc.text(
        e.sheet,
        x: x + blockW * cols[1],
        y: y,
        heightMm: small,
        layer: DxfLayers.text,
      );
      doc.text(
        'Ø${r.diaMm.toStringAsFixed(0)}',
        x: x + blockW * cols[2],
        y: y,
        heightMm: small,
        layer: DxfLayers.text,
      );
      drawBarShape(doc, r.shape, x: x + blockW * cols[3], y: y, h: rowH * 0.62);
      doc.text(
        '${r.count}',
        x: x + blockW * cols[4],
        y: y,
        heightMm: small,
        layer: DxfLayers.text,
      );
      doc.text(
        r.spacingMm > 0 ? '@ ${r.spacingMm.toStringAsFixed(0)}' : '-',
        x: x + blockW * cols[5],
        y: y,
        heightMm: small,
        layer: DxfLayers.text,
      );
      doc.text(
        r.lengthMm.toStringAsFixed(0),
        x: x + blockW * cols[6],
        y: y,
        heightMm: small,
        layer: DxfLayers.text,
      );
      // The bend dimensions, or a dash where the bar has no bend: a straight
      // bar has one length, and it is the cut length two columns to the left.
      for (var k = 0; k < 3; k++) {
        final value = k < r.legsMm.length
            ? r.legsMm[k].toStringAsFixed(0)
            : (k == 2 && r.hookMm > 0 ? r.hookMm.toStringAsFixed(0) : '-');
        doc.text(
          value,
          x: x + blockW * cols[7 + k],
          y: y,
          heightMm: small,
          layer: DxfLayers.text,
        );
      }
      doc.text(
        r.weightKg.toStringAsFixed(1),
        x: x + blockW * cols[10],
        y: y,
        heightMm: small,
        layer: DxfLayers.text,
      );
      y -= rowH;
    }
    // The block's own total, under its last row.
    // The rows' own printed weights: the block total is added up off the paper.
    var kg = 0.0;
    for (var i = from; i < to; i++) {
      kg += printedKg(entries[i].row.weightKg);
    }
    doc.text(
      'BLOCK TOTAL ${kg.toStringAsFixed(1)} kg',
      x: x,
      y: y - rowH * 0.2,
      heightMm: small,
      layer: DxfLayers.title,
    );
  }

  // Per diameter, then the set.
  var y = area.y0 + small * 8.5;
  final byDia = <double, double>{};
  var total = 0.0;
  for (final e in entries) {
    final kg = printedKg(e.row.weightKg);
    byDia[e.row.diaMm] = (byDia[e.row.diaMm] ?? 0) + kg;
    total += kg;
  }
  final dias = byDia.keys.toList()..sort();
  final parts = [
    for (final d in dias)
      'Ø${d.toStringAsFixed(0)}: ${byDia[d]!.toStringAsFixed(1)} kg',
  ];
  doc.text(
    parts.join('     '),
    x: area.x0,
    y: y,
    heightMm: small,
    layer: DxfLayers.title,
  );
  doc.text(
    'TOTAL FOR THE SET ${total.toStringAsFixed(1)} kg',
    x: area.x0,
    y: y - small * 2.2,
    heightMm: small * 1.2,
    layer: DxfLayers.title,
  );
  doc.text(
    '${entries.length} marks on ${sheets.length} sheets',
    x: area.x0,
    y: y - small * 4.4,
    heightMm: small,
    layer: DxfLayers.text,
  );
  return doc;
}

List<({String number, String title, DxfDocument sheet})> builtShopSheets({
  required BuildingModel model,
  required ColumnsDesign columns,
  required FootingsDesign footings,
  required String projectName,
  required String levelNote,
  required String coverNote,
  required String concreteNote,

  /// The covers the project holds. When they are here, each sheet prints its
  /// own member's cover and the check that governs it, instead of one
  /// project-wide number repeated on every sheet: a column sheet that says 50
  /// while its own section says 25 is a sheet the site reads two ways.
  CoverInputs? covers,

  /// The project's levels, from the levels module. Every sheet prints the level
  /// its own drawing sits at, computed from the survey's datum: a level typed
  /// into a sheet is a number with no source, and `-1.500 m` is a depth, not a
  /// level.
  Levels? levels,
  SlabSettings slabSettings = const SlabSettings(),
  List<WallDesign> walls = const [],
  /// The paper the whole set prints on. A set is folded, filed and printed at
  /// one size, so this is set once for the set and read by every sheet: a sheet
  /// that decides its own paper arrives at A3 among A2 sheets.
  SheetPaper? paper,
  DxfDocument? stairSheet,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
}) {
  // One paper for this set, for every sheet built inside it.
  ShopSheet.defaultPaper = paper ?? SheetPaper.a2;
  // How many footing details one sheet carries: two on A2, one on A3. The
  // detail is laid out at a fixed size and scaled onto the sheet, so on the
  // smaller paper two of them leave a cell whose text has to be grown to stay
  // readable, and grown it lands on its own labels.
  final footingPerPage = ShopSheet.defaultPaper == SheetPaper.a3 ? 1 : 2;

  /// The cover line for one member family.
  String coverFor(String key) =>
      covers == null ? coverNote : StairCover.forMember(covers, key).line;

  /// The cover the column is drawn and designed at: the same number its sheet
  /// prints, so the section and the note cannot disagree.
  final columnCoverMm = covers == null
      ? 25.0
      : StairCover.forMember(covers, 'column').mm;

  /// One level line, computed from the survey.
  String levelFor(String what, double? metres) => metres == null
      ? levelNote
      : '$what ${metres >= 0 ? '+' : ''}${metres.toStringAsFixed(3)} m';
  final bottomOfFooting = levelFor(
    'bottom of footing',
    levels?.bottomOfFootingM,
  );
  final groundFloor = levelFor('FFL', levels?.groundFloorM);
  final topSoffit = levelFor('slab soffit', levels?.soffitOfM(model.floors));

  final sheets = <({String number, String title, DxfDocument sheet})>[];
  // The cover is built last, because it lists what was built; its entry is put
  // at the front of the list.
  final body = <({String number, String title, DxfDocument sheet})>[
    (
      number: 'S-01',
      title: 'GENERAL NOTES',
      sheet: generalNotesSheet(
        projectName: projectName,
        levelNote: levelNote,
        coverNote: coverNote,
        concreteNote: concreteNote,
        revision: revision,
        date: date,
        isDemo: isDemo,
      ),
    ),
    (
      number: 'S-02',
      title: 'FOUNDATION PLAN',
      sheet: foundationPlanSheet(
        model: model,
        footings: footings,
        projectName: projectName,
        levelNote: bottomOfFooting,
        coverNote: coverFor('footing'),
        revision: revision,
        date: date,
        isDemo: isDemo,
      ),
    ),
    // One sheet per two distinct footing sizes, with a continuation sheet when
    // the building has more: the sheet paginates, so the set has to carry every
    // page or the footings on the later ones have no drawing at all.
    for (
      var page = 0;
      page <
          (({
                    for (final f in footings.results)
                      '${(f.sizeBM * 1000).round()}x'
                          '${(f.sizeLM * 1000).round()}x'
                          '${f.thicknessMm.round()}',
                  }).length /
                  footingPerPage)
              .ceil();
      page++
    )
      (
        number: page == 0 ? 'S-03' : 'S-03${String.fromCharCode(96 + page)}',
        title: page == 0 ? 'FOUNDATION DETAILS' : 'FOUNDATION DETAILS (CONT.)',
        sheet: footingDetailsSheet(
          model: model,
          footings: footings,
          projectName: projectName,
          levelNote: bottomOfFooting,
          coverNote: coverFor('footing'),
          revision: revision,
          date: date,
          isDemo: isDemo,
          page: page,
          perPage: footingPerPage,
        ),
      ),
    (
      number: 'S-04',
      title: 'COLUMN PLAN',
      sheet: columnPlanSheet(
        model: model,
        columns: columns,
        projectName: projectName,
        levelNote: groundFloor,
        coverNote: coverFor('column'),
        revision: revision,
        date: date,
        isDemo: isDemo,
      ),
    ),
    // One sheet per floor: a column is built floor by floor, and the bars are
    // the ones the group that floor falls in was designed with.
    for (var floor = 1; floor <= model.floors; floor++)
      if (columnStoreyHasDetails(columns, floor, columns.config.floorsPerGroup))
        (
          number: floor == 1
              ? 'S-05'
              : 'S-05${String.fromCharCode(96 + floor - 1)}',
          title: 'COLUMNS - FLOOR $floor',
          sheet: columnStoreySheet(
            sheetNumber: floor == 1
                ? 'S-05'
                : 'S-05${String.fromCharCode(96 + floor - 1)}',
            model: model,
            columns: columns,
            // The grades the columns were designed with: a shop sheet drawn on a
            // config without them prints bars for a section nobody designed.
            config: ColumnsConfig(
              fcu: columns.config.fcu,
              fy: columns.config.fy,
              coverMm: columnCoverMm,
            ),
            projectName: projectName,
            levelNote: levelFor(
              'FFL floor $floor',
              levels?.storeyLevelM(floor),
            ),
            coverNote: coverFor('column'),
            storey: floor,
            storeyNote: 'floor to floor '
                '${model.heightsM[floor - 1].toStringAsFixed(2)} m',
            revision: revision,
            date: date,
            isDemo: isDemo,
          ),
        ),
    (
      number: 'S-06',
      title: 'BEAM FRAME PLAN',
      sheet: beamFramePlanSheet(
        model: model,
        projectName: projectName,
        levelNote: topSoffit,
        coverNote: coverFor('beam'),
        revision: revision,
        date: date,
        isDemo: isDemo,
      ),
    ),
    (
      number: 'S-07',
      title: 'BEAM DETAILS',
      sheet: beamDetailsSheet(
        model: model,
        projectName: projectName,
        levelNote: '3.100 m',
        coverNote: coverFor('beam'),
        revision: revision,
        date: date,
        isDemo: isDemo,
      ),
    ),
    (
      number: 'S-08',
      title: 'SLAB PLAN',
      sheet: slabPlanSheet(
        model: model,
        slab: slabSettings,
        projectName: projectName,
        levelNote: topSoffit,
        coverNote: coverFor('slab'),
        revision: revision,
        date: date,
        isDemo: isDemo,
      ),
    ),
    if (stairSheet != null)
      (number: 'S-09', title: 'STAIR DETAILS', sheet: stairSheet),
    // A project with no walls gets no wall sheet: an empty sheet with a
    // heading on it is a sheet the site opens twice looking for a drawing that
    // was never made. The index is built from this list, so the numbering
    // closes up behind it.
    if (walls.isNotEmpty)
      (
        number: 'S-10',
        title: 'WALL ELEVATIONS AND SECTIONS',
        sheet: wallsSheet(
          walls: walls,
          projectName: projectName,
          levelNote: topSoffit,
          coverNote: coverFor('slab'),
          revision: revision,
          date: date,
          isDemo: isDemo,
        ),
      ),
  ];

  // The bar schedule is built after every other sheet, because it is their
  // rows: a schedule built first would have nothing to list.
  final scheduleSources = [
    for (final s in body) (number: s.number, title: s.title),
  ];
  final scheduleRows = barScheduleRowCount(scheduleSources);
  const perSchedulePage = 48;
  final schedulePages = scheduleRows == 0
      ? 1
      : (scheduleRows / perSchedulePage).ceil();
  for (var page = 0; page < schedulePages; page++) {
    body.add((
      number: page == 0 ? 'S-11' : 'S-11${String.fromCharCode(96 + page)}',
      title: 'BAR BENDING SCHEDULE',
      sheet: barBendingScheduleSheet(
        sheets: scheduleSources,
        page: page,
        pages: schedulePages,
        perPage: perSchedulePage,
        projectName: projectName,
        levelNote: levelFor('FFL', levels?.groundFloorM),
        coverNote: 'per member - see each sheet',
        revision: revision,
        date: date,
        isDemo: isDemo,
      ),
    ));
  }

  final index = [for (final s in body) (number: s.number, title: s.title)];
  sheets.add((
    number: 'S-00',
    title: 'COVER AND SHEET INDEX',
    sheet: coverSheet(
      projectName: projectName,
      scaleNote: 'SCALE 1:100 unless a sheet says otherwise',
      levelNote: levelNote,
      coverNote: coverNote,
      sheets: index,
      revision: revision,
      date: date,
      isDemo: isDemo,
    ),
  ));
  sheets.addAll(body);
  return sheets;
}

/// How many times a sheet may re-set a drawing's words before it reports
/// that they do not reach the printed floor.
const int kWordPasses = 5;

/// S-05: the column details. One elevation and section for each distinct
/// section in the building, drawn from the element module's own drawing at 1:1
/// and scaled onto the sheet, with every group's bars in the sheet's schedule.
DxfDocument columnDetailsSheet({
  required BuildingModel model,
  required ColumnsDesign columns,
  required ColumnsConfig config,
  required String projectName,
  required String levelNote,
  required String coverNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
  int page = 0,
}) {
  final rows = <BarRow>[];
  for (final g in columns.groups) {
    rows.add(
      BarRow(
        mark: '${g.code} MAIN',
        diaMm: g.barDiaMm,
        count: g.barCount,
        spacingMm: 0,
        lengthMm: g.groupHeightM * 1000,
        purpose: 'main bars',
      ),
    );
    final endZone = g.confineLengthMm;
    final endCount = (endZone / g.stirrupEndMm).ceil() * 2;
    final midCount = endZone <= 0
        ? 0
        : ((g.groupHeightM * 1000 - 2 * endZone) / g.stirrupMidMm).ceil();
    rows.add(
      BarRow(
        mark: '${g.code} LINKS',
        diaMm: g.stirrupDiaMm,
        count: endCount + midCount,
        spacingMm: g.stirrupMidMm,
        lengthMm: 2 * (g.bMm + g.hMm) + 2 * 10 * g.stirrupDiaMm,
        purpose: 'links',
        shape: BarShape.stirrup,
        legsMm: [g.bMm, g.hMm],
        hookMm: 10 * g.stirrupDiaMm,
      ),
    );
  }

  final sheet = ShopSheet(
    projectName: projectName,
    number: page == 0 ? 'S-05' : 'S-05${String.fromCharCode(96 + page)}',
    title: page == 0 ? 'COLUMN DETAILS' : 'COLUMN DETAILS (CONT.)',
    scale: 100,
    revision: revision,
    date: date,
    isDemo: isDemo,
    notesWmm: 120.0,
  );
  final doc = sheet.build(
    bars: BarRow.merged(rows),
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'One detail per section size; the schedule lists every group that uses it.',
      'The elevation is broken: the two shown lengths are the top and the foot, '
          'and the total height is written on the dimension.',
      'Links are at the tight spacing over Lc at both ends and at the wide '
          'spacing between, as the schedule states.',
    ],
    notesAr: [
      'تفصيلة واحدة لكل مقاس مقطع؛ والجدول يسرد كل مجموعة تستخدمه.',
      'المنسوب مقطوع: الطولان المرسومان هما العلوي والقاعدة، والارتفاع الكلي مكتوب على البُعد.',
      'الكانات بمسافة ضيقة على Lc في الطرفين، وبالمسافة الواسعة بينهما، كما يقول الجدول.',
    ],
  );

  // One group per distinct section, in the order the catalogue lists them.
  final distinct = <String, ColumnGroupResult>{};
  for (final g in columns.groups) {
    distinct.putIfAbsent('${g.bMm.round()}x${g.hMm.round()}', () => g);
  }
  // Two details to a sheet, and a continuation sheet when the building has
  // more sizes: four sections at 1:111 on one sheet is four smudges.
  const perSheet = 2;
  final all = distinct.values.toList();
  final list = all.skip(page * perSheet).take(perSheet).toList();
  final area = sheet.drawnArea;
  final perRow = math.min(2, list.length);
  final cellW = (area.x1 - area.x0) / perRow;
  final cellH =
      (area.y1 - area.y0 - sheet.textMm * 10) / ((list.length / perRow).ceil());

  for (var i = 0; i < list.length; i++) {
    final g = list[i];
    final drawing = ColumnDxf.fromGroup(
      group: g,
      config: config,
      projectName: projectName,
      date: date,
      isDemo: isDemo,
    ).build();
    // The drawing's own words, measured and re-sized so the smallest of them
    // prints at the sheet's 2.5 mm: the drawing is made at 1:1 and scaled onto
    // the sheet, so its text would otherwise print at whatever the fit gives.
    // Scale, re-measure, scale again: the words are part of the drawing's
    // extent, so growing them grows the drawing and shrinks the fit it lands
    // at. One pass left the smallest note at 246 units on S-03 - the fit had
    // moved under it - so the loop runs until the printed size is the sheet's.
    for (var pass = 0; pass < 4; pass++) {
      final ex = drawing.extent;
      final f = math.min(
        0.92 * cellW / (ex.maxX - ex.minX),
        0.90 * cellH / (ex.maxY - ex.minY),
      );
      final s = drawing.smallestText;
      if (f <= 0 || s <= 0) break;
      // A hair over the floor: 2.5 mm exactly rounds to a number that is
      // still under it once the file is written and read back.
      final k = sheet.smallMm * 1.004 / (s * f);
      if ((k - 1).abs() < 0.004) break;
      drawing.scaleText(k);
    }
    final e = drawing.extent;
    final w = e.maxX - e.minX, h = e.maxY - e.minY;
    // Snapped to a standard scale: the largest standard scale the drawing fits
    // at. A detail printed at 1:26 is a detail nobody can measure off, and the
    // difference between 1:26 and 1:25 is 4% of a cell.
    final fit = standardFit(
      math.min(0.92 * cellW / w, 0.90 * cellH / h),
      sheet.scale.toDouble(),
    );
    final col = i % perRow;
    final row = i ~/ perRow;
    final cx = area.x0 + col * cellW + (cellW - w * fit) / 2;
    final cy = area.y1 - (row + 1) * cellH + (cellH - h * fit) / 2;
    doc.addDrawing(
      drawing,
      dx: cx - e.minX * fit,
      dy: cy - e.minY * fit,
      scale: fit,
    );
    doc.text(
      '${g.bMm.toStringAsFixed(0)} x ${g.hMm.toStringAsFixed(0)}   '
      'SCALE 1:${(100 / fit).round()}',
      x: cx,
      y: cy + h * fit + sheet.smallMm * 1.4,
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
    );
  }
  return doc;
}



/// The links of one beam line, as the schedule carries them.
///
/// Two rows when the design has two spacings - the tight one over the confine
/// zone at each support, the wide one between - and one row when it has one.
/// A single row over the whole span at the tight spacing is a quantity the
/// design never made: it pays for steel that is not there, and it tells the
/// bender there is one spacing where there are two.
///
/// Extracted so the two-zone case can be tested: no beam in the fixture
/// building has two spacings, so the branch would otherwise never run.
List<BarRow> beamLinkRows({
  required String lineName,
  required double spanMm,
  required double widthMm,
  required double depthMm,
  required double sSupMm,
  required double sMaxMm,
  required double barMm,
}) {
  final out = <BarRow>[];
  final sSup = sSupMm;
  final sMax = sMaxMm > 0 ? sMaxMm : sSup;
  // The confine zone at a support: the lesser of half the clear span and
  // twice the beam's depth. The engine computes it; the plate states it.
  final btMm = math.min(spanMm / 2, 2 * depthMm);
  final cutMm = 2 * (widthMm + depthMm) + 2 * 10 * barMm;
  final twoZones = sSup > 0 && sMax > 0 && (sMax - sSup).abs() > 0.5;
  BarRow row(String mark, int count, double spacing, String purpose) => BarRow(
    mark: mark,
    diaMm: barMm,
    count: count,
    spacingMm: spacing,
    lengthMm: cutMm,
    purpose: purpose,
    shape: BarShape.stirrup,
    legsMm: [widthMm, depthMm],
    hookMm: 10 * barMm,
  );
  if (!twoZones) {
    if (sSup > 0) {
      out.add(row('$lineName LINKS', (spanMm / sSup).ceil(), sSup,
          'links, one spacing over the span'));
    }
    return out;
  }
  out.add(row('$lineName LINK-S', (2 * (btMm / sSup).ceil()).toInt(), sSup,
      'links, support zone'));
  final midRun = spanMm - 2 * btMm;
  if (midRun > 0) {
    out.add(row('$lineName LINK-M', (midRun / sMax).ceil(), sMax,
        'links, between the support zones'));
  }
  return out;
}

/// The support zone of one beam, at 1:20: the tight link spacing over the
/// confine zone and the wide one beyond it, with the zone dimensioned.
///
/// This is the one view the elevation and the section cannot give: the section
/// says how many legs a link has, the elevation says the beam runs, and neither
/// says where the spacing changes. A bender who cannot see the change sets the
/// tight spacing over the whole span, or the wide one over the support.
void supportZoneDetail(
  DxfDocument doc, {
  required ShopSheet sheet,
  required double atX,
  required double atY,
  required double widthMm,
  required double depthMm,
  required double sSupMm,
  required double sMaxMm,
  required double btMm,
  required double barMm,
  required String label,
}) {
  const scale = 20.0;
  final k = 100 / scale;
  final w = btMm * k;
  final h = depthMm * k;
  // The beam over the support, and the support itself under it.
  doc.rect(atX, atY, w, h, layer: DxfLayers.concrete);
  doc.rect(atX - 150 * k * 0.5, atY - 300 * k * 0.5, 150 * k, 300 * k * 0.5,
      layer: DxfLayers.concrete);
  // The links: at the tight spacing over the zone, and the first wide one past
  // it, so the change is drawn and not only written.
  final inset = 25 * k;
  for (var at = sSupMm; at <= btMm; at += sSupMm) {
    doc.line(atX + at * k, atY + inset, atX + at * k, atY + h - inset,
        layer: DxfLayers.links);
  }
  if (sMaxMm > 0) {
    for (var at = btMm + sMaxMm; at <= btMm + sMaxMm * 2; at += sMaxMm) {
      doc.line(atX + at * k, atY + inset, atX + at * k, atY + h - inset,
          layer: DxfLayers.links);
    }
  }
  // The bars, top and bottom.
  doc.line(atX, atY + inset, atX + w, atY + inset, layer: DxfLayers.bars);
  doc.line(atX, atY + h - inset, atX + w, atY + h - inset,
      layer: DxfLayers.bars);
  // The zone, dimensioned, and what changes at its end.
  doc.dimension(
    a: DxfPoint(atX, atY),
    b: DxfPoint(atX + w, atY),
    axis: DxfDimAxis.x,
    lineAtMm: atY - 120 * k,
    layer: DxfLayers.dims,
    textHeightMm: sheet.smallMm,
    arrowMm: sheet.smallMm * 0.6,
    // The drawing is at 1:20, so the measured length is five times the zone:
    // the number printed is the zone itself, in millimetres.
    textOverride: btMm.toStringAsFixed(0),
  );
  doc.text(
    label,
    x: atX,
    y: atY + h + sheet.smallMm * 2.0,
    heightMm: sheet.smallMm,
    layer: DxfLayers.title,
  );
}

/// S-07: the beam details. One elevation and section for each distinct beam
/// size, drawn from the element module's own drawing at 1:1 and scaled onto the
/// sheet, with every beam line's bars in the sheet's schedule.
DxfDocument beamDetailsSheet({
  required BuildingModel model,
  required String projectName,
  required String levelNote,
  required String coverNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
  int page = 0,
}) {
  final rows = <BarRow>[];
  final designs =
      <({String name, BeamDesign design, BeamDesignInputs inputs})>[];
  for (final line in model.beamLines) {
    final d = designBeamLineWithLoads(model, line);
    if (d == null) continue;
    designs.add((name: line.name, design: d.design, inputs: d.inputs));
    final call = drawnBeamCalls(beamElementSchedules(model, line, d).first);
    final spanMm = line.totalSpanM * 1000;
    rows.add(
      BarRow(
        mark: '${line.name} BOT',
        diaMm: call.bottomDiaMm,
        count: call.bottomCount,
        spacingMm: 0,
        lengthMm: spanMm,
        purpose: 'bottom bars',
      ),
    );
    rows.add(
      BarRow(
        mark: '${line.name} TOP',
        diaMm: call.topDiaMm,
        count: call.topCount,
        spacingMm: 0,
        lengthMm: spanMm,
        purpose: 'top bars',
      ),
    );
    rows.addAll(beamLinkRows(
      lineName: line.name,
      spanMm: spanMm,
      widthMm: d.design.widthMm,
      depthMm: d.design.depthMm,
      sSupMm: d.design.stirrupSpacingMm,
      sMaxMm: d.design.stirrupMaxSpacingMm,
      barMm: d.design.stirrupBarMm,
    ));
  }

  final sheet = ShopSheet(
    projectName: projectName,
    number: page == 0 ? 'S-07' : 'S-07${String.fromCharCode(96 + page)}',
    title: page == 0 ? 'BEAM DETAILS' : 'BEAM DETAILS (CONT.)',
    scale: 100,
    // Every view on this sheet is dimensioned at its own scale, and each one
    // says which beside it.
    viewsHaveOwnScales: true,
    revision: revision,
    date: date,
    isDemo: isDemo,
    notesWmm: 120.0,
  );
  final doc = sheet.build(
    bars: BarRow.merged(rows),
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'One elevation and section per beam size; the schedule lists every beam '
          'line that uses it, with its bottom, top and link steel.',
      'Bottom bars are the designed count over the whole span; top bars are the '
          'designed count over the supports.',
    ],
    notesAr: [
      'منسوب واحد ومقطع واحد لكل مقاس كمرة؛ والجدول يسرد كل كمرة تستخدمه، مع حديدها السفلي والعلوي والكانات.',
      'الحديد السفلي هو العدد المصمَّم على البحر كله؛ والعلوي هو العدد المصمَّم على الركائز.',
    ],
  );

  // One detail per distinct size, from the beam line that governs it (the one
  // with the largest steel), so the detail drawn is the worst case built.
  final distinct =
      <String, ({String name, BeamDesign design, BeamDesignInputs inputs})>{};
  for (final d in designs) {
    final key = '${d.design.widthMm.round()}x${d.design.depthMm.round()}';
    final held = distinct[key];
    if (held == null ||
        d.design.asPosMm2 + d.design.asNegMm2 >
            held.design.asPosMm2 + held.design.asNegMm2) {
      distinct[key] = d;
    }
  }
  // Two to a sheet: at three the cell is too short for a 1:10 section, and the
  // bars in a section read at 1:20 are specks. A detail the man building the
  // beam cannot read is worth less than a sheet with paper left on it.
  const perSheet = 2;
  final all = distinct.values.toList();
  final list = all.skip(page * perSheet).take(perSheet).toList();
  final area = sheet.drawnArea;
  // One beam to the width of the sheet: two across left each of them 1.51 mm of
  // text. The page carries two rows instead.
  final perRow = 1;
  final cellW = (area.x1 - area.x0) / perRow;
  final cellH =
      (area.y1 - area.y0 - sheet.textMm * 10) / (list.length / perRow).ceil();

  for (var i = 0; i < list.length; i++) {
    final d = list[i];
    final line = model.beamLines.firstWhere((l) => l.name == d.name);
    // The drawing is its geometry only: the sheet writes every word on it, at
    // the sheet's own size. Growing a drawing's own text cannot work - the
    // words and the drawing grow together, so the printed size does not move
    // (measured: 151 units before, 160 after four passes).
    final lineDesign = designBeamLineWithLoads(model, line);
    if (lineDesign == null) continue;
    final beamCalls = drawnBeamCalls(
      beamElementSchedules(model, line, lineDesign).first,
    );
    // The elevation at the largest standard scale that fits its cell, the
    // section at the largest standard scale that keeps it readable: two views
    // of one beam at two scales is how a beam detail is drawn, and 1:16 or
    // 1:19 is a scale no bar on the bar scale can be read against.
    final spanMm = line.beams.fold<double>(0, (a, b) => a + b.spanM) * 1000;
    final cellWMm = cellW * 0.01;
    final cellHMm = cellH * 0.01;
    var elevScale = kStandardScales.last;
    for (final sc in kStandardScales) {
      if (spanMm / sc <= cellWMm * 0.80 &&
          d.design.depthMm / sc <= cellHMm * 0.30) {
        elevScale = sc;
        break;
      }
    }
    // The section is fitted to the cell it sits in, not to a fixed 70 mm: at
    // three details a sheet the cell is shorter than that, and a section taller
    // than its cell runs into the sheet's own bar schedule.
    var secScale = kStandardScales.last;
    for (final sc in kStandardScales) {
      if (d.design.depthMm / sc <= cellHMm * 0.50 &&
          d.design.widthMm / sc <= cellWMm * 0.20) {
        secScale = sc;
        break;
      }
    }
    final fit = sheet.scale / elevScale;
    final sectionFactor = elevScale / secScale;
    final drawing = BeamDxf(
      line: line,
      design: d.design,
      inputs: d.inputs,
      calls: beamCalls,
      projectName: projectName,
      date: date,
      isDemo: isDemo,
      drawText: false,
      // The dimension numbers are text like any other: set them in the
      // drawing's units so they print at 2.5 mm at this scale.
      dimTextMm: sheet.smallMm / fit,
      sectionScale: sectionFactor,
    ).build();
    final e = drawing.geometryExtent;
    final w = e.maxX - e.minX;
    final h = e.maxY - e.minY;

    final col = i % perRow;
    final row = i ~/ perRow;
    final cx = area.x0 + col * cellW + (cellW - w * fit) / 2;
    final cy = area.y1 - (row + 1) * cellH + (cellH - h * fit) / 2;
    doc.addDrawing(
      drawing,
      dx: cx - e.minX * fit,
      dy: cy - e.minY * fit,
      scale: fit,
    );

    // The words, written here at 2.5 mm: what the drawing is, its steel, and
    // the scale it is drawn at.
    final bars = beamCalls;
    final labelH = sheet.smallMm;
    var ly = cy - labelH * 2.0;
    doc.text(
      '${d.design.widthMm.toStringAsFixed(0)} x '
      '${d.design.depthMm.toStringAsFixed(0)}   ${d.name}   '
      'ELEVATION 1:$elevScale   SECTION 1:$secScale',
      x: cx,
      y: ly,
      heightMm: labelH,
      layer: DxfLayers.title,
    );
    ly -= labelH * 1.6;
    doc.text(
      'BOTTOM: ${bars.bottomLabel}  As ${d.design.asPosMm2.round()}',
      x: cx,
      y: ly,
      heightMm: labelH,
      layer: DxfLayers.text,
    );
    ly -= labelH * 1.6;
    doc.text(
      'TOP: ${bars.topLabel}  As ${d.design.asNegMm2.round()}',
      x: cx,
      y: ly,
      heightMm: labelH,
      layer: DxfLayers.text,
    );
    ly -= labelH * 1.6;
    // What the links are: one spacing when the design gives one, two when it
    // gives two. A caption that promises a change the schedule does not carry
    // is a bender looking for a zone that is not there.
    final linksText =
        (d.design.stirrupMaxSpacingMm - d.design.stirrupSpacingMm).abs() <= 0.5
        ? 'LINKS Ø${d.design.stirrupBarMm.round()} @ '
              '${d.design.stirrupSpacingMm.round()} c/c over the span   '
              'As min ${d.design.asMinMm2.round()} mm2'
        : 'LINKS Ø${d.design.stirrupBarMm.round()} @ '
              '${d.design.stirrupSpacingMm.round()} c/c over the support zone, '
              '@ ${d.design.stirrupMaxSpacingMm.round()} between   '
              'As min ${d.design.asMinMm2.round()} mm2';
    doc.text(
      linksText,
      x: cx,
      y: ly,
      heightMm: labelH,
      layer: DxfLayers.text,
    );

    // The third view, in the space under the elevation: where the spacing
    // changes. Drawn once, on the beam that governs its size.
    final hasTwoZones = (d.design.stirrupMaxSpacingMm - d.design.stirrupSpacingMm).abs() > 0.5;
    if (i == 0 && hasTwoZones) {
      final btMm = math.min(spanMm, 2 * d.design.depthMm);
      supportZoneDetail(
        doc,
        sheet: sheet,
        atX: cx,
        atY: cy - labelH * 12,
        widthMm: d.design.widthMm,
        depthMm: d.design.depthMm,
        sSupMm: d.design.stirrupSpacingMm,
        sMaxMm: d.design.stirrupMaxSpacingMm,
        btMm: btMm,
        barMm: d.design.stirrupBarMm,
        label: '${d.name}   SUPPORT ZONE 1:20   '
            'LINKS @ ${d.design.stirrupSpacingMm.round()} over '
            '${btMm.round()}, @ ${d.design.stirrupMaxSpacingMm.round()} beyond',
      );
    }
  }

  return doc;
}

/// S-03: the footing details. One plan and section per distinct footing size,
/// from the footing module's own drawing at 1:1 and scaled onto the sheet, with
/// every footing's bars in the sheet's schedule.
DxfDocument footingDetailsSheet({
  required BuildingModel model,
  required FootingsDesign footings,
  required String projectName,
  required String levelNote,
  required String coverNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
  int page = 0,
  int perPage = 2,
}) {
  // The sizes first: this sheet carries two of them, and its schedule is the
  // rows of the footings drawn on it. A schedule that lists every footing in
  // the building under the words ON THIS SHEET is a number the man who adds two
  // sheets together counts twice.
  final distinct = <String, FootingResult>{};
  for (final f in footings.results) {
    final key =
        '${(f.sizeBM * 1000).round()}x${(f.sizeLM * 1000).round()}x${f.thicknessMm.round()}';
    final held = distinct[key];
    if (held == null || f.puKN > held.puKN) distinct[key] = f;
  }
  // Two details to a sheet on A2, one on A3: the drawing is laid out at a
  // fixed size and scaled onto the sheet, so on the smaller paper two of them
  // leave a cell whose own dimension text has to be grown to stay readable -
  // and grown, it lands on its own labels.
  final all = distinct.values.toList();
  final list = all.skip(page * perPage).take(perPage).toList();
  final pageKeys = {
    for (final f in list)
      '${(f.sizeBM * 1000).round()}x${(f.sizeLM * 1000).round()}x${f.thicknessMm.round()}',
  };
  bool onThisPage(FootingResult f) => pageKeys.contains(
    '${(f.sizeBM * 1000).round()}x${(f.sizeLM * 1000).round()}x${f.thicknessMm.round()}',
  );

  final rows = <BarRow>[];
  for (final f in footings.results.where(onThisPage)) {
    rows.add(
      BarRow(
        mark: '${f.code} MAIN',
        diaMm: footings.config.footingBarMm,
        count: f.barsB,
        spacingMm: f.spacingB,
        lengthMm: f.barLengthB * 1000,
        purpose: 'bottom, B direction',
      ),
    );
    rows.add(
      BarRow(
        mark: '${f.code} DIST',
        diaMm: footings.config.footingBarMm,
        count: f.barsL,
        spacingMm: f.spacingL,
        lengthMm: f.barLengthL * 1000,
        purpose: 'bottom, L direction',
      ),
    );
  }

  final sheet = ShopSheet(
    projectName: projectName,
    number: page == 0 ? 'S-03' : 'S-03${String.fromCharCode(96 + page)}',
    title: page == 0 ? 'FOUNDATION DETAILS' : 'FOUNDATION DETAILS (CONT.)',
    scale: 100,
    // The plan of each footing and its section are drawn at different scales,
    // and each one prints its own beside it.
    viewsHaveOwnScales: true,
    revision: revision,
    date: date,
    isDemo: isDemo,
    notesWmm: 120.0,
  );
  final doc = sheet.build(
    bars: BarRow.merged(rows),
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'One plan and section per distinct size: footings of the same size share '
          'a drawing, and the schedule lists every footing by its own mark.',
      'The level is the underside of the footing; the lean concrete is below it.',
      'The bars are bottom only: no top steel for gravity (6-7-2-2-6). Seismic '
          'uplift is not checked (6-7-5-1-3), and a column that can go into '
          'tension needs a top mat.',
    ],
    notesAr: [
      'مخطط ومقطع واحد لكل مقاس مختلف: القواعد التي لها نفس المقاس تشترك في الرسم، والجدول يسرد كل قاعدة بعلامتها.',
      'المنسوب هو وش القاعدة السفلي، والخرسانة العادية تحته.',
      'الحديد سفلي فقط: لا يوجد حديد علوي للأحمال الرأسية (6-7-2-2-6). رفع الزلزال لم يُتحقق منه (6-7-5-1-3)، وقد يدخل العمود في شد يحتاج شبكة علوية.',
    ],
  );

  final area = sheet.drawnArea;
  final perRow = math.min(2, list.length);
  final cellW = (area.x1 - area.x0) / perRow;
  final cellH =
      (area.y1 - area.y0 - sheet.textMm * 10) / (list.length / perRow).ceil();

  for (var i = 0; i < list.length; i++) {
    final f = list[i];
    final drawing = FootingDxf(
      footing: f,
      config: footings.config,
      projectName: projectName,
      date: date,
      isDemo: isDemo,
      // The sheet has a title block and writes the labels itself at its own
      // size; a drawing that brings both brings a second title block and a
      // label block whose lines are a third of the size a site copy needs.
      titleStrip: false,
      labelBlock: false,
    ).build();
    // The same treatment as every other sheet: the smallest word the footing
    // drawing carries is measured, and the drawing is re-sized so that word
    // prints at the sheet's 2.5 mm.
    // 0.86 of the cell, not 0.92: the plan's width dimension is written to the
    // left of the plan, and at 0.92 its own box reached past the sheet's margin
    // once the text was grown to 2.5 mm.
    for (var pass = 0; pass < 4; pass++) {
      final ex = drawing.extent;
      // The fit the drawing will actually land at: snapped to a standard scale
      // here as well as below, because the words are sized to it. Sized to the
      // raw fit and then placed at a smaller standard one, the smallest word
      // printed at 245 units - under the 2.5 mm the sheet promises.
      final f = standardFit(
        math.min(
          0.86 * cellW / (ex.maxX - ex.minX),
          0.86 * cellH / (ex.maxY - ex.minY),
        ),
        sheet.scale.toDouble(),
      );
      final s = drawing.smallestText;
      if (f <= 0 || s <= 0) break;
      // A hair over the floor: 2.5 mm exactly rounds to a number that is
      // still under it once the file is written and read back.
      final k = sheet.smallMm * 1.004 / (s * f);
      if ((k - 1).abs() < 0.004) break;
      drawing.scaleText(k);
    }
    final e = drawing.extent;
    final w = e.maxX - e.minX, h = e.maxY - e.minY;
    // A standard scale, the largest the detail fits at: a footing printed at
    // 1:33 is a footing nobody can measure off.
    final fit = standardFit(
      math.min(0.86 * cellW / w, 0.86 * cellH / h),
      sheet.scale.toDouble(),
    );
    final col = i % perRow;
    final row = i ~/ perRow;
    final cx = area.x0 + col * cellW + (cellW - w * fit) / 2;
    final cy = area.y1 - (row + 1) * cellH + (cellH - h * fit) / 2;
    doc.addDrawing(
      drawing,
      dx: cx - e.minX * fit,
      dy: cy - e.minY * fit,
      scale: fit,
    );
    doc.text(
      '${(f.sizeBM * 1000).toStringAsFixed(0)} x '
      '${(f.sizeLM * 1000).toStringAsFixed(0)} x ${f.thicknessMm.toStringAsFixed(0)}'
      // One scale covers both views of this detail, and it says so: the plan
      // and the section are one drawing at one scale, so the label names both
      // rather than leaving the section without a scale of its own.
      '   ${f.code}   PLAN AND SECTION   SCALE 1:${(100 / fit).round()}',
      x: cx,
      // Clear of the column dimension above the plan: the dimension's own text
      // box rises a full text height over its anchor, and a heading set 1.4 mm
      // above the drawing landed inside it.
      y: cy + h * fit + sheet.smallMm * 3.6,
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
    );
    // The footing's own numbers, written by the sheet at the sheet's size: the
    // call, the cover and the dowels are what a fixer builds from.
    var labelY = cy - sheet.smallMm * 1.6;
    for (final line in [
      'Bars B: ${f.barsB} Ø${footings.config.footingBarMm.round()} '
          '@ ${f.spacingB.round()}',
      'Bars L: ${f.barsL} Ø${footings.config.footingBarMm.round()} '
          '@ ${f.spacingL.round()}',
      'Cover ${footings.config.coverMm.round()}   d = ${f.dActualMm.round()}',
      'Dowels: ${f.dowelCount}',
    ]) {
      doc.text(
        line,
        x: cx,
        y: labelY,
        heightMm: sheet.smallMm,
        layer: DxfLayers.text,
      );
      labelY -= sheet.smallMm * 1.6;
    }
  }
  return doc;
}

/// S-05 for one storey. A column is built storey by storey: the section and the
/// steel change with the storey, the bars lap above each floor, and the men on
/// site work one floor at a time. So the sheet is one storey - its elevation at
/// the storey's own height, its section, its bars, and the lap zone at its head.
/// Whether a storey has any column group to draw. A floor whose group is not
/// in the design produces no sheet at all, rather than a page with a title
/// block, a schedule and an empty drawing area.
bool columnStoreyHasDetails(
  ColumnsDesign columns,
  int storey,
  int floorsPerGroup,
) {
  final perGroup = floorsPerGroup <= 0 ? 1 : floorsPerGroup;
  final band = 'G${((storey - 1) ~/ perGroup) + 1}';
  return columns.groups.any((g) => g.code.endsWith('-$band'));
}

DxfDocument columnStoreySheet({
  String sheetNumber = 'S-05',
  required BuildingModel model,
  required ColumnsDesign columns,
  required ColumnsConfig config,
  required String projectName,
  required String levelNote,
  required String coverNote,
  required int storey,
  required String storeyNote,
  double fcu = 30,
  double fy = 400,

  /// Whether the bars are bent-hooked, which laps 0.75 of the table's length.
  /// Null prints both lengths: the sheet does not choose for the project.
  bool? bentHooks,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
  int page = 0,
}) {
  // The engine designs in groups of floors (three by default): the section and
  // the bars are the same across the group, so the sheet for a floor draws the
  // bars of the group that floor falls in, and says which floors that group
  // covers. It never claims the floor was designed on its own.
  final perGroup = config.floorsPerGroup <= 0 ? 1 : config.floorsPerGroup;
  final groupIndex = ((storey - 1) ~/ perGroup) + 1;
  final band = 'G$groupIndex';
  final firstFloor = (groupIndex - 1) * perGroup + 1;
  final lastFloor = firstFloor + perGroup - 1;
  final groups = columns.groups
      .where((g) => g.code.endsWith('-$band'))
      .toList();
  // The storey's own height, not the building's average: a 3.50 m ground
  // storey under 3.00 m floors is 15.5 m over five, and an average of 3.10 m
  // cuts the ground floor's bars 400 mm short and overruns the others.
  final storeyHeightM = model.heightsM[storey - 1];
  final lowLevel = model.levelOf(storey - 1);
  final highLevel = model.levelOf(storey);

  final rows = <BarRow>[];
  for (final g in groups) {
    final height = storeyHeightM * 1000;
    rows.add(
      BarRow(
        mark: '${g.code} MAIN',
        diaMm: g.barDiaMm,
        count: g.barCount,
        spacingMm: 0,
        lengthMm: height,
        purpose: 'main bars, this storey',
      ),
    );
    final endZone = g.confineLengthMm;
    final endCount = (endZone / g.stirrupEndMm).ceil() * 2;
    final midCount = endZone <= 0
        ? 0
        : ((height - 2 * endZone) / g.stirrupMidMm).ceil();
    rows.add(
      BarRow(
        mark: '${g.code} LINKS',
        diaMm: g.stirrupDiaMm,
        count: endCount + midCount,
        spacingMm: g.stirrupMidMm,
        lengthMm: 2 * (g.bMm + g.hMm) + 2 * 10 * g.stirrupDiaMm,
        purpose: 'links, this storey',
        // A link is a closed stirrup, and the sheet draws the shape it is bent
        // to: without this the storey sheets drew their links as a straight
        // bar, and the bender had no legs to set his stops at.
        shape: BarShape.stirrup,
        legsMm: [g.bMm, g.hMm],
        hookMm: 10 * g.stirrupDiaMm,
      ),
    );
  }

  final sheet = ShopSheet(
    projectName: projectName,
    number: sheetNumber,
    title:
        'COLUMNS - FLOOR $storey '
        '(levels ${lowLevel.toStringAsFixed(2)} to '
        '${highLevel.toStringAsFixed(2)})',
    scale: 100,
    // The elevation and the section are each dimensioned at their own scale.
    viewsHaveOwnScales: true,
    // The sheet follows the set's paper. It carries an elevation and a section
    // for every column group on the floor, so if a project prints the set on A3
    // this is the sheet that needs the closest look: its details are the ones
    // that lose legibility first, and the sheet guard measures the printed text
    // on whichever paper the set was built at.
    revision: revision,
    date: date,
    isDemo: isDemo,
    notesWmm: 120.0,
  );
  final doc = sheet.build(
    bars: BarRow.merged(rows),
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'These bars are designed as group $band, which covers floors '
          '$firstFloor to $lastFloor: this floor is not a design of its own, and '
          'the floors in the group share the same bars.',
      'This sheet is floor $storey only ($storeyNote).',
      'Bars lap above the floor level in the lap zone at the head of the column.',
      _lapNote(
        fcu,
        fy,
        groups.isEmpty ? 16 : groups.first.barDiaMm,
        bentHooks: bentHooks,
      ),
      'The links are at the tight spacing over Lc at both ends of the storey and '
          'at the wide spacing between.',
      'l_conf is the confine zone: the greater of the column\'s b, its h, a '
          'sixth of the clear height and the project\'s confine length, taken as '
          '450 mm on this project.',
      'What the code does govern inside that zone is the tie spacing: s0 is held '
          'at or below 150 mm there.',
      'l_conf is not L_c, the clear span of a beam in Eq 6-x, and it is not the '
          'lap length: the lap is Ld, above.',
    ],
    notesAr: [
      'الحديد مصمَّم كمجموعة $band، تغطي الأدوار $firstFloor إلى $lastFloor: هذا الدور ليس تصميمًا منفصلًا، والأدوار في المجموعة تشترك في نفس الحديد.',
      'هذه اللوحة للدور $storey فقط ($storeyNote).',
      'الحديد يتلاقى أعلى منسوب الدور في منطقة التراكب عند رأس العمود.',
      _lapNoteAr(
        fcu,
        fy,
        groups.isEmpty ? 16 : groups.first.barDiaMm,
        bentHooks: bentHooks,
      ),
      'الكانات بمسافة ضيقة على Lc في طرفي الدور، وبالمسافة الواسعة بينهما.',
      'l_conf هي منطقة التحنيط: الأكبر من b العمود، أو h، أو سُدس الارتفاع الصافي، أو طول التحنيط المعتمد في المشروع، وهو 450 مم في هذا المشروع.',
      'الذي يحكمه الكود داخل هذه المنطقة هو مسافة الكانة: s0 مثبَّتة على 150 مم أو أقل هناك.',
      'l_conf ليست L_c، البحر الصافي للكمرة في معادلة 6-x، وليست طول التراكب: التراكب هو Ld، أعلاه.',
    ],
  );

  // One detail per distinct section in this storey, four to a sheet: two rows
  // of two. Two to a sheet dropped the widest section of the band - on this
  // building 500x500 - because a page was built for every floor but no
  // continuation page was, so C5 and C8 were scheduled and never drawn.
  final distinct = <String, ColumnGroupResult>{};
  for (final g in groups) {
    distinct.putIfAbsent('${g.bMm.round()}x${g.hMm.round()}', () => g);
  }
  const perSheet = 4;
  final all = distinct.values.toList();
  final list = all.skip(page * perSheet).take(perSheet).toList();
  final area = sheet.drawnArea;
  // A page with no detail on it is not a page, and nothing below can be
  // computed for one: the cells divide by the row count and the captions divide
  // by a fit that an empty drawing does not have.
  if (list.isEmpty) return doc;
  // A page with no detail on it is not a page: the caller asks
  // columnStoreyPageHasDetails() before it builds one, and this guard is the
  // second line - a division by an empty list is how the guard test fell over
  // three times, and a number is cheaper than a crash.
  final perRow = list.isEmpty ? 1 : math.min(2, list.length);
  final cellW = (area.x1 - area.x0) / perRow;
  final cellRows = list.isEmpty ? 1 : (list.length / perRow).ceil();
  final cellH = (area.y1 - area.y0 - sheet.textMm * 12) / cellRows;

  // The elevation and the section are two drawings: one cell each, its own
  // title, its own scale, its own fit. Carried as one drawing they were read as
  // one figure, and the callouts of the one sat on the bars of the other.
  DxfDocument viewOf(ColumnGroupResult g, ColumnPart part, double textScale) =>
      ColumnDxf(
        drawing: ColumnDrawing.fromRow(
          g: g,
          c: config,
          scheduleRow: columnScheduleRow(g, config),
        ),
        group: g,
        projectName: projectName,
        date: date,
        isDemo: isDemo,
        heightMmOverride: storeyHeightM * 1000,
        titleStrip: false,
        labelBlock: false,
        textScale: textScale,
        part: part,
        barCallouts: false,
      ).build();

  ({DxfDocument doc, double fit, double printedMm, double w, double h}) settle(
    ColumnGroupResult g,
    ColumnPart part,
    double cellWi,
    double cellHi,
  ) {
    double fitOf(DxfDocument d) {
      final ex = d.extent;
      // Snapped to a standard scale: the largest the drawing fits at. The raw
      // fit printed 1:26, and a detail at 1:26 is one nobody can measure off.
      return standardFit(
        math.min(
          0.98 * cellWi / (ex.maxX - ex.minX),
          0.96 * cellHi / (ex.maxY - ex.minY),
        ),
        sheet.scale.toDouble(),
      );
    }

    // The words are sized from the scale the drawing is placed at, not from a
    // loop that chases the smallest or the largest one: the column drawing
    // prints its own words at 140 units, so the scale that prints them at the
    // sheet's size is sheet.smallMm / (140 * fit). fit moves as the words grow,
    // so it settles in two or three passes and every word on the drawing moves
    // together - the numbers stay the size of the geometry they measure.
    const baseText = 140.0;
    var wordScale = 1.0;
    var d = viewOf(g, part, wordScale);
    var fit = fitOf(d);
    for (var pass = 0; pass < 4; pass++) {
      // The scale-based size puts the drawing's nominal 140-unit words at the
    // sheet's size. A drawing with a smaller word than that still has to hold
    // the floor, so it is corrected once against its own smallest word.
    var printed = baseText * wordScale * fit;
    if (d.smallestText > 0 && d.smallestText * fit < sheet.smallMm) {
      wordScale *= sheet.smallMm / (d.smallestText * fit);
      d = viewOf(g, part, wordScale);
      fit = fitOf(d);
      printed = d.smallestText * fit;
    }
      if (printed <= 0 || (printed - sheet.smallMm).abs() < 1) break;
      wordScale *= sheet.smallMm / printed;
      d = viewOf(g, part, wordScale);
      fit = fitOf(d);
    }
    // The loop stops within a unit of the sheet's size, and a unit is a
    // hundredth of a millimetre: a drawing that settled a hair under 2.5 mm
    // prints text the site cannot hold, so the last word is rounded up onto the
    // floor rather than left under it.
    var lastPrinted = d.smallestText * fit;
    if (lastPrinted < sheet.smallMm) {
      wordScale *= sheet.smallMm / lastPrinted * 1.0005;
      d = viewOf(g, part, wordScale);
      fit = fitOf(d);
    }
    final printed = baseText * wordScale * fit;
    final ex = d.extent;
    return (
      doc: d,
      fit: fit,
      printedMm: printed,
      w: ex.maxX - ex.minX,
      h: ex.maxY - ex.minY,
    );
  }

  // One warning for the sheet, not one per drawing: the same sentence repeated
  // in every cell stops being a warning.
  var warned = false;
  for (var i = 0; i < list.length; i++) {
    final g = list[i];
    final col = i % perRow;
    final row = i ~/ perRow;
    final groupX = area.x0 + col * cellW;
    final groupY = area.y1 - (row + 1) * cellH;
    final half = cellW / 2;

    for (var k = 0; k < 2; k++) {
      final part = k == 0 ? ColumnPart.elevation : ColumnPart.section;
      final name = k == 0 ? 'ELEVATION' : 'SECTION';
      // The band under the pair belongs to the sheet's own notes: the
      // drawing is fitted above it, or its bottom dimension prints through
      // the bar line the sheet writes under it.
      final s = settle(g, part, half, cellH - sheet.smallMm * 6.0);
      final ex = s.doc.extent;
      final cx = groupX + k * half + (half - s.w * s.fit) / 2;
      final cy = groupY + sheet.smallMm * 6.0 +
          (cellH - sheet.smallMm * 6.0 - s.h * s.fit) / 2;
      doc.addDrawing(
        s.doc,
        dx: cx - ex.minX * s.fit,
        dy: cy - ex.minY * s.fit,
        scale: s.fit,
      );
      // The caption of this drawing: what it is, which column it belongs to,
      // and the scale it is drawn at. Both cells carry the same mark, so the
      // pair reads as one column.
      doc.text(
        '${g.code}  ${g.bMm.toStringAsFixed(0)}x${g.hMm.toStringAsFixed(0)}  '
        '1:${(100 / s.fit).round()}',
        x: groupX + k * half,
        y: groupY + cellH - sheet.smallMm * 1.4,
        heightMm: sheet.smallMm,
        layer: DxfLayers.title,
      );
      doc.line(
        groupX + k * half,
        groupY + cellH - sheet.smallMm * 2.2,
        groupX + k * half + half * 0.94,
        groupY + cellH - sheet.smallMm * 2.2,
        layer: DxfLayers.concrete,
      );
      if (s.printedMm < sheet.smallMm && !warned) {
        warned = true;
        doc.text(
          'TEXT NOT LEGIBLE on this sheet: the smallest word prints at '
          '${s.printedMm.toStringAsFixed(0)} units, under the 250 the sheet '
          'needs',
          x: groupX,
          y: groupY + sheet.smallMm * 2.2,
          heightMm: sheet.smallMm,
          layer: DxfLayers.warn,
        );
      }
    }

    // The bar notes of the elevation, at the sheet's own size and outside the
    // drawing: inside it they were fitted with it and shrank it.
    doc.text(
      'Ø${g.barDiaMm.toStringAsFixed(0)} @ '
      '${g.stirrupEndMm.toStringAsFixed(0)} top & bottom, '
      'L_conf = ${g.confineLengthMm.toStringAsFixed(0)}   |   '
      'Ø${g.stirrupDiaMm.toStringAsFixed(0)} @ '
      '${g.stirrupMidMm.toStringAsFixed(0)} between (middle)',
      x: groupX,
      y: groupY + sheet.smallMm * 2.6,
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
    );

    // The words that belong to the column and not to one view: said once, under
    // the pair.
    final row2 = columnScheduleRow(g, config);
    final mainText = row2.length > 2 ? row2[2] : '';
    final linkText = row2.length > 3 ? row2[3] : '';
    final minSide = math.min(g.bMm, g.hMm);
    final ratio = g.bMm <= 0 || g.hMm <= 0
        ? 0.0
        : minSide / math.max(g.bMm, g.hMm);
    doc.text(
      'MAIN $mainText   LINKS $linkText',
      x: groupX,
      y: groupY + sheet.smallMm * 4.4,
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
    );
    doc.text(
      _lapZoneText(fcu, fy, g.barDiaMm, bentHooks: bentHooks),
      x: groupX,
      y: groupY + sheet.smallMm * 1.0,
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
    );
    // The section checks, under the section they are about, and short: a line
    // that runs past its cell is read in the next cell.
    doc.text(
      '${minSide.toStringAsFixed(0)} >= 300 ${minSide >= 300 ? 'OK' : 'REVIEW'}'
      '   ${ratio.toStringAsFixed(2)} >= 0.40 ${ratio >= 0.40 ? 'OK' : 'REVIEW'}',
      x: groupX + half,
      y: groupY + sheet.smallMm * 4.4,
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
    );
  }
  return doc;
}

/// The lap length as it prints: a number when Table 4-9 has been read for this
/// grade, and REVIEW when it has not.
String _lapZoneText(double fcu, double fy, double diaMm, {bool? bentHooks}) {
  final factor = lapFactor(fcu, fy);
  if (factor == null) {
    return 'LAP ZONE   Ld = not permitted (Table 4-9, fcu '
        '${fcu.toStringAsFixed(0)} / fy ${fy.toStringAsFixed(0)})';
  }
  final straight = factor * diaMm;
  final hooked = straight * bentHookFactor;
  final length = bentHooks == null
      ? '${straight.toStringAsFixed(0)} straight / ${hooked.toStringAsFixed(0)} hooked'
      : '${(bentHooks ? hooked : straight).toStringAsFixed(0)}'
            '${bentHooks ? ' hooked' : ''}';
  return 'LAP ZONE   Ld = $length mm '
      '(${factor.toStringAsFixed(0)} Ø, tension, Table 4-9)';
}

String _lapNote(double fcu, double fy, double diaMm, {bool? bentHooks}) {
  final factor = lapFactor(fcu, fy);
  if (factor == null) {
    return 'Ld: the table does not permit fcu ${fcu.toStringAsFixed(0)} with fy '
        '${fy.toStringAsFixed(0)}; no lap length is printed.';
  }
  final straight = factor * diaMm;
  final hooked = straight * bentHookFactor;
  final both = bentHooks == null
      ? '${straight.toStringAsFixed(0)} mm for a straight bar or '
            '${hooked.toStringAsFixed(0)} mm with a bent hook (x0.75)'
      : bentHooks
      ? '${hooked.toStringAsFixed(0)} mm with a bent hook (x0.75)'
      : '${straight.toStringAsFixed(0)} mm for a straight bar';
  return 'Ld = $both for Ø${diaMm.toStringAsFixed(0)} '
      '(${factor.toStringAsFixed(0)} Ø, tension, fcu '
      '${fcu.toStringAsFixed(0)}, fy ${fy.toStringAsFixed(0)}), Table 4-9.';
}

/// The lap note in Arabic, from the same call the English one makes: the
/// factor, the diameter and the two lengths are the engine's, so a sheet cannot
/// print one lap length in English and another in Arabic.
String _lapNoteAr(double fcu, double fy, double diaMm, {bool? bentHooks}) {
  final factor = lapFactor(fcu, fy);
  if (factor == null) {
    return 'Ld: الجدول لا يسمح بـ fcu ${fcu.toStringAsFixed(0)} مع fy '
        '${fy.toStringAsFixed(0)}؛ فلا يُطبع طول تراكب.';
  }
  final straight = factor * diaMm;
  final hooked = straight * bentHookFactor;
  final both = bentHooks == null
      ? '${straight.toStringAsFixed(0)} مم للسيخ المستقيم أو '
            '${hooked.toStringAsFixed(0)} مم بخطاف مكسوح (x0.75)'
      : bentHooks
      ? '${hooked.toStringAsFixed(0)} مم بخطاف مكسوح (x0.75)'
      : '${straight.toStringAsFixed(0)} مم للسيخ المستقيم';
  return 'Ld = $both لقطر ${diaMm.toStringAsFixed(0)} '
      '(${factor.toStringAsFixed(0)} Ø، شد، fcu '
      '${fcu.toStringAsFixed(0)}، fy ${fy.toStringAsFixed(0)})، جدول 4-9.';
}

/// S-08: the slab plan. Every panel at its place on the grid, with its mark, its
/// thickness and the direction its bars run, and each panel's bars in the
/// sheet's schedule. A panel the project has not set the numbers for is drawn
/// and named, and the schedule says it is not designed - it does not print a
/// design built from constants.
DxfDocument slabPlanSheet({
  required BuildingModel model,
  required SlabSettings slab,
  required String projectName,
  required String levelNote,
  required String coverNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
}) {
  final rows = <BarRow>[];
  final designed = <String, TwoWayDesign>{};
  for (final p in model.panels) {
    final d = twoWayDesignFor(model, p, slab: slab);
    if (d == null) continue;
    designed[p.id] = d;
    final bottomShort = chooseBar(d.asPosShort);
    final bottomLong = chooseBar(d.asPosLong);
    final topShort = chooseBar(d.asNegShort);
    final topLong = chooseBar(d.asNegLong);
    // A bar in the short direction runs the short way and is placed across the
    // long one: the count is the long side over the spacing.
    final acrossX = ((p.x1 - p.x0) * 1000 / bottomShort.spacingMm).ceil();
    final acrossY = ((p.y1 - p.y0) * 1000 / bottomLong.spacingMm).ceil();
    rows.add(
      BarRow(
        mark: '${p.id} BOT SHORT',
        diaMm: bottomShort.diameter,
        count: acrossX,
        spacingMm: bottomShort.spacingMm,
        lengthMm: (p.y1 - p.y0) * 1000,
        purpose: 'bottom, short direction',
      ),
    );
    rows.add(
      BarRow(
        mark: '${p.id} BOT LONG',
        diaMm: bottomLong.diameter,
        count: acrossY,
        spacingMm: bottomLong.spacingMm,
        lengthMm: (p.x1 - p.x0) * 1000,
        purpose: 'bottom, long direction',
      ),
    );
    rows.add(
      BarRow(
        mark: '${p.id} TOP SHORT',
        diaMm: topShort.diameter,
        count: ((p.x1 - p.x0) * 1000 / topShort.spacingMm).ceil(),
        spacingMm: topShort.spacingMm,
        lengthMm: (p.y1 - p.y0) * 1000,
        purpose: 'top over supports, short direction',
      ),
    );
    rows.add(
      BarRow(
        mark: '${p.id} TOP LONG',
        diaMm: topLong.diameter,
        count: ((p.y1 - p.y0) * 1000 / topLong.spacingMm).ceil(),
        spacingMm: topLong.spacingMm,
        lengthMm: (p.x1 - p.x0) * 1000,
        purpose: 'top over supports, long direction',
      ),
    );
  }

  final sheet = ShopSheet(
    projectName: projectName,
    number: 'S-08',
    title: 'SLAB PLAN',
    scale: 100,
    revision: revision,
    date: date,
    isDemo: isDemo,
  );
  final doc = sheet.build(
    bars: BarRow.merged(rows),
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      slab.complete
          ? 'Every panel is designed two ways with the project\'s own numbers: '
                'fcu ${slab.fcu!.toStringAsFixed(0)}, fy ${slab.fy!.toStringAsFixed(0)}, '
                'cover ${slab.cover!.toStringAsFixed(0)} mm.'
          // Two lines, not one: the sentence ran from the notes strip into the
          // title block, and a note printed across the title block is a note
          // nobody reads.
          : 'The project has not set ${slab.missing.join(', ')}, so no panel is '
                'designed and the schedule is empty.',
      if (!slab.complete)
        'A sheet cannot print a design built from numbers nobody chose.',
      'Thickness is shown on each panel; bars are called as diameter @ spacing c/c.',
      'The long direction is marked on the panel it belongs to.',
    ],
    // The Arabic list is the English list: the same conditional first note and
    // the same second note only when the project is missing a number, so the
    // two columns stay in step note for note.
    notesAr: [
      slab.complete
          ? 'كل بلاطة مصممة بطريقتين بأرقام المشروع نفسه: '
                'fcu ${slab.fcu!.toStringAsFixed(0)}، fy ${slab.fy!.toStringAsFixed(0)}، '
                'الغطاء ${slab.cover!.toStringAsFixed(0)} مم.'
          : 'المشروع ماحددش ${slab.missing.join('، ')}، فمفيش بلاطة '
                'مصممة والجدول فاضي.',
      if (!slab.complete)
        'لوحة لا تستطيع أن تطبع تصميمًا مبنيًا على أرقام لم يخترها أحد.',
      'السُمك مرسوم على كل بلاطة؛ والحديد مكتوب قطر @ مسافة c/c.',
      'الاتجاه الطويل معلَّم على البلاطة التي تخصه.',
    ],
  );

  final g = drawGrid(doc, sheet, model);
  for (final p in model.panels) {
    final x0 = g.px(p.x0 * 1000), x1 = g.px(p.x1 * 1000);
    final y0 = g.py(p.y0 * 1000), y1 = g.py(p.y1 * 1000);
    doc.rect(x0, y0, x1 - x0, y1 - y0, layer: DxfLayers.concrete);
    final d = designed[p.id];
    doc.text(
      p.id,
      x: x0 + (x1 - x0) / 2 - sheet.smallMm,
      y: y0 + (y1 - y0) / 2,
      heightMm: sheet.smallMm * 1.2,
      layer: DxfLayers.text,
    );
    doc.text(
      d == null
          ? 't = not designed'
          : 't = ${d.thickness.toStringAsFixed(0)} mm',
      x: x0 + (x1 - x0) / 2 - sheet.smallMm * 1.6,
      y: y0 + (y1 - y0) / 2 - sheet.smallMm * 1.6,
      heightMm: sheet.smallMm,
      layer: DxfLayers.text,
    );
  }
  final scaleText = (100 / g.fit).round();
  doc.text(
    'SLAB PLAN   1:$scaleText',
    x: g.ox,
    // Under the plan, above the schedule: at the top it lands on the grid's
    // own bubbles, and a title read through a bubble is a title nobody reads.
    y: sheet.drawnArea.y0 + sheet.textMm * 0.6,
    heightMm: sheet.textMm * 1.2,
    layer: DxfLayers.title,
  );
  return doc;
}

/// S-10: the walls. Each wall in elevation with its thickness, length and
/// height, the steel each face needs as an area per metre, and the sheet's
/// schedule left empty with the reason on it: the wall engine states an area
/// per face and chooses no diameter and no spacing, so a bar call here would be
/// a bar the design never made.
DxfDocument wallsSheet({
  required List<WallDesign> walls,
  required String projectName,
  required String levelNote,
  required String coverNote,
  String revision = 'A',
  DateTime? date,
  bool isDemo = true,
}) {
  // The walls whose steel the engine resolved: a bar call chosen here, once,
  // and printed both on the wall and in the schedule, so the two cannot
  // disagree and the schedule is not a row of zeroes beside a real area.
  final calls =
      <String, ({double diaMm, double spacingMm, double providedMm2})>{};
  final rows = <BarRow>[];
  for (final w in walls) {
    final a = w.asPerFace ?? w.asMinTotalMm2;
    if (a == null || a < 100) continue;
    final call = _wallBarCall(a);
    calls[w.input.id] = call;
    final l = w.input.length ?? 4000;
    final h = w.input.height ?? 3000;
    rows.add(
      BarRow(
        mark: '${w.input.id} V',
        diaMm: call.diaMm,
        count: (2 * ((l / call.spacingMm).ceil() + 1)),
        spacingMm: call.spacingMm,
        lengthMm: h,
        purpose: 'vertical, both faces',
      ),
    );
  }

  final sheet = ShopSheet(
    projectName: projectName,
    number: 'S-10',
    title: 'WALL ELEVATIONS AND SECTIONS',
    scale: 100,
    revision: revision,
    date: date,
    isDemo: isDemo,
  );
  final doc = sheet.build(
    bars: BarRow.merged(rows),
    levelLine: levelNote,
    coverLine: coverNote,
    notes: [
      'No bar call is printed for a wall: the design gives the steel each face '
          'needs as an area per metre and no diameter and no spacing are chosen, so '
          'a call on this sheet would be a bar the design never made.',
      'The areas are on each wall below; where the area is a number, the call '
          'chosen from it is printed on the wall and carried in the schedule.',
      'The slenderness check is printed with the wall.',
    ],
    notesAr: [
      'لا يوجد نداء سيخ مطبوع لحائط: التصميم يعطي مساحة الحديد التي يحتاجها كل وجه كنسبة لكل متر، ولم يُختر قطر ولا مسافة، فأي نداء على هذه اللوحة سيكون سيخًا لم يصممه التصميم.',
      'المساحات على كل حائط أدناه؛ وعندما تكون المساحة رقمًا، يُطبع النداء المختار منها على الحائط ويُحمَّل في الجدول.',
      'فحص النحافة مطبوع مع الحائط.',
    ],
  );

  // The warning layer: the one thing on a shop drawing that is not a drawing,
  // and must not be read as one.
  doc.layer(
    DxfLayers.warn,
    kDxfWarnColor,
    lineWeightMm: 0.35,
    trueColor: kDxfWarnRgb,
  );

  final area = sheet.drawingAreaFor(rows.length, noteCount: 5);
  final list = walls.take(6).toList();
  if (list.isEmpty) {
    doc.text(
      'NO WALLS IN THE PROJECT',
      x: area.x0 + sheet.textMm * 2,
      y: (area.y0 + area.y1) / 2,
      heightMm: sheet.textMm * 2,
      layer: DxfLayers.title,
    );
    return doc;
  }

  // Nothing on this sheet prints smaller than 2.5 mm on the A3: at 1:100 that
  // is 250 mm in the sheet's own units. A number a man cannot read at arm's
  // length is a number that is not on the drawing.
  final hText = sheet.textMm;
  final hTitle = sheet.textMm * 1.6;

  // What each wall needs on the paper, in its own millimetres: the elevation,
  // a gap, and the section beside it. The call block under it sets a floor on
  // the width, so a short wall is not given a column of white to stand in.
  const sectionGapMm = 700.0;
  double contentW(WallDesign w) =>
      (w.input.length ?? 4000) + sectionGapMm + (w.input.t ?? 200);
  double contentH(WallDesign w) => w.input.height ?? 3000;

  final cols = math.min(2, list.length);
  final rowCount = (list.length / cols).ceil();
  final colGap = hText * 3;
  // The gap between two rows holds the row below's caption and the row above's
  // length dimension, with room to spare: a caption under a dimension is a
  // caption nobody reads.
  final rowGap = hText * 9;
  final cellW = (area.x1 - area.x0 - colGap * (cols - 1)) / cols;
  final cellH = (area.y1 - area.y0 - rowGap * (rowCount - 1)) / rowCount;

  // One scale for every wall on the sheet, chosen so the largest of them fits
  // its cell: two walls at two scales side by side is a comparison nobody can
  // make.
  var fit = double.infinity;
  for (final w in list) {
    final captionH = hText * 3.4;
    fit = math.min(fit, cellW / contentW(w));
    fit = math.min(fit, (cellH - captionH) / contentH(w));
  }
  // A wall drawn at 1:100 on an A3 is a strip 30 mm wide with a bar call wider
  // than itself. The sheet states the scale it is drawn at, and it is drawn big
  // enough for its own call to sit inside it.
  fit = math.min(fit, 4.0);

  for (var i = 0; i < list.length; i++) {
    final w = list[i];
    final t = w.input.t ?? 200;
    final l = w.input.length ?? 4000;
    final h = w.input.height ?? 3000;
    final col = i % cols;
    final row = i ~/ cols;
    // The cell, and the drawing centred in it: the space the drawing does not
    // use is split evenly on its two sides, not left in one lump.
    final cellX = area.x0 + col * (cellW + colGap);
    final cellY = area.y1 - (row + 1) * cellH - row * rowGap;
    final drawW = contentW(w) * fit;
    final drawH = h * fit;
    final cx = cellX + (cellW - drawW) / 2;
    final cy = cellY + (cellH - hText * 3.4 - drawH) / 2 + hText * 3.4;
    final lW = l * fit;
    final tW = t * fit;

    // The elevation: the wall seen from the face, its vertical bars at the
    // spacing the call gives, the near face solid and the far face dashed
    // because it is behind the concrete.
    doc.rect(cx, cy, lW, drawH, layer: DxfLayers.concrete);
    final call = calls[w.input.id];
    if (call != null) {
      final inset = 40 * fit;
      for (var b = 0; b * call.spacingMm <= l; b++) {
        final bx = cx + inset + b * call.spacingMm * fit;
        if (bx > cx + lW - inset * 0.5) break;
        doc.line(bx, cy + inset, bx, cy + drawH - inset, layer: DxfLayers.bars);
        doc.line(
          bx,
          cy + inset,
          bx,
          cy + drawH - inset,
          layer: DxfLayers.hidden,
          lineType: 'DASHED',
        );
      }
      // The section beside it: the wall's own thickness, with the two layers
      // of vertical bars the elevation cannot show.
      final sx = cx + lW + sectionGapMm * fit;
      doc.rect(sx, cy, tW, drawH, layer: DxfLayers.concrete);
      final r = call.diaMm / 2 * fit;
      for (final face in [0.0, 1.0]) {
        final bx = sx + (face == 0 ? inset : tW - inset);
        doc.circle(bx, cy + drawH - inset, r, layer: DxfLayers.bars);
        doc.circle(bx, cy + inset, r, layer: DxfLayers.bars);
      }
      doc.dimension(
        a: DxfPoint(sx, cy),
        b: DxfPoint(sx + tW, cy),
        axis: DxfDimAxis.x,
        lineAtMm: cy - hText * 1.4,
        layer: DxfLayers.dims,
        textHeightMm: hText,
        arrowMm: hText * 0.35,
      );
    }

    // The wall's own name and size, over it.
    doc.text(
      '${w.input.id}   ${l.toStringAsFixed(0)} x ${h.toStringAsFixed(0)} x '
      '${t.toStringAsFixed(0)}   SECTION',
      x: cx,
      y: cy + drawH + hText * 2.2,
      heightMm: hTitle,
      layer: DxfLayers.title,
    );
    doc.text(
      'As per face: ${w.asPerFace == null ? 'not computed' : '${w.asPerFace!.toStringAsFixed(0)} mm2/m'}'
      '   As min: ${w.asMinTotalMm2 == null ? 'not computed' : '${w.asMinTotalMm2!.toStringAsFixed(0)} mm2/m'}',
      x: cx,
      y: cy + drawH + hText * 0.9,
      heightMm: hText,
      layer: DxfLayers.text,
    );

    // What the sheet says where the bars would be. A wall whose steel the
    // engine could not resolve is not a wall that needs no steel: a blank wall
    // with 0 kg in the schedule reads as "no steel required", which is the
    // opposite of the truth.
    final engineArea = w.asPerFace ?? w.asMinTotalMm2;
    final unresolved = engineArea == null || engineArea < 100;
    final lines = unresolved
        ? [
            'STEEL NOT RESOLVED',
            engineArea == null
                ? 'no area per face'
                : '${engineArea.toStringAsFixed(0)} mm2/m per face',
          ]
        : [
            'Ø${call!.diaMm.toStringAsFixed(0)} @ '
                '${call.spacingMm.toStringAsFixed(0)} c/c both faces',
            '(${call.providedMm2.toStringAsFixed(0)} mm2/m provided)',
          ];
    for (var k = 0; k < lines.length; k++) {
      doc.text(
        lines[k],
        x: cx + hText * 0.4,
        y: cy - hText * (1.7 + k * 1.5),
        heightMm: hText,
        layer: unresolved ? 'WARNING' : DxfLayers.text,
      );
    }

    // The length, under everything: the one dimension the cell needs, since
    // the section carries the thickness.
    doc.dimension(
      a: DxfPoint(cx, cy),
      b: DxfPoint(cx + lW, cy),
      axis: DxfDimAxis.x,
      lineAtMm: cy - hText * 6.2,
      layer: DxfLayers.dims,
      textHeightMm: hText,
      arrowMm: hText * 0.35,
    );
  }

  doc.text(
    'WALL ELEVATIONS AND SECTIONS   1:${(100 / fit).round()}',
    x: area.x0,
    y: area.y1 - hTitle,
    heightMm: hTitle,
    layer: DxfLayers.title,
  );
  return doc;
}

/// A wall's bar call, from the area its face needs: the smallest diameter that
/// carries it at no more than 200 mm, and no tighter than 75 mm, because a wall
/// is not a column and 40 mm between bars is not a wall anyone builds. When no
/// diameter fits that window the smallest that carries the area is used, and
/// the sheet prints the spacing it gives.
({double diaMm, double spacingMm, double providedMm2}) _wallBarCall(
  double asMm2PerM,
) {
  for (final d in const [10.0, 12.0, 16.0, 20.0]) {
    final s = spacingFor(asMm2PerM, d, capMm: 200);
    if (s >= 75 && s <= 200) {
      return (diaMm: d, spacingMm: s, providedMm2: providedMm2PerM(d, s));
    }
  }
  final s = spacingFor(asMm2PerM, 16, capMm: 200);
  return (diaMm: 16.0, spacingMm: s, providedMm2: providedMm2PerM(16, s));
}
