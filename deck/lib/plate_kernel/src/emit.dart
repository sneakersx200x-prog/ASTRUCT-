/// Flattening a composed sheet into drawing primitives in paper millimetres.
///
/// Everything above this file works in real millimetres and knows nothing about
/// paper. This is the one place the scale is applied, and the one place the
/// sheet's frame, title block and notes are drawn. The three exporters below
/// take [Prim] lists and nothing else, so a PDF, a DXF and an SVG of one sheet
/// are the same drawing three times rather than three drawings.
library;

import 'dart:math' as math;

import 'entity.dart';
import 'geom.dart';
import 'layer.dart';
import 'layout.dart';
import 'paper.dart';
import 'plate_view.dart';
import 'scale.dart';

/// The four corners of the white box a word sits on, in sheet millimetres.
///
/// A plate is a line drawing on white paper: a hatch line, a bar or a grid line
/// that runs under a number prints straight through it, and the number is the
/// one thing on the sheet a reader has to read. Every exporter therefore lays
/// this box under the word before it draws the word - white fill in the PDF, a
/// white SOLID on the MASK layer in the DXF - and the box is one shape for all
/// of them so the two files mask the same paper.
///
/// The box follows the anchor the way the glyphs do: alignment moves it, a
/// rotated word turns it, and the padding covers the pen width of the strokes
/// the glyphs are made of.
List<Pt> textMaskQuad(Prim p, {double? widthMm, double padMm = 0.4}) {
  final String text = p.text ?? '';
  if (text.isEmpty || p.at == null || p.heightMm <= 0) return const <Pt>[];
  final double w = widthMm ?? TextMetrics.widthMm(text, p.heightMm);
  final double size = p.heightMm;
  final double dx = switch (p.align) {
    HAlign.left => 0,
    HAlign.center => -w / 2,
    HAlign.right => -w,
  };
  final double dy = switch (p.valign) {
    VAlign.baseline => 0,
    VAlign.bottom => TextMetrics.descentFactor * size,
    VAlign.middle => -(TextMetrics.capHeightFactor * size / 2),
    VAlign.top => -TextMetrics.capHeightFactor * size,
  };
  // The box is the font's own height, not the cap height: a reader measures a
  // word by its type size, and an accent, an o-slash or a descender reaches
  // outside the capitals. A box drawn to the capitals left the top of the type
  // area uncovered, which is the sliver a hatch line finds.
  final double base = dy - TextMetrics.descentFactor * size;
  final double l = dx - padMm;
  final double r = dx + w + padMm;
  final double b = base - padMm;
  final double t = base + size + padMm;
  final double a = p.rotationDeg * math.pi / 180;
  final double cos = math.cos(a), sin = math.sin(a);
  final Pt o = p.at!;
  Pt corner(double u, double v) =>
      Pt(o.x + u * cos - v * sin, o.y + u * sin + v * cos);
  return <Pt>[corner(l, b), corner(r, b), corner(r, t), corner(l, t)];
}

enum PrimKind { line, fill, circle, arc, text }

/// One primitive on the paper.
class Prim {
  const Prim._({
    required this.kind,
    required this.layer,
    required this.weightMm,
    required this.lineType,
    this.pts = const <Pt>[],
    this.center,
    this.radiusMm = 0,
    this.text,
    this.at,
    this.heightMm = 0,
    this.align = HAlign.left,
    this.valign = VAlign.baseline,
    this.rotationDeg = 0,
    this.startDeg = 0,
    this.sweepDeg = 0,
  });

