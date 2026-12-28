// One pile cap as a shop drawing: the plan and the section, in millimetres,
// from the cap the engine designed.
//
// The plan is the setting-out sheet: the cap outline, every pile at the position
// the input gives it, the column on top, and the bar mat. The section is the
// same cap cut through its length: the thickness, the column, the piles under
// it, and the depth the bars sit at.
//
// Every position is the design's: pileX and pileY are the fractions the input
// holds multiplied by the cap's own size, so a pile is drawn where the design
// put it, not where a regular spacing would put it.

import '../engine/design/foundation/pile_cap_engine.dart';
import '../engine/design/seismic/seismic_note_text.dart';
import '../report/identity.dart';
import 'dart:math' as math;

import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;

// The layers this drawing uses, named as the other writers in this folder name
// them: the drawer owns the vocabulary and will unify it, so a writer takes the
// names already on the shelf. The weights keep the printed order - concrete
// heaviest, steel one class under it, dimensions thinnest.
const String _layerOutline = 'outline';
const String _layerMainSteel = 'mainSteel';
const String _layerMesh = 'mesh';
const String _layerDims = kDimsLayer;
const String _layerText = 'text';
const String _layerTitle = 'title';

/// The pile under the cap, in the plan: drawn broken, because it is below the
/// mat and a solid circle over the steel says it is above it.
const String _layerPile = 'pile';

void _addLayers(DxfDocument doc) {
  doc.layer(_layerOutline, kDxfBlack, lineWeightMm: 0.35);
  doc.layer(_layerMainSteel, kDxfMainBarColor, lineWeightMm: 0.30);
  doc.layer(_layerMesh, kDxfMeshColor, lineWeightMm: 0.18);
  doc.layer(_layerDims, kDxfBlack, lineWeightMm: 0.13);
  doc.layer(_layerText, kDxfBlack, lineWeightMm: 0.13);
  doc.layer(_layerTitle, kDxfBlack, lineWeightMm: 0.25);
}

class PileCapDxf {
  const PileCapDxf({
    required this.design,
    required this.name,
    required this.projectName,
    this.revision = 'A',
    this.date,
    this.isDemo = true,
    this.plotDenominator = 50,
    this.language = SheetLanguage.english,
  });

  /// The language the sheet prints in: a parameter, as on every other writer.
  final SheetLanguage language;

  /// The scale the sheet is plotted at, as the denominator: 50 for 1:50. It
  /// decides one thing - whether the bars are drawn one by one or every k-th,
  /// because a mat whose pitch prints under 3 mm is a filled area, not a
  /// drawing.
  final double plotDenominator;

  final PileCapDesign design;

  /// The cap's mark on the sheet, which the design itself does not carry.
  final String name;

  final String projectName;
  final String revision;
  final DateTime? date;
  final bool isDemo;

  /// [sheet] false is the drawing as a view: no border and no title block of
  /// its own, for a plate that draws those once.
  DxfDocument build({bool sheet = true}) {
    final doc = DxfDocument(title: 'Pile cap $name');
    _addLayers(doc);

    final l = design.i.lengthMm;
    final w = design.i.widthMm;

    // The mat, laid out once: the plan draws it and the call line prints it, so
    // the two cannot disagree about how many bars there are.
    final across = _mat(
      extentMm: w,
      coverMm: design.i.coverMm,
      diaMm: design.i.bottomBarMm,
      count: design.barsY,
      plotDenominator: plotDenominator,
    );
    final along = _mat(
      extentMm: l,
      coverMm: design.i.coverMm,
      diaMm: design.i.bottomBarMm,
      count: design.barsX,
      plotDenominator: plotDenominator,
    );

    _plan(doc, l: l, w: w, across: across, along: along);
    final sectionX = l + 1400;
    // The column stands beside the plan, centred on the plan's own axis. Hung
    // from the plan's foot it was shorter than the square plan by the depth of
    // its call lines, so the band under the plan the width of the sheet stayed
    // white and the plate read half empty while the cell it was measured in was
    // 91% full. The shift is measured on a probe of the column alone, because
    // the column's height is not a constant: its call lines and its title grow
    // with what the design has to say.
    final columnY = _columnShift(sectionX: sectionX, l: l, w: w, along: along);
    _section(doc, x: sectionX, y: columnY, l: l);
    // The title follows the notes instead of standing at a fixed -2600: the
    // seismic sentence grew a line, and the title rule crossed its last line.
    final labelsEnd =
        _labels(doc, x: sectionX, y: columnY, l: l, w: w, along: along);
    if (sheet) {
      _title(doc, width: sectionX + l + 900, at: labelsEnd - 500);
      _frameContent(doc);
    }

    return doc;
  }

