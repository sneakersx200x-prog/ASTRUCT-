// One stair flight as a shop drawing: the flight in longitudinal section at its
// own scale, the transverse section beside it, the bars as the engine's calls,
// and the numbers the screen prints.
//
// The drawing takes its geometry from the input (going, riser, count, width,
// waist, bearing, cover) and its steel from the engine through StairBars. It
// chooses no bar and no spacing of its own: the main call is the engine's own
// spacingMm, and the other three carry the area they were worked out from, on
// the sheet, beside the call.

import 'dart:math' as math;

import '../engine/design/stair/stair_bars.dart';
import '../engine/design/stair/stair_engine.dart';
import '../report/identity.dart';
import 'dxf_document.dart';
import 'plate_paper.dart';
import 'sheet_frame.dart' show SheetLanguage;

// The layers this sheet uses, named as the slab sheet names them: the drawer
// owns the vocabulary in this folder, and a writer that needs a name takes one
// already on the shelf rather than inventing a second spelling of it. The
// weights are the printed ones the palette carries, heaviest for the concrete
// and thinnest for the dimensions, so a greyscale print keeps the order.
const String _layerOutline = 'outline';
const String _layerMainSteel = 'mainSteel';
const String _layerMesh = 'mesh';
const String _layerDims = 'dims';
const String _layerText = 'text';
const String _layerTitle = 'title';

void _addLayers(DxfDocument doc) {
  doc.layer(_layerOutline, kDxfBlack, lineWeightMm: 0.35);
  doc.layer(_layerMainSteel, kDxfMainBarColor, lineWeightMm: 0.30);
  doc.layer(_layerMesh, kDxfMeshColor, lineWeightMm: 0.18);
  doc.layer(_layerDims, kDxfBlack, lineWeightMm: 0.13);
  doc.layer(_layerText, kDxfBlack, lineWeightMm: 0.13);
  doc.layer(_layerTitle, kDxfBlack, lineWeightMm: 0.25);
}

class StairDxf {
  const StairDxf({
    required this.input,
    required this.design,
    this.mark = 'ST1',
    required this.projectName,
    this.revision = 'A',
    this.date,
    this.isDemo = true,
    this.language = SheetLanguage.english,
  });

  /// The language the sheet prints in: a parameter, and the DXF of record hands
  /// English whatever the app is set to.
  final SheetLanguage language;

  final StairInput input;
  final StairResult design;
  final String mark;
  final String projectName;
  final String revision;
  final DateTime? date;
  final bool isDemo;

  double get _g => input.goingMm;
  double get _r => input.riserMm;
  double get _run => input.goingsPerFlight * _g;
  double get _rise => input.goingsPerFlight * _r;
  double get _t => input.thicknessMm;
  double get _theta => math.atan2(_r, _g);
  double get _sin => math.sin(_theta);
  double get _cos => math.cos(_theta);

  /// The drawing. [sheet] true draws the element as its own sheet - its border
  /// and its own title block - which is what a file written on its own needs.
  /// False is the drawing as a view: geometry, bars, dimensions and the labels
  /// that go with them, and nothing of the sheet furniture, because a plate
  /// carries one title block and one border and two of each is a drawing inside
  /// a drawing.
  DxfDocument build({bool sheet = true}) {
    final doc = DxfDocument(
      title: 'Stair $mark',
      // The paper is the register's, not the writer's default.
      paperWidthMm: paperForSheet('S-10').widthMm,
      paperHeightMm: paperForSheet('S-10').heightMm,
    );
    _addLayers(doc);

    // A stair saved without a cover has no effective depth, and the drawing
    // does not invent 20 mm for it: the sheet says the section is not drawn,
    // the way the shear row says it is not calculated.
    if (input.coverMm == null) {
      doc.text(
        language.say('COVER NOT ENTERED - the section is not drawn'),
        x: 400,
        y: 400,
        heightMm: 70,
        layer: _layerText,
      );
      return doc;
    }

    _longitudinal(doc);
    final sectionX = _run + math.max(2200, input.flightWidthM * 1000 + 1200);
    _transverse(doc, x: sectionX);
    // The notes stand under section B-B, clear of it, and not under the flight.
    // Under the flight they stacked ten lines below the whole drawing and made
    // it 7503 x 6027 - an aspect of 1.24 that no paper's cell matches, so every
    // plate had one side half empty. Here the block hangs under the section and
    // the drawing is 9300 x 5450, which is the shape of a landscape sheet. The
    // gap is a real one: the block starts 1200 units below the section's own
    // outline, and a test holds the two apart.
    final labelsX = sectionX;
    final labelsEnd = _labels(doc, x: labelsX, y: -1200);
    if (sheet) {
      _title(
        doc,
        width: sectionX + input.flightWidthM * 1000 + 1400,
        at: math.min(labelsEnd, -_t * _cos - 400) - 900,
      );
      _frameContent(doc);
    }
    return doc;
  }