  /// The same primitive moved by [d]. A cell drawing is built where its own
  /// origin is convenient and then placed where the table puts it, so the
  /// shape travels with the row instead of sitting at a fixed spot on paper.
  Prim translated(Pt d) => Prim._(
        kind: kind,
        layer: layer,
        weightMm: weightMm,
        lineType: lineType,
        pts: <Pt>[for (final p in pts) Pt(p.x + d.x, p.y + d.y)],
        center: center == null ? null : Pt(center!.x + d.x, center!.y + d.y),
        radiusMm: radiusMm,
        text: text,
        at: at == null ? null : Pt(at!.x + d.x, at!.y + d.y),
        heightMm: heightMm,
        align: align,
        valign: valign,
        rotationDeg: rotationDeg,
        startDeg: startDeg,
        sweepDeg: sweepDeg,
      );

  /// The same primitive drawn [s] times larger about its own origin.
  Prim scaled(double s) => Prim._(
        kind: kind,
        layer: layer,
        weightMm: weightMm,
        lineType: lineType,
        pts: <Pt>[for (final p in pts) Pt(p.x * s, p.y * s)],
        center: center == null ? null : Pt(center!.x * s, center!.y * s),
        radiusMm: radiusMm * s,
        text: text,
        at: at == null ? null : Pt(at!.x * s, at!.y * s),
        heightMm: heightMm * s,
        align: align,
        valign: valign,
        rotationDeg: rotationDeg,
        startDeg: startDeg,
        sweepDeg: sweepDeg,
      );

  const Prim.line({
    required String layer,
    required double weightMm,
    required LineType lineType,
    required List<Pt> pts,
  }) : this._(
         kind: PrimKind.line,
         layer: layer,
         weightMm: weightMm,
         lineType: lineType,
         pts: pts,
       );

  const Prim.fill({
    required String layer,
    required double weightMm,
    required List<Pt> pts,
  }) : this._(
         kind: PrimKind.fill,
         layer: layer,
         weightMm: weightMm,
         lineType: LineType.continuous,
         pts: pts,
       );

  const Prim.circle({
    required String layer,
    required double weightMm,
    required Pt center,
    required double radiusMm,
    LineType lineType = LineType.continuous,
  }) : this._(
         kind: PrimKind.circle,
         layer: layer,
         weightMm: weightMm,
         lineType: lineType,
         center: center,
         radiusMm: radiusMm,
       );

  const Prim.arc({
    required String layer,
    required double weightMm,
    required Pt center,
    required double radiusMm,
    required double startDeg,
    required double sweepDeg,
  }) : this._(
         kind: PrimKind.arc,
         layer: layer,
         weightMm: weightMm,
         lineType: LineType.continuous,
         center: center,
         radiusMm: radiusMm,
         startDeg: startDeg,
         sweepDeg: sweepDeg,
       );

  const Prim.text({
    required String layer,
    required String text,
    required Pt at,
    required double heightMm,
    HAlign align = HAlign.left,
    VAlign valign = VAlign.baseline,
    double rotationDeg = 0,
  }) : this._(
         kind: PrimKind.text,
         layer: layer,
         weightMm: LineWeight.w018,
         lineType: LineType.continuous,
         text: text,
         at: at,
         heightMm: heightMm,
         align: align,
         valign: valign,
         rotationDeg: rotationDeg,
       );

  final PrimKind kind;
  final String layer;
  final double weightMm;
  final LineType lineType;
  final List<Pt> pts;
  final Pt? center;
  final double radiusMm;
  final String? text;
  final Pt? at;
  final double heightMm;
  final HAlign align;
  final VAlign valign;
  final double rotationDeg;
  final double startDeg;
  final double sweepDeg;

  BBox get bounds {
    switch (kind) {
      case PrimKind.line:
      case PrimKind.fill:
        return BBox.fromPoints(pts);
      case PrimKind.circle:
      case PrimKind.arc:
        return BBox.around(center!, radiusMm, radiusMm);
      case PrimKind.text:
        final t = Txt(
          id: 'p',
          layer: layer,
          text: text ?? '',
          at: at!,
          heightMm: heightMm,
          align: align,
          valign: valign,
          rotationDeg: rotationDeg,
        );
        return t.bounds;
    }
  }
}