  /// A border around everything this drawing emitted, measured from the
  /// entities and not from the geometry.
  ///
  /// The lines are not the drawing: the notes sit under the section and the
  /// titles sit above and left of it, so a reader that measures the geometry
  /// alone cuts the words off. The walk takes every entity, text by its own
  /// width the way the guard measures it, and the dimensions too - a
  /// dimension's number is written into its own block when the file is
  /// serialised, so it is not an entity and a walk over the entity list alone
  /// leaves it outside.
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
        case DxfDimension(
          :final a,
          :final b,
          :final axis,
          :final lineAtMm,
          :final textHeightMm,
          :final textOverride,
        ):
          final measured =
              axis == DxfDimAxis.x ? (b.x - a.x).abs() : (b.y - a.y).abs();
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

  /// How far the column of section, call lines and title moves so its centre
  /// sits on the plan's centre, in drawing units.
  ///
  /// Measured by drawing the column once into a document nobody keeps: the
  /// column's depth is what the design's words take, not a number this file can
  /// carry.
  double _columnShift({
    required double sectionX,
    required double l,
    required double w,
    required ({List<double> positions, double pitchMm, int drawnEvery}) along,
  }) {
    final probe = DxfDocument(title: 'column probe');
    _addLayers(probe);
    _section(probe, x: 0, y: 0, l: l);
    final labelsEnd = _labels(probe, x: 0, y: 0, l: l, w: w, along: along);
    _title(probe, width: sectionX + l + 900, at: labelsEnd - 500);
    final e = probe.extent;
    if (e.maxY <= e.minY) return 0;
    return (w / 2) - (e.minY + e.maxY) / 2;
  }