  /// A border around everything this drawing emitted, measured from the
  /// entities and not from the geometry.
  ///
  /// The lines are not the drawing. A label sits above the flight and a
  /// dimension sits left of the soffit, and a reader that measures only the
  /// lines cuts both off - which is what happened to this sheet's own labels
  /// before the border was here. So the writer measures every entity it
  /// emitted, text by its own width the way the guard measures it, and draws
  /// the border on that box. The border is the drawing's bounds, and it is
  /// drawn where a consumer can see it.
  void _frameContent(DxfDocument doc) {
    var l = double.infinity, b = double.infinity;
    var r = -double.infinity, t = -double.infinity;
    void add(double x0, double y0, double x1, double y1) {
      if (x0 < l) l = x0;
      if (y0 < b) b = y0;
      if (x1 > r) r = x1;
      if (y1 > t) t = y1;
    }

    for (final e in doc.entities) {
      switch (e) {
        case DxfText(:final text, :final at, :final heightMm, :final align):
          final w = text.length * heightMm * 0.7;
          final x0 = switch (align) {
            DxfAlign.centre => at.x - w / 2,
            DxfAlign.right => at.x - w,
            _ => at.x,
          };
          add(x0, at.y, x0 + w, at.y + heightMm);
        case DxfLine(:final a, :final b):
          add(a.x, a.y, b.x, b.y);
        case DxfPolyline(:final points):
          for (final p in points) {
            add(p.x, p.y, p.x, p.y);
          }
        case DxfCircle(:final centre, :final radiusMm):
          add(centre.x - radiusMm, centre.y - radiusMm,
              centre.x + radiusMm, centre.y + radiusMm);
        case DxfArc(:final centre, :final radiusMm):
          add(centre.x - radiusMm, centre.y - radiusMm,
              centre.x + radiusMm, centre.y + radiusMm);
        // A dimension's number is not an entity: it is written into the
        // dimension's own block when the file is serialised, so a walk of the
        // entity list does not see it and a border measured on that walk leaves
        // the number outside. Measured here from what the writer knows: the
        // text is the override or the measured distance, its width is the
        // guard's own 0.7 per character, and it sits beside the dimension line.
        case DxfDimension(
          :final a,
          :final b,
          :final axis,
          :final lineAtMm,
          :final textHeightMm,
          :final textOverride,
        ):
          final measured = axis == DxfDimAxis.x
              ? (b.x - a.x).abs()
              : (b.y - a.y).abs();
          final label = textOverride ?? measured.toStringAsFixed(0);
          final tw = label.length * textHeightMm * 0.7;
          final midX = (a.x + b.x) / 2;
          final midY = (a.y + b.y) / 2;
          if (axis == DxfDimAxis.y) {
            add(lineAtMm - 200 - textHeightMm, midY - tw / 2 - textHeightMm,
                lineAtMm + 200, midY + tw / 2 + textHeightMm);
          } else {
            add(midX - tw / 2 - textHeightMm, lineAtMm - 200 - textHeightMm,
                midX + tw / 2 + textHeightMm, lineAtMm + 200 + textHeightMm);
          }
        case DxfSolid(:final a, :final b, :final c, :final d):
          add(a.x, a.y, a.x, a.y);
          add(b.x, b.y, b.x, b.y);
          add(c.x, c.y, c.x, c.y);
          if (d != null) add(d.x, d.y, d.x, d.y);
      }
    }
    if (!l.isFinite || !b.isFinite || !r.isFinite || !t.isFinite) return;
    const margin = 150.0;
    doc.polyline(
      [
        DxfPoint(l - margin, b - margin),
        DxfPoint(r + margin, b - margin),
        DxfPoint(r + margin, t + margin),
        DxfPoint(l - margin, t + margin),
      ],
      layer: _layerDims,
    );
  }