/// Turns a [SheetLayout] into primitives.
class Emitter {
  const Emitter();

  List<Prim> sheet(
    SheetLayout layout, {
    bool frame = true,
    Map<String, int>? tally,
  }) {
    final out = <Prim>[];
    if (frame) out.addAll(_frame(layout));
    for (final placed in layout.views) {
      out.addAll(view(placed, tally: tally));
      out.addAll(_viewTitle(placed, layout.block.language));
    }
    return out;
  }

  /// One placed view, its entities mapped to paper millimetres.
  List<Prim> view(PlacedView placed, {Map<String, int>? tally}) {
    final out = <Prim>[];
    final map = placed.map;
    final layerSet = placed.view.layerSet ?? LayerCatalog.standard;
    double w(String layer) =>
        layerSet.has(layer) ? layerSet[layer].weightMm : LineWeight.w025;
    LineType lt(String layer) =>
        layerSet.has(layer) ? layerSet[layer].lineType : LineType.continuous;

    for (final e in placed.view.view.entities) {
      final before = out.length;
      switch (e) {
        case Seg s:
          out.add(Prim.line(
            layer: s.layer,
            weightMm: w(s.layer),
            lineType: lt(s.layer),
            pts: <Pt>[map.toPaper(s.a), map.toPaper(s.b)],
          ));
        case Poly p:
          final pts = <Pt>[for (final q in p.points) map.toPaper(q)];
          out.add(Prim.line(
            layer: p.layer,
            weightMm: w(p.layer),
            lineType: lt(p.layer),
            pts: p.closed ? <Pt>[...pts, pts.first] : pts,
          ));
        case CircleE c:
          out.add(Prim.circle(
            layer: c.layer,
            weightMm: w(c.layer),
            center: map.toPaper(c.center),
            radiusMm: map.len(c.radiusMm),
            lineType: lt(c.layer),
          ));
        case ArcE a:
          out.add(Prim.arc(
            layer: a.layer,
            weightMm: w(a.layer),
            center: map.toPaper(a.center),
            radiusMm: map.len(a.radiusMm),
            startDeg: a.startDeg,
            sweepDeg: a.ccw ? a.sweepDeg : -a.sweepDeg,
          ));
        case SolidE s:
          out.add(Prim.fill(
            layer: s.layer,
            weightMm: w(s.layer),
            pts: <Pt>[for (final q in s.points) map.toPaper(q)],
          ));
        case HatchE h:
          out.addAll(_hatch(h, map, w(h.layer)));
        case Txt t:
          out.add(Prim.text(
            layer: t.layer,
            text: t.text,
            at: map.toPaper(t.at),
            heightMm: map.len(t.heightMm),
            align: t.align,
            valign: t.valign,
            rotationDeg: t.rotationDeg,
          ));
        case DimE d:
          out.addAll(_dim(d, map, w(d.layer)));
        case LeaderE l:
          final pts = <Pt>[for (final q in l.points) map.toPaper(q)];
          out.add(Prim.line(
            layer: l.layer,
            weightMm: w(l.layer),
            lineType: lt(l.layer),
            pts: pts,
          ));
          if (l.arrowAtFirst && pts.length >= 2) {
            out.addAll(_arrow(pts[0], pts[0].angleDegTo(pts[1]) + 180,
                map.len(l.points[0].dist(l.points[1])) * 0 + 2.5, l.layer));
          }
        case BarMarkE b:
          final c = map.toPaper(b.center);
          final r = map.len(b.radiusMm);
          out.add(Prim.circle(
            layer: b.layer,
            weightMm: w(b.layer),
            center: c,
            radiusMm: r,
          ));
          // The call has to fit inside its own circle: the height that does is
          // the height whose width leaves a margin on both sides.
          final perUnit = TextMetrics.widthMm(b.call, 1.0);
          final fits = perUnit <= 0 ? r * 0.85 : (r * 2 - 0.6) / perUnit;
          out.add(Prim.text(
            layer: b.layer,
            text: b.call,
            at: c,
            heightMm: math.min(r * 0.85, fits),
            align: HAlign.center,
            valign: VAlign.middle,
          ));
        case SectionCutE s:
          out.addAll(_sectionCut(s, map, w(s.layer)));
      }
      if (tally != null) {
        tally[e.id] = (tally[e.id] ?? 0) + (out.length - before);
      }
    }
    return out;
  }