  void _plan(
    DxfDocument doc, {
    required double l,
    required double w,
    required ({List<double> positions, double pitchMm, int drawnEvery}) across,
    required ({List<double> positions, double pitchMm, int drawnEvery}) along,
  }) {
    final i = design.i;
    doc.text(language.say('PLAN'),
        x: 0, y: w + 340, heightMm: 120, layer: _layerText);
    doc.rect(0, 0, l, w, layer: _layerOutline);

    // The bar mat first, then the piles and the column on top of it: a pile
    // buried under forty lines of steel is a pile a fixer cannot set out.
    final cover = i.coverMm;
    for (final y in _drawn(across.positions, across.drawnEvery)) {
      doc.line(cover, y, l - cover, y, layer: _layerMainSteel);
    }
    // Both directions are the same bottom mat, so both are drawn as steel: the
    // second direction was on the mesh layer, which is the layer of a top mat,
    // and a plan that draws half its bottom mat green says the two directions
    // are two mats.
    for (final x in _drawn(along.positions, along.drawnEvery)) {
      doc.line(x, cover, x, w - cover, layer: _layerMainSteel);
    }

    // The two marks, each on a leader to the direction it names. A bar drawn
    // without a mark is a line: a fixer cannot order steel from a line.
    void mark(String text, double fromX, double fromY, double toX, double toY) {
      // The leader starts on the steel itself, and a dot marks the bar it
      // starts on: a leader that stops beside a bar names a place, not a bar.
      doc.circle(fromX, fromY, 26, layer: _layerDims);
      doc.line(fromX, fromY, toX, toY, layer: _layerDims);
      doc.line(toX, toY, toX + 120, toY, layer: _layerDims);
      doc.text(text, x: toX + 140, y: toY - 40, heightMm: 100, layer: _layerText);
    }

    // Each leader takes a bar's own end and runs out of the plan: a leader from
    // the middle of the mat crosses the whole drawing to say which way its bars
    // run, and a line across a mat is a line a man reads as steel.
    final lastAcross = across.positions.last;
    final firstAlong = along.positions.first;
    mark(
      'B1  Ø${_whole(i.bottomBarMm)} @ ${_whole(design.spacingX)}',
      l - i.coverMm,
      lastAcross,
      l + 300,
      lastAcross,
    );
    mark(
      'B2  Ø${_whole(i.bottomBarMm)} @ ${_whole(design.spacingY)}',
      firstAlong,
      w - i.coverMm,
      firstAlong,
      w + 320,
    );

    // The piles, at the positions the design holds, and broken: the pile is
    // under the mat, and a solid circle over the steel says it is above it -
    // which is the one thing a man setting the mat needs to know.
    doc.layer(_layerPile, 8, lineType: 'DASHED');
    for (var k = 0; k < design.pileX.length; k++) {
      doc.circle(
        design.pileX[k],
        design.pileY[k],
        i.pileDiameterMm / 2,
        layer: _layerPile,
        lineType: 'DASHED',
      );
    }

    // The column, on its own centre.
    doc.rect(
      design.colX - i.columnXMm / 2,
      design.colY - i.columnYMm / 2,
      i.columnXMm,
      i.columnYMm,
      layer: _layerOutline,
    );

    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(l, 0),
      axis: DxfDimAxis.x,
      lineAtMm: -_dimGap - 620,
      arrowMm: _arrowMm,
      layer: _layerDims,
    );
    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(0, w),
      axis: DxfDimAxis.y,
      lineAtMm: -_dimGap - 620,
      arrowMm: _arrowMm,
      layer: _layerDims,
    );

    // The chain under the overall size: the cover to the first pile, pile to
    // pile, and the last pile to the far edge. An overall size alone says how
    // big the cap is and nothing about where the piles stand in it, and the
    // piles are the member the cap exists for. Every number here is a position
    // the design already holds, so the chain cannot disagree with the drawing.
    final xs = <double>{0, ...design.pileX, l}.toList()..sort();
    for (var k = 0; k + 1 < xs.length; k++) {
      doc.dimension(
        a: DxfPoint(xs[k], 0),
        b: DxfPoint(xs[k + 1], 0),
        axis: DxfDimAxis.x,
        lineAtMm: -_dimGap,
        arrowMm: _arrowMm,
        layer: _layerDims,
      );
    }
    final ys = <double>{0, ...design.pileY, w}.toList()..sort();
    for (var k = 0; k + 1 < ys.length; k++) {
      doc.dimension(
        a: DxfPoint(0, ys[k]),
        b: DxfPoint(0, ys[k + 1]),
        axis: DxfDimAxis.y,
        lineAtMm: -_dimGap,
        arrowMm: _arrowMm,
        layer: _layerDims,
      );
    }
    // The cut the section is taken on, drawn on the plan: a section with no cut
    // line is a section a reader cannot place, and a reader who cannot place it
    // reads the wrong row of piles.
    final cutY = design.centroidY;
    doc.line(-_dimGap - 1500, cutY, l + 400, cutY,
        layer: _layerDims, lineType: 'DASHED');
    doc.text('A', x: -_dimGap - 1560, y: cutY - 60, heightMm: 140, layer: _layerText);
    doc.text('A', x: l + 460, y: cutY - 60, heightMm: 140, layer: _layerText);

    // The pile's diameter, on the pile it is: a size in the table is not a
    // diameter on the drawing until it stands beside a pile.
    // On a leader, outside the plan: a size written over the mat reads as part
    // of the mat, and the pile it belongs to is the thing it names.
    final leadX = design.pileX.first;
    final leadY = design.pileY.first;
    final r = i.pileDiameterMm / 2;
    // Square to the plan's right, on the pile's own line: a leader set at an
    // angle through the dimension chain runs across the numbers, and a number a
    // leader crosses is a number a man reads twice and writes down wrong.
    doc.line(leadX + r, leadY, l + 300, leadY, layer: _layerDims);
    doc.line(l + 300, leadY, l + 300, leadY - 0, layer: _layerDims);
    doc.text(
      language.say('Ø{0} PILES', [_whole(i.pileDiameterMm)]),
      x: l + 340,
      y: leadY - 40,
      heightMm: 100,
      layer: _layerText,
    );
  }

  void _section(
    DxfDocument doc, {
    required double x,
    required double y,
    required double l,
  }) {
    final i = design.i;
    final t = i.thicknessMm;
    // One label, one text: the word and the cut's letter. Set as two texts
    // they parted company - the word stood over the view and the letter landed
    // 270 mm to its right, in the schedule column - and a section with a letter
    // that is not beside it is a section a reader cannot find the cut for.
    doc.text(
      '${language.say('SECTION')} A-A',
      x: x,
      y: y + t + 520,
      heightMm: 120,
      layer: _layerText,
    );
    // The cap's box, drawn as four lines instead of a rectangle: the pile is
    // buried in the cap, so the soffit is broken over each pile. A solid soffit
    // across a pile says the pile stops at the cap, and it does not.
    doc.line(x, y, x, y + t, layer: _layerOutline);
    doc.line(x, y + t, x + l, y + t, layer: _layerOutline);
    doc.line(x + l, y, x + l, y + t, layer: _layerOutline);
    final r = i.pileDiameterMm / 2;
    // One pile per position along the cut, not one per pile: the section cuts a
    // row of them and a 3x3 cap has three x positions with three piles on each.
    final cut = <double>{for (final p in design.pileX) x + p}.toList()..sort();
    var soffit = x;
    for (final cx in cut) {
      doc.line(soffit, y, cx - r, y, layer: _layerOutline);
      soffit = cx + r;
    }
    doc.line(soffit, y, x + l, y, layer: _layerOutline);

    // The piles under the cap as what they are: a rectangle down from the
    // soffit, two faces and a break at the foot. A half circle under the line
    // is a shape a reader has to be told is a pile; a rectangle with two faces
    // and a size on it is a pile. The length is not the cap's to state - the
    // pile schedule has it - so the pile is drawn one diameter deep and broken
    // there, and the note says where the length comes from.
    final pileDeep = i.pileDiameterMm;
    for (final cx in cut) {
      doc.line(cx - r, y, cx - r, y - pileDeep, layer: _layerOutline);
      doc.line(cx + r, y, cx + r, y - pileDeep, layer: _layerOutline);
      // The break: a zigzag across the pile that does not touch either face.
      // The first attempt joined the two faces to one point below them, which
      // is not a break at all - it is a taper, and a bored pile is cut square.
      // Its ends land on the two faces: a break that floats under a member is a
      // scratch on the sheet, not a cut. It touches each face and no segment
      // joins one face to the other, so the pile is cut, not tapered.
      final zig = y - pileDeep + 60;
      final mid = cx;
      doc.line(cx - r, zig, mid - r * 0.4, zig - 130, layer: _layerOutline);
      doc.line(mid - r * 0.4, zig - 130, mid + r * 0.4, zig, layer: _layerOutline);
      doc.line(mid + r * 0.4, zig, cx + r, zig - 130, layer: _layerOutline);
    }
    if (cut.isNotEmpty) {
      doc.text(
        language.say('PILE Ø{0} - length per the pile schedule', [
          _whole(i.pileDiameterMm),
        ]),
        x: cut.first,
        y: y - pileDeep - 320,
        heightMm: 90,
        layer: _layerText,
      );
    }

    // The column above, to the stub height the sheet shows.
    final stub = 400.0;
    final colLeft = x + design.colX - i.columnXMm / 2;
    final colRight = colLeft + i.columnXMm;
    doc.rect(colLeft, y + t, i.columnXMm, stub, layer: _layerOutline);

    // The column's bars carried down into the cap: the dowels that make the
    // column and the cap one member. They run the anchorage the engine
    // computed, and they stop where the cap's own steel begins - a bar that
    // stops at the soffit transfers nothing, and a section that shows a column
    // sitting on a cap with no bar crossing the joint is a section a fixer
    // cannot build from.
    // Down to the cap's bottom mat: the length is not invented here. The
    // engine's anchorage figure is the cap's own bars against the pile, not a
    // dowel length, and a dowel drawn to a length nobody computed is a number a
    // fixer cuts steel to. The bar is drawn as far as the geometry goes.
    final into = t - i.coverMm - i.bottomBarMm;
    if (into > 0) {
      for (final bx in [colLeft + i.coverMm, colRight - i.coverMm]) {
        doc.line(bx, y + t + stub, bx, y + t - into, layer: _layerMainSteel);
      }
    }

    // The steel, at its depth: the bottom mat as the bars it is, a dot per bar
    // at the count and spacing the design chose, and the top mat where the
    // engine gives one.
    void mat(int count, double spacing, double atY, double dia) {
      if (count < 2 || spacing <= 0) return;
      final used = (count - 1) * spacing;
      final start = i.coverMm + (l - 2 * i.coverMm - used) / 2;
      for (var k = 0; k < count; k++) {
        doc.circle(
          x + start + spacing * k,
          atY,
          dia / 2,
          layer: _layerMainSteel,
        );
      }
    }

    mat(
      design.barsX,
      design.spacingX,
      y + i.coverMm + i.bottomBarMm / 2,
      i.bottomBarMm,
    );
    // The top mat the sheet's own steel line counts (steelTopKg): same bar
    // count and spacing as the bottom mat, at the top cover.
    if (design.steelTopKg > 0) {
      // The top mat the engine chose: 0.10% of the section at 6-7-2-2-6, and
      // the bar that provides it. The input's diameter is null unless the
      // engineer named one.
      mat(
        design.barsTopEachWay,
        design.topSpacingMm,
        y + t - i.coverMm - design.topBarMmChosen / 2,
        design.topBarMmChosen,
      );
    }

    doc.dimension(
      a: DxfPoint(x, y),
      b: DxfPoint(x + l, y),
      axis: DxfDimAxis.x,
      lineAtMm: y - i.pileDiameterMm - 500,
      arrowMm: _arrowMm,
      layer: _layerDims,
    );
    doc.dimension(
      a: DxfPoint(x, y),
      b: DxfPoint(x, y + t),
      axis: DxfDimAxis.y,
      // Out where it reads as a dimension: 220 units put the line 11 mm off the
      // cap at 1:20, which at a glance is the cap's own edge, and a member whose
      // depth line lies on its edge is a member with no depth on the sheet.
      lineAtMm: x - _dimGap,
      arrowMm: _arrowMm,
      layer: _layerDims,
    );
  }

  /// How far a dimension line stands off the member it measures, in drawing
  /// units, and how big its arrow is.
  ///
  /// One number for every dimension on the drawing: two members on one plate
  /// whose depth lines stand at different distances read as two drawings.
  static const double _dimGap = 350;
  static const double _arrowMm = 60;

  double _labels(
    DxfDocument doc, {
    required double x,
    required double y,
    required double l,
    required double w,
    required ({List<double> positions, double pitchMm, int drawnEvery}) along,
  }) {
    var at = y - design.i.pileDiameterMm - 900;
    // Collected, because an Arabic block is anchored on its right edge.
    final rows = <(String, double)>[];
    void row(String s, {double size = 80}) {
      rows.add((s, size));
      at -= size * 1.8;
    }

    row(
      '$name   ${_whole(l)} x ${_whole(w)} x ${_whole(design.i.thicknessMm)}',
      size: 130,
    );
    row(language.say('PILES: {0} Ø{1}',
        ['${design.i.pileCount}', _whole(design.i.pileDiameterMm)]));
    // The count of bars drawn, not a scale. It used to say "drawn at 1:{5}",
    // and the number was the drawing's own plot denominator - 1:50 - printed on
    // a plate whose title block says 1:20. A plate states one scale, in the
    // title block and under each view; a note that states another is a note
    // that contradicts the sheet it is printed on.
    // The count of drawn bars is a parenthesis only when fewer are drawn than
    // designed: '(47 of 47 bars drawn for clarity)' says both that every bar is
    // there and that some were left out, and a fixer counts the ones he sees.
    final drawnBars = _drawn(along.positions, along.drawnEvery).length;
    // The line says what is drawn, not what was designed: "47 of 47 drawn for
    // clarity" reads as a drawing that shows all of them when it shows seven.
    // The clause is printed only when the count is short, and it is the
    // dictionary's clause, not one this file writes.
    row(drawnBars < design.barsX
        ? language.say('BARS: {0} Ø{1} @ {2}   ({3} of {4} bars drawn for clarity)',
            [
              '${design.barsX}',
              _whole(design.i.bottomBarMm),
              _whole(along.pitchMm),
              '$drawnBars',
              '${design.barsX}',
            ])
        : language.say('BARS: {0} Ø{1} @ {2}', [
            '${design.barsX}',
            _whole(design.i.bottomBarMm),
            _whole(along.pitchMm),
          ]));
    row(language.say('As provided = {0} mm2/m', [_whole(design.asPerMetre)]));
    // The cover is on the sheet because it is what the mat is set from, and a
    // cap drawn without it is a cap whose steel has no stated depth.
    row(language.say('COVER: {0} mm', [_whole(design.i.coverMm)]));
    // The dowels' anchorage is the engine's to compute; the drawing says what it
    // draws, and that the length shown is longer than any anchorage this cap
    // needs - so nobody measures a dowel length off this sheet.
    row(language.say(
        'The column bars run down to the bottom mat - longer than the anchorage required'));
    row(language.say('COLUMN: {0} x {1}',
        [_whole(design.i.columnXMm), _whole(design.i.columnYMm)]));
    // The same sentence the screen carries: the cap's numbers were not checked
    // against a seismic action, because none reached them.
    at -= 40;
    for (final line in seismicNoteLines(
      maxChars: language == SheetLanguage.arabic ? 40 : 46,
      lang: language == SheetLanguage.arabic ? 'ar' : 'en',
    )) {
      row(line, size: 55);
    }
    // The plate reads this: a sheet that says the seismic case is missing is a
    // sheet that must say it cannot be built from.
    doc.carriesSeismicGap = true;

    final arabic = language == SheetLanguage.arabic;
    final width = rows.fold<double>(
      0,
      (w, r) => math.max(w, r.$1.length * r.$2 * 0.7),
    );
    var pen = y - design.i.pileDiameterMm - 900;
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
      language.say('PILE CAP {0}   PLAN AND SECTION   (mm)', [name]),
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

/// One mat, laid out once from what governs it: the count when the design states
/// it, the pitch when the design states that. The bars stand half a diameter
/// inside the covers, so the mat is symmetric - a mat that starts at one cover
/// and stops short of the other is a mat nobody can check.
({List<double> positions, double pitchMm, int drawnEvery}) _mat({
  required double extentMm,
  required double coverMm,
  required double diaMm,
  int? count,
  double? pitchMm,
  double plotDenominator = 50,
}) {
  final first = coverMm + diaMm / 2;
  final last = extentMm - coverMm - diaMm / 2;
  final span = last - first;
  if (span <= 0) return (positions: <double>[], pitchMm: 0, drawnEvery: 1);
  late final int n;
  late final double pitch;
  if (count != null && count > 1) {
    n = count;
    pitch = span / (n - 1);
  } else {
    pitch = pitchMm ?? 0;
    n = pitch <= 0 ? 1 : (span / pitch).floor() + 1;
  }
  final positions = [for (var k = 0; k < n; k++) first + k * pitch];
  final pitchOnPaper = pitch / plotDenominator;
  final every = pitchOnPaper >= 3 ? 1 : (3 / pitchOnPaper).ceil();
  return (positions: positions, pitchMm: pitch, drawnEvery: every);
}

/// The bars a drawing shows: every k-th, and always the last, so the mat's
/// extent is on the sheet even when the pitch is too fine to draw bar by bar.
List<double> _drawn(List<double> positions, int every) {
  if (positions.isEmpty || every <= 1) return positions;
  final out = <double>[];
  for (var k = 0; k < positions.length; k += every) {
    out.add(positions[k]);
  }
  if (out.last != positions.last) out.add(positions.last);
  return out;
}