  /// The flight seen from the side: the steps, the waist, the bars, the
  /// bearings and the two overall dimensions.
  void _longitudinal(DxfDocument doc) {
    final run = _run, rise = _rise;
    final nx = _sin, ny = -_cos; // the waist's normal, pointing down the slope
    final t = _t;

    // The steps, drawn as they are built: one riser then one going, repeated.
    final steps = <DxfPoint>[DxfPoint(0, 0)];
    var x = 0.0, y = 0.0;
    for (var i = 0; i < input.goingsPerFlight; i++) {
      y += _r;
      steps.add(DxfPoint(x, y));
      x += _g;
      steps.add(DxfPoint(x, y));
    }
    for (var i = 0; i < steps.length - 1; i++) {
      doc.line(
        steps[i].x,
        steps[i].y,
        steps[i + 1].x,
        steps[i + 1].y,
        layer: _layerOutline,
      );
    }

    // The waist: the soffit runs parallel to the slope, a thickness away.
    final soffitStart = DxfPoint(t * nx, t * ny);
    final soffitEnd = DxfPoint(run + t * nx, rise + t * ny);
    doc.line(
      soffitStart.x,
      soffitStart.y,
      soffitEnd.x,
      soffitEnd.y,
      layer: _layerOutline,
    );
    doc.line(0, 0, soffitStart.x, soffitStart.y, layer: _layerOutline);
    doc.line(run, rise, soffitEnd.x, soffitEnd.y, layer: _layerOutline);

    // The bearings: the length the flight sits on each end, drawn as the flat
    // it bears on rather than as a dimension over nothing.
    final bearing = input.bearingMm;
    doc.line(-bearing, 0, 0, 0, layer: _layerOutline);
    doc.line(run, rise, run + bearing, rise, layer: _layerOutline);
    doc.dimension(
      a: DxfPoint(-bearing, 0),
      b: DxfPoint(0, 0),
      axis: DxfDimAxis.x,
      lineAtMm: 320,
      layer: _layerDims,
    );
    doc.dimension(
      a: DxfPoint(run, rise),
      b: DxfPoint(run + bearing, rise),
      axis: DxfDimAxis.x,
      lineAtMm: rise + 320,
      layer: _layerDims,
    );

    // The main bars: one line, at the cover the design holds, parallel to the
    // soffit. A flight's main steel is a mat, so one line stands for the mat in
    // this view and the transverse section shows the bars in it.
    final inset = t - input.coverMm! - input.barMm / 2;
    final barStart = DxfPoint(inset * nx, inset * ny);
    final barEnd = DxfPoint(run + inset * nx, rise + inset * ny);
    doc.line(barStart.x, barStart.y, barEnd.x, barEnd.y, layer: _layerMainSteel);
    // The distribution bars run across the flight: in this view they are dots.
    for (var i = 1; i <= 4; i++) {
      final f = i / 5;
      doc.circle(
        barStart.x + (barEnd.x - barStart.x) * f,
        barStart.y + (barEnd.y - barStart.y) * f,
        input.barMm / 2 + 12,
        layer: _layerMesh,
      );
    }

    // The top mesh, where the engine asks for one: over the top of the flight,
    // at the cover from the surface.
    final top = StairBars.topMesh(input, design);
    if (top != null) {
      final topInset = input.coverMm! + 4;
      final from = 0.55;
      // The mesh sits UNDER the top surface, so it moves along the waist's
      // normal (which points down the slope), not against it: the first cut
      // drew it above the steps, outside the concrete.
      final a = DxfPoint(
        run * from + topInset * nx,
        rise * from + topInset * ny,
      );
      final b = DxfPoint(run + topInset * nx, rise + topInset * ny);
      doc.line(a.x, a.y, b.x, b.y, layer: _layerMainSteel);
      doc.text(
        language.say('TOP MESH {0}', [top.call]),
        x: run * from,
        y: rise * from + 760,
        heightMm: 70,
        layer: _layerText,
      );
    }

    doc.text(
      language.say('SECTION A-A'),
      x: 0,
      y: rise + 700,
      heightMm: 120,
      layer: _layerText,
    );
    // Above the flight, not on it: at 0.34 of the run the steps climb through
    // the point this label used to sit at, and a label the geometry crosses is
    // a label nobody reads. It goes in the band between the top of the flight
    // and the SECTION A-A title.
    doc.text(
      language.say('THETA {0} deg', [design.thetaDeg.toStringAsFixed(2)]),
      x: run * 0.34,
      y: rise + 420,
      heightMm: 75,
      layer: _layerText,
    );

    // The waist, as a note with a leader to the soffit: a thickness measured
    // perpendicular to the slope is not a dimension a reader can take off the
    // page without measuring the angle first.
    // The leader is short and the label sits at its end: a leader that runs a
    // metre and a half down the sheet puts the label on the drawing's own edge,
    // where a reader reads it as the edge's note and not as the waist's.
    final mid = 0.5;
    final onSoffit = DxfPoint(run * mid + t * nx, rise * mid + t * ny);
    final shoulder = DxfPoint(onSoffit.x - 120, onSoffit.y - 620);
    doc.line(
      onSoffit.x,
      onSoffit.y,
      shoulder.x,
      shoulder.y,
      layer: _layerDims,
    );
    doc.text(
      language.say('WAIST t = {0}', [_whole(t)]),
      x: shoulder.x,
      y: shoulder.y - 60,
      heightMm: 75,
      layer: _layerText,
      align: DxfAlign.centre,
    );

    // The run and the rise: the two numbers a man sets out from.
    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(run, 0),
      axis: DxfDimAxis.x,
      lineAtMm: -_t * _cos - 900,
      layer: _layerDims,
    );
    // The overall rise, and it sits close to the flight on purpose: at
    // -bearing - 700 its number fell 53 mm outside everything else this sheet
    // draws, so the one dimension a man cannot build without was the one a
    // reader measuring the drawing cut off. It is moved in until its own number
    // is inside the drawing, and the border below is measured with it in.
    // The rise is measured at the flight's start, but the top of the rise is the
    // flight's top nosing, a whole run away at (run, rise). Without the level
    // line the dimension's own extension line stops in the air and the corner
    // reads as broken - which is how it was read on the first plate.
    doc.line(-bearing - 250, rise, run, rise, layer: _layerDims);
    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(0, rise),
      axis: DxfDimAxis.y,
      lineAtMm: -bearing - 250,
      layer: _layerDims,
    );
  }

  /// The flight cut across its width: the slab, the main bars as dots at their
  /// spacing, and the distribution bar as the line that runs along the flight.
  void _transverse(DxfDocument doc, {required double x}) {
    final w = input.flightWidthM * 1000;
    final t = _t;
    doc.text(
      language.say('SECTION B-B'),
      x: x,
      y: t + 520,
      heightMm: 120,
      layer: _layerText,
    );
    doc.rect(x, 0, w, t, layer: _layerOutline);

    final main = StairBars.main(input, design);
    for (
      var at = input.coverMm! + input.barMm / 2;
      at <= w - input.coverMm!;
      at += main.spacingMm
    ) {
      doc.circle(
        x + at,
        input.coverMm! + input.barMm / 2,
        input.barMm / 2,
        layer: _layerMainSteel,
      );
    }
    // The distribution bar sits above the main steel, at its own cover.
    final distAt = t - input.coverMm! - 4;
    doc.line(
      x + input.coverMm!,
      distAt,
      x + w - input.coverMm!,
      distAt,
      layer: _layerMesh,
    );

    doc.dimension(
      a: DxfPoint(x, 0),
      b: DxfPoint(x + w, 0),
      axis: DxfDimAxis.x,
      lineAtMm: -420,
      layer: _layerDims,
    );
    doc.dimension(
      a: DxfPoint(x, 0),
      b: DxfPoint(x, t),
      axis: DxfDimAxis.y,
      lineAtMm: x - 320,
      layer: _layerDims,
    );
  }

  /// The numbers, in the same order and the same rounding the stair screen
  /// prints them, so a man reading the sheet and a man reading the screen see
  /// one design rather than two.
  double _labels(DxfDocument doc, {required double x, required double y}) {
    var at = y;
    // The rows are collected and drawn at the end, because an Arabic block is
    // flush right: an RTL line's first word sits at the right end of its box,
    // so a block anchored on its left edge reads ragged on the side the eye
    // starts from. English keeps its left edge; Arabic is anchored on the right
    // edge of the block, which is the same x plus the block's own width.
    final rows = <(String, double)>[];
    void row(String s, {double size = 90}) {
      rows.add((s, size));
      at -= size * 1.8;
    }

    row(
      language.say('{0}   FLIGHT {1} x {2}   WAIST {3}   WIDTH {4}', [
        mark,
        _whole(_run),
        _whole(_rise),
        _whole(_t),
        _whole(input.flightWidthM * 1000),
      ]),
      size: 150,
    );
    row(
      language.say(
        'THETA {0} deg   RISE {1}   RUN {2}   GOING {3}   RISER {4}',
        [
          design.thetaDeg.toStringAsFixed(2),
          _whole(_rise),
          _whole(_run),
          _whole(_g),
          _whole(_r),
        ],
      ),
    );

    final main = StairBars.main(input, design);
    final dist = StairBars.distribution(input, design);
    final top = StairBars.topMesh(input, design);
    final over = StairBars.overSupports(input, design);
    row(language.say('MAIN: {0}', [main.withArea]));
    row(language.say('DIST: {0}', [dist.withArea]));
    row(
      top == null
          ? language.say('TOP MESH: none (waist {0} <= 160)', [_whole(_t)])
          : language.say('TOP MESH: {0}', [top.withArea]),
    );
    if (over != null) {
      row(language.say('{0}: {1}', [language.say(over.what), over.withArea]));
    }

    row(
      'Lc = ${design.clearSpanM.toStringAsFixed(3)} m   '
      'L = ${design.spanM.toStringAsFixed(3)} m   '
      'd = ${_whole(design.effectiveDepthMm)} mm',
    );
    row(
      'tmin = ${_whole(design.minThicknessMm)} mm   '
      'wu = ${design.factoredKnm2.toStringAsFixed(3)} kN/m2   '
      'M = ${design.momentKnmPerM.toStringAsFixed(3)} kN.m/m',
    );
    row(
      'As = ${_whole(design.asProvided)} mm2/m   '
      'As req = ${_whole(design.asRequired)}   '
      'As min = ${_whole(design.asMinPerMetreMm2)}',
    );
    row(
      language.say('Required: DIST {0} mm2/m, over supports {1} mm2/m', [
        _whole(design.distribution),
        _whole(design.bottomAtSupports),
      ]),
      size: 80,
    );
    row(
      // One literal: the dictionary holds the sentence, and a sentence cut in
      // two at the line break is two half-sentences no dictionary answers.
      language.say('The 2025 print has no design clause for stairs: the flight '
          'is a one-way solid slab'),
      size: 65,
    );
    row(language.say('under 6-2-1-1-1, 6-2-1-2 and 6-2-1-3.'), size: 65);

    final arabic = language == SheetLanguage.arabic;
    final width = rows.fold<double>(
      0,
      (w, r) => math.max(w, r.$1.length * r.$2 * 0.7),
    );
    var pen = y;
    for (final (text, size) in rows) {
      doc.text(
        text,
        x: arabic ? x + width : x,
        y: pen,
        heightMm: size,
        layer: _layerText,
        align: arabic ? DxfAlign.right : DxfAlign.left,
      );
      pen -= size * 1.8;
    }
    return at;
  }

  void _title(DxfDocument doc, {required double width, required double at}) {
    final y = at;
    doc.line(0, y, width, y, layer: _layerTitle);
    doc.text(
      language.say('STAIR {0}   SECTIONS   (mm)', [mark]),
      x: 0,
      y: y - 300,
      heightMm: 150,
      layer: _layerTitle,
    );
    doc.text(
      language.say('Project: {0}', [projectName]),
      x: 0,
      y: y - 480,
      heightMm: 90,
      layer: _layerTitle,
    );
    final d = date;
    final stamp = d == null
        ? ''
        : '${d.year}-${d.month.toString().padLeft(2, '0')}-'
              '${d.day.toString().padLeft(2, '0')}';
    doc.text(
      language.say('Rev {0}   {1}', [revision, stamp]),
      x: 0,
      y: y - 620,
      heightMm: 75,
      layer: _layerTitle,
    );
    doc.text(
      'ECP 203-2025   $kAppName',
      x: 0,
      y: y - 740,
      heightMm: 75,
      layer: _layerTitle,
    );
  }
}

String _whole(double v) => v.toStringAsFixed(0);