  List<Prim> _arrow(Pt tip, double dirDeg, double lenMm, String layer) {
    const spread = 12.0;
    final left = Pt.polar(tip, dirDeg + 180 - spread, lenMm);
    final right = Pt.polar(tip, dirDeg + 180 + spread, lenMm);
    return <Prim>[
      Prim.fill(layer: layer, weightMm: LineWeight.w013, pts: <Pt>[tip, left, right]),
    ];
  }

  List<Prim> _dim(DimE d, PaperMap map, double weight) {
    final out = <Prim>[];
    final p1 = map.toPaper(d.p1);
    final p2 = map.toPaper(d.p2);
    final dl = <Pt>[for (final q in d.dimensionLine) map.toPaper(q)];
    final arrow = math.max(1.5, map.len(d.arrowMm));
    final layer = d.layer;

    if (d.dimKind == DimKind.level) {
      out.add(Prim.line(layer: layer, weightMm: weight, lineType: LineType.continuous, pts: dl));
      out.addAll(_arrow(dl[0], 180, arrow, layer));
      out.addAll(_arrow(dl[1], 0, arrow, layer));
    } else if (d.dimKind == DimKind.angular) {
      final c = map.toPaper(d.dimLinePoint ?? d.p1);
      final r = c.dist(dl[0]);
      out.add(Prim.arc(
        layer: layer,
        weightMm: weight,
        center: c,
        radiusMm: r,
        startDeg: c.angleDegTo(dl[0]),
        sweepDeg: _shortSweep(c, dl[0], dl[1]),
      ));
    } else {
      // The measured line, its two ticks, and the dimension line beyond them.
      // Extension lines run from the geometry to just past the dimension line,
      // so a number set outside the drawing still belongs to the edge it
      // measures.
      final dir = p1.unitTo(p2);
      final n = dir.perpCcw;
      final tick = math.min(3.0, p1.dist(p2) / 4);
      for (final pair in <(Pt, Pt)>[(p1, dl[0]), (p2, dl[1])]) {
        final outward = pair.$1.unitTo(pair.$2);
        final beyond = pair.$1.dist(pair.$2) + 1.5;
        out.add(Prim.line(
          layer: layer,
          weightMm: weight,
          lineType: LineType.continuous,
          pts: <Pt>[pair.$1 + outward * 1.0, pair.$1 + outward * beyond],
        ));
        out.add(Prim.line(
          layer: layer,
          weightMm: weight,
          lineType: LineType.continuous,
          pts: <Pt>[
            pair.$1 + n * tick - outward * tick,
            pair.$1 - n * tick + outward * tick,
          ],
        ));
      }
      out.add(Prim.line(layer: layer, weightMm: weight, lineType: LineType.continuous, pts: dl));
      out.addAll(_arrow(dl[0], p1.angleDegTo(p2) + 180, arrow, layer));
      out.addAll(_arrow(dl[1], p2.angleDegTo(p1) + 180, arrow, layer));
    }

    final frac = d.labelAtFraction.clamp(0.0, 1.0);
    final mid = frac == 0.5
        ? dl[0].mid(dl[1])
        : Pt(
            dl[0].x + (dl[1].x - dl[0].x) * frac,
            dl[0].y + (dl[1].y - dl[0].y) * frac,
          );
    var angle = dl[0].angleDegTo(dl[1]);
    if (angle > 90 && angle <= 270) angle -= 180;
    if (angle < -90 || angle > 90) angle += 180;
    // An angle is read across the arc, not along the chord: the number on a
    // 30 degree corner turned 30 degrees is a number nobody can read.
    final isAngular = d.dimKind == DimKind.angular;
    // A vertical dimension's number is set beside the line, not across it, and
    // the gap has to clear the text's own half height.
    final gap = isAngular ? 1.6 : (angle.abs() > 45 ? 2.4 : 2.0);
    final side = d.labelOutside ? -90.0 : 90.0;
    // An angle is read outside its own arc: set the number past the arc on the
    // side away from the vertex, so it clears the lines the corner is made of
    // whatever scale the view is drawn at.
    final Pt off;
    if (isAngular) {
      final c = map.toPaper(d.dimLinePoint ?? d.p1);
      final r = c.dist(dl[0]);
      // Straight up from the arc's top, in paper millimetres: the one
      // direction a slope label can take that is clear of the flight and of
      // the dimension lines that run along it, at any scale.
      off = Pt(mid.x, c.y + r + gap);
    } else {
      off = Pt.polar(mid, angle + side, gap);
    }
    out.add(Prim.text(
      layer: layer,
      text: isAngular ? '${d.label} SLOPE' : d.label,
      at: off,
      heightMm: 2.5,
      align: HAlign.center,
      valign: d.labelOutside ? VAlign.top : VAlign.bottom,
      rotationDeg: isAngular ? 0 : angle,
    ));
    return out;
  }

  double _shortSweep(Pt c, Pt a, Pt b) {
    var d = normDeg(c.angleDegTo(b) - c.angleDegTo(a));
    if (d > 180) d -= 360;
    return d;
  }

  List<Prim> _sectionCut(SectionCutE s, PaperMap map, double weight) {
    final out = <Prim>[];
    final a = map.toPaper(s.a);
    final b = map.toPaper(s.b);
    final arrow = map.len(s.arrowMm);
    final dir = a.unitTo(b);
    out.add(Prim.line(layer: s.layer, weightMm: weight, lineType: LineType.center, pts: <Pt>[a, b]));
    final look = s.lookRight ? dir.perpCw : dir.perpCcw;
    for (final end in <(Pt, double)>[(a, a.angleDegTo(b) + 180), (b, b.angleDegTo(a) + 180)]) {
      final p = end.$1;
      out.add(Prim.line(
        layer: s.layer,
        weightMm: weight,
        lineType: LineType.continuous,
        pts: <Pt>[p, p + look * arrow * 1.4],
      ));
      out.addAll(_arrow(p + look * arrow * 1.4, look.angleDegTo(p), arrow * 0.7, s.layer));
      final labelAt = s.lettersBeyondEnds
          ? p + (p == a ? dir * -1 : dir) * arrow * 1.2
          : p + look * arrow * 1.4 + (look * (arrow * 0.5));
      out.add(Prim.text(
        layer: s.layer,
        text: s.letter,
        at: labelAt,
        heightMm: 3.5,
        align: HAlign.center,
        valign: VAlign.middle,
      ));
    }
    return out;
  }

  List<Prim> _hatch(HatchE h, PaperMap map, double weight) {
    final boundary = <Pt>[for (final q in h.boundary) map.toPaper(q)];
    final out = <Prim>[];
    for (final angle in <double>[h.angle, if (h.pattern.crossAngleDeg != null) h.pattern.crossAngleDeg!]) {
      for (final seg in hatchLines(boundary, angle, h.spacing)) {
        out.add(Prim.line(
          layer: h.layer,
          weightMm: weight,
          lineType: LineType.continuous,
          pts: <Pt>[seg.$1, seg.$2],
        ));
      }
    }
    return out;
  }

  /// The label under a view: what it is, and the scale it is drawn at.
  List<Prim> _viewTitle(PlacedView placed, PlateLanguage language) {
    final b = placed.titleBox;
    // The same wrapping the composer measured the band with.
    final List<String> lines = placed.view.notesWrapped(b.w);
    return <Prim>[
      Prim.text(
        layer: LayerCatalog.title,
        text: placed.view.label,
        at: Pt(b.minX, b.maxY - 2.2),
        heightMm: 2.8,
        valign: VAlign.top,
      ),
      Prim.text(
        layer: LayerCatalog.text,
        // A view that is not to scale says so under itself: the block already
        // prints it for the sheet, and a view label reading 1:5 under a table
        // is the one place the plate would contradict its own block.
        text: placed.view.notToScale
            ? (language == PlateLanguage.arabic
                ? 'بدون مقياس'
                : kNotToScale)
            : 'SCALE ${SheetScale.label(placed.scaleDenominator)}',
        at: Pt(b.minX, b.minY + 1.2),
        heightMm: 2.5,
        valign: VAlign.bottom,
      ),
      Prim.line(
        layer: LayerCatalog.title,
        weightMm: LineWeight.w018,
        lineType: LineType.continuous,
        pts: <Pt>[Pt(b.minX, b.maxY), Pt(b.maxX, b.maxY)],
      ),
      // What the view itself has to say: the covers, the levels, the clause a
      // detail is taken from. A generator hands these over with the drawing and
      // the emitter dropped them, so every plate printed a title and a scale
      // and nothing about the thing it draws.
      for (var i = 0; i < lines.length; i++)
        Prim.text(
          layer: LayerCatalog.text,
          text: lines[i],
          at: Pt(b.minX, b.maxY - 5.6 - 3.6 * i),
          heightMm: 2.5,
          valign: VAlign.top,
        ),
    ];
  }

  List<Prim> _frame(SheetLayout layout) {
    final p = layout.paper;
    final out = <Prim>[];
    final f = p.frameBox;
    final lw = LineWeight.w035;
    out.add(Prim.line(layer: LayerCatalog.title, weightMm: lw, lineType: LineType.continuous, pts: <Pt>[f.lowerLeft, Pt(f.maxX, f.minY), f.upperRight, Pt(f.minX, f.maxY), f.lowerLeft]));

    final tb = p.titleBlockBox;
    out.add(Prim.line(layer: LayerCatalog.title, weightMm: lw, lineType: LineType.continuous, pts: <Pt>[Pt(tb.minX, tb.minY), Pt(tb.maxX, tb.minY), tb.upperRight, Pt(tb.minX, tb.maxY), Pt(tb.minX, tb.minY)]));

    // Two columns of fields inside the block, and the sheet's place in the set.
    //
    // The place in the set is printed in the SHEET field, beside the number it
    // belongs to: "S-04  (1 OF 2)". It used to be a sentence of its own at the
    // bottom of the block, where it printed on the rule of the CHECKED row and
    // the self-check refused the sheet - "SHEET S-04 OF 2" on a line of title.
    // The block has no free row to give it, and squeezing one in shrinks every
    // field until the values touch: the field that already answers "which
    // sheet is this" is the field it goes in.
    final rows = layout.block.fields.entries.toList();
    final double rowH = tb.h / math.max(rows.length, 1);
    final String sheetLabel = layout.block.sheetLabelOf();
    final String placeInSet = layout.sheetCount > 1
        ? (layout.block.language == PlateLanguage.arabic
              ? ' (\u2066${layout.sheetNumber}\u2069 من \u2066${layout.sheetCount}\u2069)'
              : ' (${layout.sheetNumber} OF ${layout.sheetCount})')
        : '';
    for (var i = 0; i < rows.length; i++) {
      final y = tb.maxY - rowH * (i + 0.5);
      out.add(Prim.text(
        layer: LayerCatalog.title,
        text: rows[i].key,
        at: Pt(tb.minX + 3, y),
        heightMm: 2.5,
        valign: VAlign.middle,
      ));
      if (rows[i].value.isEmpty) {
        // No value in the model: a ruled line, not a guess.
        out.add(Prim.line(
          layer: LayerCatalog.title,
          weightMm: LineWeight.w013,
          lineType: LineType.continuous,
          // The rule sits on the boundary between this row and the next, where
          // neither row's words reach: the label is centred at y and the value
          // below it is centred a row down, so half a row is the one place the
          // rule cannot touch either. At y - 1.6 it ran through the value below
          // and a scale of 1:20 printed as -1:20; at y - 2.2 it was still 0.2 mm
          // inside that value's box on an A1 block, which the guard caught.
          pts: <Pt>[
            Pt(tb.minX + 32, math.max(tb.minY + 1, y - rowH / 2)),
            Pt(tb.maxX - 3, math.max(tb.minY + 1, y - rowH / 2)),
          ],
        ));
      } else {
        out.add(Prim.text(
          layer: LayerCatalog.title,
          text: rows[i].key == sheetLabel
              ? '${rows[i].value}$placeInSet'
              : rows[i].value,
          at: Pt(tb.minX + 34, y),
          heightMm: 3.2,
          valign: VAlign.middle,
        ));
      }
    }

    if (layout.notes.isNotEmpty) {
      var y = p.drawingBox.minY + 3;
      // A note is wrapped to the frame before it is measured: an unwrapped
      // line runs off the sheet, and the composer measures the sheet it was
      // given - a note wider than the paper refuses a plate over a sentence.
      final double noteWidth = f.maxX - f.minX - 4;
      final List<String> wrapped = <String>[];
      for (final String note in layout.notes) {
        final List<String> words = note.split(' ');
        var line = '';
        for (final String word in words) {
          final String trial = line.isEmpty ? word : '$line $word';
          if (TextMetrics.widthMm(trial, 2.5) > noteWidth && line.isNotEmpty) {
            wrapped.add(line);
            line = word;
          } else {
            line = trial;
          }
        }
        if (line.isNotEmpty) wrapped.add(line);
      }
      for (final n in wrapped.reversed) {
        out.add(Prim.text(
          layer: LayerCatalog.text,
          text: n,
          at: Pt(f.minX + 2, y),
          heightMm: 2.5,
          valign: VAlign.bottom,
        ));
        y += 4;
      }
    }
    return out;
  }
}

/// The lines of a hatch: a boundary, an angle and a spacing on the paper.
List<(Pt, Pt)> hatchLines(List<Pt> boundary, double angleDeg, double spacingMm) {
  if (boundary.length < 3 || spacingMm <= 0) return const <(Pt, Pt)>[];
  final a = degToRad(-angleDeg);
  final cos = math.cos(a), sin = math.sin(a);
  Pt rot(Pt p) => Pt(p.x * cos - p.y * sin, p.x * sin + p.y * cos);

  final poly = <Pt>[for (final p in boundary) rot(p)];
  final box = BBox.fromPoints(poly);
  final out = <(Pt, Pt)>[];
  final start = (box.minY / spacingMm).floor() * spacingMm;
  for (var y = start; y <= box.maxY; y += spacingMm) {
    final xs = <double>[];
    for (var i = 0; i < poly.length; i++) {
      final p = poly[i];
      final q = poly[(i + 1) % poly.length];
      if ((p.y <= y && q.y > y) || (q.y <= y && p.y > y)) {
        final t = (y - p.y) / (q.y - p.y);
        xs.add(p.x + t * (q.x - p.x));
      }
    }
    xs.sort();
    for (var i = 0; i + 1 < xs.length; i += 2) {
      final p0 = Pt(xs[i], y).rotated(Pt.zero, angleDeg);
      final p1 = Pt(xs[i + 1], y).rotated(Pt.zero, angleDeg);
      out.add((p0, p1));
    }
  }
  return out;
}
