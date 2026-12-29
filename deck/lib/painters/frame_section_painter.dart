/// The frame as a section drawing: every member drawn with its own b×h, the
/// joints cast (a beam runs into a column, not through it), the supports, the
/// nodal loads, and the envelope written on it.
///
/// Carried onto the deck from the old app's influence/frame_painter.dart. The
/// model is the deck's own Frame from engine/design/frame/frame_solver.dart and
/// the numbers are a FrameEnvelope from frame_envelope.dart: the drawing shows
/// the extremes over every case that was solved, and it says which case
/// governs, because a picture of one case is a picture of a state that may
/// never happen.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/frame/frame_envelope.dart';
import '../engine/design/frame/frame_solver.dart';
import '../theme/tokens.dart';

/// A label the drawing wanted, and the box it ended up in.
///
/// Read back by the tests: a number that sits on another number, or that runs
/// off the canvas, is a number the reader cannot read, and a picture cannot be
/// checked by looking at it.
class FrameLabelBox {
  FrameLabelBox({required this.text, required this.wanted, required this.placed});

  final String text;

  /// Where the drawing asked for it, before anything was moved out of the way.
  final Rect wanted;

  /// Where it is printed.
  final Rect placed;

  bool get moved => wanted != placed;
}

/// One label, before it is placed.
class _Wanted {
  _Wanted(this.text, this.at, this.align, this.color, this.size, this.rotated);
  final String text;
  final Offset at;
  final TextAlign align;
  final Color color;
  final double size;
  final bool rotated;

  Rect rectFor(TextPainter tp) {
    if (rotated) {
      // Set along the member: the box turns with the text.
      return Rect.fromCenter(
        center: at,
        width: tp.height,
        height: tp.width,
      );
    }
    final double dx = switch (align) {
      TextAlign.right => at.dx - tp.width,
      TextAlign.left => at.dx,
      _ => at.dx - tp.width / 2,
    };
    return Rect.fromLTWH(dx, at.dy - tp.height / 2, tp.width, tp.height);
  }
}

/// Where the model sits in the canvas, and the mapping both ways.
class FrameBox {
  FrameBox(this.origin, this.scale, this.width, this.height);
  final Offset origin;
  final double scale;
  final double width, height;

  Offset at(double x, double y) =>
      Offset(origin.dx + x * scale, origin.dy - y * scale);
}

/// Fits the model inside the canvas, keeping the aspect ratio, with room above
/// for the load arrows and below for the dimension.
FrameBox fitFrame(
  List<FrameNode> nodes,
  Size size, {
  double margin = 46,
  double marginTop = 70,
  double marginBottom = 52,
}) {
  if (nodes.isEmpty) {
    return FrameBox(
      Offset(margin, size.height - margin),
      20,
      size.width,
      size.height,
    );
  }
  var minX = double.infinity, maxX = -double.infinity;
  var minY = double.infinity, maxY = -double.infinity;
  for (final n in nodes) {
    minX = math.min(minX, n.x);
    maxX = math.max(maxX, n.x);
    minY = math.min(minY, n.y);
    maxY = math.max(maxY, n.y);
  }
  final w = math.max(maxX - minX, 1.0);
  final h = math.max(maxY - minY, 1.0);
  final scale = math.min(
    (size.width - 2 * margin) / w,
    (size.height - marginTop - marginBottom) / h,
  );
  final originX = margin + (size.width - 2 * margin - w * scale) / 2 - minX * scale;
  final originY =
      size.height -
      marginBottom -
      (size.height - marginTop - marginBottom - h * scale) / 2 +
      minY * scale;
  return FrameBox(Offset(originX, originY), scale, size.width, size.height);
}

class FrameSectionPainter extends CustomPainter {
  FrameSectionPainter({
    required this.t,
    required this.frame,
    required this.sections,
    required this.labelStyle,
    this.envelope,
    this.slabThicknessM = 0,
    this.selectedMember,
    this.selectedNode,
  });

  final AppTokens t;
  final Frame frame;

  /// b and h of every member, in metres, in the frame's own member order.
  final List<(double, double)> sections;

  /// The face the numbers are set in. A canvas carries no theme, so it is
  /// handed in.
  final TextStyle labelStyle;

  /// The extremes over the cases that were solved. Without it the drawing shows
  /// the frame and no numbers, which is a section, not a design drawing.
  final FrameEnvelope? envelope;

  final double slabThicknessM;
  final int? selectedMember;
  final int? selectedNode;

  Color get ink => t.text;
  Color get dim => t.muted;
  Color get accent => t.blue;
  Color get loadColor => t.orange;

  /// Every label this drawing printed, and where it landed. Read back by the
  /// tests; a paint clears it.
  final List<FrameLabelBox> labels = <FrameLabelBox>[];

  /// The concrete the labels must not be printed across: the members' bodies
  /// and the joints. A number written on top of the member it belongs to is a
  /// number cut by the element, which is what the moment labels did.
  final List<Rect> solids = <Rect>[];

  final List<_Wanted> _wanted = <_Wanted>[];

  /// A label is wanted at [at]; where it is printed is decided once the whole
  /// drawing is known, in [_paintLabels].
  void _want(
    String text,
    Offset at, {
    TextAlign align = TextAlign.center,
    Color? color,
    double? size,
    bool rotated = false,
  }) {
    _wanted.add(_Wanted(text, at, align, color ?? dim, size ?? 9.5, rotated));
  }

  /// The gap kept between a label and anything else, in pixels.
  static const double _gap = 2;

  /// Lays every wanted label out and prints it.
  ///
  /// The old drawing placed each label at its own formula and printed it where
  /// the formula landed, so two labels that shared a corner were printed on top
  /// of each other, and a label near the edge was cut by it. Here the labels are
  /// placed one after another against everything already on the sheet: a label
  /// that would land on another label, or on a member, is moved off it, and one
  /// that would leave the canvas is moved back inside.
  void _paintLabels(Canvas canvas, Size size) {
    labels.clear();
    final List<Rect> taken = <Rect>[...solids];
    for (final _Wanted w in _wanted) {
      // A label wider than the sheet is wrapped inside it, and one that cannot
      // be placed clear of what is already there is wrapped narrower and tried
      // again: the drawing prints every case it read, and at the width of a
      // phone that sentence is wider than the canvas and shares its corner with
      // the slab's thickness. Cut in half it would say which case governs and
      // lose the name; wrapped it says it on two lines.
      final double widest = (w.rotated ? size.height : size.width) - 2 * _gap;
      double room = math.max(24, widest);
      TextPainter tp = _layout(w, room);
      Rect wanted = w.rectFor(tp);
      Rect? placed = _place(wanted, taken, size);
      for (int attempt = 0; attempt < 4 && placed == null; attempt++) {
        tp.dispose();
        room = math.max(60, room * 0.55);
        tp = _layout(w, room);
        wanted = w.rectFor(tp);
        placed = _place(wanted, taken, size);
      }
      final Rect box = placed ?? _inside(wanted, size);
      taken.add(box);
      labels.add(FrameLabelBox(text: w.text, wanted: wanted, placed: box));
      if (w.rotated) {
        canvas.save();
        canvas.translate(box.center.dx, box.center.dy);
        canvas.rotate(-math.pi / 2);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
      } else {
        tp.paint(canvas, box.topLeft);
      }
      tp.dispose();
    }
  }

  TextPainter _textPainter(String text, Color color, double size, TextAlign align) =>
      TextPainter(
        text: TextSpan(
          text: text,
          style: labelStyle.copyWith(color: color, fontSize: size),
        ),
        textDirection: TextDirection.ltr,
        textAlign: align,
      );

  TextPainter _layout(_Wanted w, double room) =>
      _textPainter(w.text, w.color, w.size, w.align)..layout(maxWidth: room);

  /// The box a label is printed in: [wanted] when it is clear, and the nearest
  /// box that is clear when it is not.
  Rect? _place(Rect wanted, List<Rect> taken, Size size) {
    bool free(Rect c) => !taken.any((Rect o) => o.inflate(_gap / 2).overlaps(c));

    final Rect start = _inside(wanted, size);
    if (free(start)) return start;
    // Apart from each other first, the way two numbers at one corner are told
    // apart: up or down by a line each.
    final double stepY = start.height + _gap;
    for (int k = 1; k <= 14; k++) {
      for (final double s in <double>[-1, 1]) {
        final Rect c = _inside(start.shift(Offset(0, s * k * stepY)), size);
        if (free(c)) return c;
      }
    }
    // Then along the member, for a label boxed in above and below.
    final double stepX = start.width / 2 + _gap;
    for (int k = 1; k <= 10; k++) {
      for (final double s in <double>[-1, 1]) {
        final Rect c = _inside(start.shift(Offset(s * k * stepX, 0)), size);
        if (free(c)) return c;
      }
    }
    return null;
  }

  /// [wanted] moved back inside the sheet, so a label is never cut by the edge
  /// of the drawing.
  Rect _inside(Rect r, Size size) {
    double dx = 0, dy = 0;
    if (r.left < _gap) {
      dx = _gap - r.left;
    } else if (r.right > size.width - _gap) {
      dx = size.width - _gap - r.right;
    }
    if (r.top < _gap) {
      dy = _gap - r.top;
    } else if (r.bottom > size.height - _gap) {
      dy = size.height - _gap - r.bottom;
    }
    return r.shift(Offset(dx, dy));
  }

  static String _fmt(double v) {
    final r = v.roundToDouble();
    return (v - r).abs() < 0.05 ? r.toStringAsFixed(0) : v.toStringAsFixed(2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _wanted.clear();
    solids.clear();

    // The two annotations in words - the slab's thickness at the left and the
    // case the numbers were read from at the right - take a band of their own at
    // the bottom of the sheet, and the drawing is fitted above them. Placed like
    // the numbers, at the width of a phone they fought the dimension for the
    // last line, and one of the three had to be cut.
    final double topY0 = frame.nodes.isEmpty
        ? 0
        : frame.nodes.map((n) => n.y).reduce(math.max);
    final List<double> topXs = frame.nodes
        .where((n) => (n.y - topY0).abs() < 1e-9)
        .map((n) => n.x)
        .toList();
    final String? slabText = slabThicknessM > 0 && topXs.length > 1
        ? 'slab ${_fmt(slabThicknessM * 1000)} mm'
        : null;
    final FrameEnvelope? e = envelope;
    final String? noteText = e == null
        ? null
        : (e.caseCount == 1
              ? 'one case: ${e.cases.first}'
              : 'envelope of ${e.caseCount} cases · governing: ${e.governingCase}');

    double noteH = 0, noteW = 0, slabH = 0, slabW = 0;
    if (noteText != null) {
      final TextPainter tp = _textPainter(noteText, accent, 9, TextAlign.right)
        ..layout(maxWidth: math.max(24, size.width - 12));
      noteH = tp.height;
      noteW = tp.width;
      tp.dispose();
    }
    if (slabText != null) {
      final TextPainter tp = _textPainter(slabText, dim, 9.5, TextAlign.left)
        ..layout(maxWidth: math.max(24, size.width - 12));
      slabH = tp.height;
      slabW = tp.width;
      tp.dispose();
    }
    final bool oneRow = slabW + noteW + 18 <= size.width;
    final double bandH = slabText == null && noteText == null
        ? 0
        : (oneRow ? math.max(noteH, slabH) : noteH + slabH + 4);
    final Size sheet = Size(size.width, math.max(80, size.height - bandH - 6));
    final box = fitFrame(frame.nodes, sheet);
    // The band's own two anchors: the slab on the left, the cases on the right,
    // on one line when the sheet has room for both and on two when it does not.
    final double noteY = size.height - 2 - noteH / 2;
    final double slabY = oneRow
        ? size.height - 2 - slabH / 2
        : noteY - noteH / 2 - 4 - slabH / 2;

    // The slab over the top beams, drawn as the band it is: the frame is a
    // section through a building, and a frame drawn without the slab it carries
    // reads as a bare skeleton.
    //
    // It sits on the beams' top face, not on their axis: the nodes are at the
    // beam's centreline, and a band drawn from there covered the top half of the
    // beam and printed a lighter strip inside it.
    if (slabText != null) {
      final double topY = topY0;
      final List<double> xs = topXs;
      {
        // The depth of the beams at that level, from the sections.
        var beamDepthM = 0.0;
        for (var k = 0; k < frame.members.length; k++) {
          final m = frame.members[k];
          final a = frame.nodes[m.i], b = frame.nodes[m.j];
          final horizontal = (b.x - a.x).abs() >= (b.y - a.y).abs();
          final atTop = (a.y - topY).abs() < 1e-9 && (b.y - topY).abs() < 1e-9;
          if (!horizontal || !atTop) continue;
          final (_, bh) = k < sections.length ? sections[k] : (0.3, 0.6);
          beamDepthM = math.max(beamDepthM, bh);
        }
        final a = box.at(xs.reduce(math.min), topY);
        final b = box.at(xs.reduce(math.max), topY);
        final slabH = math.max(4.0, slabThicknessM * box.scale);
        final beamTop = a.dy - beamDepthM * box.scale / 2;
        final Rect slabBand =
            Rect.fromLTRB(a.dx, beamTop - slabH, b.dx, beamTop);
        canvas.drawRect(slabBand, Paint()..color = dim.op(0.16));
        solids.add(slabBand);
        _want(slabText, Offset(6, slabY), align: TextAlign.left);
      }
    }

    // The members, each with its own b×h.
    for (var i = 0; i < frame.members.length; i++) {
      final m = frame.members[i];
      final a = frame.nodes[m.i], b = frame.nodes[m.j];
      final vertical = (b.y - a.y).abs() > (b.x - a.x).abs();
      final (bw, bh) = i < sections.length ? sections[i] : (0.3, 0.6);
      final thickness = (vertical ? bw : bh) * box.scale;
      final pa = box.at(a.x, a.y), pb = box.at(b.x, b.y);
      final dir = pb - pa;
      final len = dir.distance;
      if (len < 1e-6) continue;
      final normal = Offset(-dir.dy / len, dir.dx / len) *
          (math.max(thickness, 3) / 2);
      final path = Path()
        ..moveTo(pa.dx + normal.dx, pa.dy + normal.dy)
        ..lineTo(pb.dx + normal.dx, pb.dy + normal.dy)
        ..lineTo(pb.dx - normal.dx, pb.dy - normal.dy)
        ..lineTo(pa.dx - normal.dx, pa.dy - normal.dy)
        ..close();
      final selected = i == selectedMember;
      canvas.drawPath(
        path,
        Paint()..color = (selected ? accent : ink).op(0.18),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = selected ? accent : ink
          ..strokeWidth = selected ? 2.0 : 1.0
          ..style = PaintingStyle.stroke,
      );
      solids.add(path.getBounds());

      // b×h on the member: written along a column and above a beam, so a
      // section is never mistaken for the panel it sits in. A column's number
      // goes on the side facing the frame's own middle, which is the side with
      // room: on the outside it collided with the height dimension.
      final mid = Offset((pa.dx + pb.dx) / 2, (pa.dy + pb.dy) / 2);
      final sizeText = '${_fmt(bw * 1000)}×${_fmt(bh * 1000)}';
      final centreX = box.at(
        frame.nodes.map((n) => n.x).reduce((a, b) => a + b) /
            frame.nodes.length,
        0,
      ).dx;
      if (vertical) {
        final side = mid.dx < centreX ? 1.0 : -1.0;
        _want(
          sizeText,
          Offset(
            mid.dx + side * (math.max(thickness, 3) / 2 + 12),
            mid.dy,
          ),
          color: selected ? accent : dim,
          size: 9,
          rotated: true,
        );
      } else {
        _want(
          sizeText,
          Offset(mid.dx, mid.dy - math.max(thickness, 3) / 2 - 8),
          color: selected ? accent : dim,
          size: 9,
        );
      }

      // The envelope on the member: the largest end moment it has to carry,
      // written at the end that carries it and just inside the member. At the
      // middle of the span it read as a sagging moment over the whole span,
      // which is the opposite of what a support moment is.
      final e = envelope?.of(i);
      if (e != null) {
        final useMax = e.maxM.abs() >= e.minM.abs();
        final at = useMax ? e.maxM : e.minM;
        final atJ = useMax ? e.maxMAtJ : !e.maxMAtJ;
        final end = atJ ? pb : pa;
        final other = atJ ? pa : pb;
        final dirToOther = (other - end) / math.max(len, 1e-6);
        // Outward normal: away from the frame's own middle, which for a beam is
        // up and for a column is to the side it sits on.
        var normal = Offset(-dirToOther.dy, dirToOther.dx);
        final frameMid = box.at(
          frame.nodes.map((n) => n.x).reduce((a, b) => a + b) /
              frame.nodes.length,
          frame.nodes.map((n) => n.y).reduce((a, b) => a + b) /
              frame.nodes.length,
        );
        if (vertical) {
          // A column's number goes on the side facing the frame's middle: on
          // the outside it runs off the edge of the drawing.
          if ((frameMid - mid).dx * normal.dx +
                  (frameMid - mid).dy * normal.dy <
              0) {
            normal = -normal;
          }
        } else if ((mid - frameMid).dx * normal.dx +
                (mid - frameMid).dy * normal.dy <
            0) {
          // A beam's goes above it, clear of the slab band.
          normal = -normal;
        }
        final at2 = end +
            dirToOther * math.min(len * 0.16, 60) +
            normal * (math.max(thickness, 3) / 2 + 10);
        _want(
          '${_fmt(at)} kN.m',
          at2,
          color: accent,
          size: 8.5,
        );
      }
    }

    // The joints, cast: the width of the columns meeting there by the depth of
    // the beams, so a beam runs into a column instead of through it. A square
    // of the widest member swallowed the whole top of the drawing.
    for (var i = 0; i < frame.nodes.length; i++) {
      final node = frame.nodes[i];
      final p = box.at(node.x, node.y);
      var widthM = 0.0, heightM = 0.0;
      for (var k = 0; k < frame.members.length; k++) {
        final m = frame.members[k];
        if (m.i != i && m.j != i) continue;
        final a = frame.nodes[m.i], b = frame.nodes[m.j];
        final verticalMember = (b.y - a.y).abs() > (b.x - a.x).abs();
        final (bw, bh) = k < sections.length ? sections[k] : (0.3, 0.6);
        if (verticalMember) {
          widthM = math.max(widthM, bw);
        } else {
          heightM = math.max(heightM, bh);
        }
      }
      final w = math.max(6.0, (widthM == 0 ? 0.25 : widthM) * box.scale);
      final hgt = math.max(6.0, (heightM == 0 ? 0.25 : heightM) * box.scale);
      // Cast, not printed: the joint takes the concrete's tone with an edge
      // round it. Filled solid it read as a black cap on the drawing.
      final jointRect = Rect.fromCenter(center: p, width: w, height: hgt);
      solids.add(jointRect);
      canvas.drawRect(
        jointRect,
        Paint()..color = (i == selectedNode ? accent : ink).op(0.55),
      );
      canvas.drawRect(
        jointRect,
        Paint()
          ..color = i == selectedNode ? accent : ink
          ..strokeWidth = 1
          ..style = PaintingStyle.stroke,
      );
      _support(canvas, p, node);
    }

    // The nodal loads.
    for (final load in frame.loads) {
      if (load.fx.abs() < 1e-9 && load.fy.abs() < 1e-9) continue;
      final node = frame.nodes[load.node];
      final p = box.at(node.x, node.y);
      final top = p.dy - 46;
      final paint = Paint()
        ..color = loadColor
        ..strokeWidth = 2.2;
      if (load.fy.abs() >= load.fx.abs()) {
        // A vertical load: the arrow points at the joint it acts on.
        canvas.drawLine(Offset(p.dx, top), Offset(p.dx, p.dy - 8), paint);
        canvas.drawPath(
          Path()
            ..moveTo(p.dx, p.dy - 4)
            ..lineTo(p.dx - 5, p.dy - 15)
            ..lineTo(p.dx + 5, p.dy - 15)
            ..close(),
          Paint()..color = loadColor,
        );
        _want(
          '${_fmt(load.fy.abs())} kN',
          Offset(p.dx, top - 8),
          color: loadColor,
        );
      } else {
        final left = load.fx > 0 ? p.dx - 46 : p.dx + 46;
        final tip = load.fx > 0 ? p.dx - 8 : p.dx + 8;
        canvas.drawLine(Offset(left, p.dy), Offset(tip, p.dy), paint);
        final dir = load.fx > 0 ? 1.0 : -1.0;
        canvas.drawPath(
          Path()
            ..moveTo(p.dx + dir * 4, p.dy)
            ..lineTo(p.dx + dir * 15, p.dy - 5)
            ..lineTo(p.dx + dir * 15, p.dy + 5)
            ..close(),
          Paint()..color = loadColor,
        );
        _want(
          '${_fmt(load.fx.abs())} kN',
          Offset(left, p.dy - 10),
          color: loadColor,
        );
      }
    }

    // The dimensions: the width and the height of the frame.
    if (frame.nodes.isNotEmpty) {
      final xs = frame.nodes.map((n) => n.x);
      final ys = frame.nodes.map((n) => n.y);
      final minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
      final minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
      final a = box.at(minX, minY), b = box.at(maxX, minY);
      final dimPaint = Paint()
        ..color = dim
        ..strokeWidth = 0.8;
      final dimY = b.dy + 30;
      canvas.drawLine(Offset(a.dx, dimY), Offset(b.dx, dimY), dimPaint);
      for (final x in [a.dx, b.dx]) {
        canvas.drawLine(Offset(x, dimY - 4), Offset(x, dimY + 4), dimPaint);
      }
      _want('${_fmt(maxX - minX)} m', Offset((a.dx + b.dx) / 2, dimY + 10));
      final c = box.at(minX, maxY);
      canvas.drawLine(Offset(c.dx - 30, c.dy), Offset(c.dx - 30, a.dy), dimPaint);
      for (final y in [c.dy, a.dy]) {
        canvas.drawLine(Offset(c.dx - 34, y), Offset(c.dx - 26, y), dimPaint);
      }
      _want(
        '${_fmt(maxY - minY)} m',
        Offset(c.dx - 40, (c.dy + a.dy) / 2),
        align: TextAlign.right,
      );
    }

    // What the numbers stand on: the cases, and the one that governs.
    if (noteText != null) {
      _want(
        noteText,
        Offset(size.width - 6, noteY),
        align: TextAlign.right,
        color: accent,
        size: 9,
      );
    }

    // Every label the drawing wanted, placed against the concrete and against
    // each other, and printed where it landed.
    _paintLabels(canvas, size);
  }

  void _support(Canvas canvas, Offset p, FrameNode node) {
    final paint = Paint()..color = ink;
    final hatch = Paint()
      ..color = dim
      ..strokeWidth = 1;
    if (node.fixX && node.fixY && node.fixR) {
      // Fixed: a block with hatching behind it.
      canvas.drawRect(Rect.fromLTWH(p.dx - 4, p.dy + 2, 8, 16), paint);
      for (var i = -6; i < 18; i += 6) {
        canvas.drawLine(
          Offset(p.dx - 12, p.dy + 2 + i.toDouble()),
          Offset(p.dx - 4, p.dy + 8 + i.toDouble()),
          hatch,
        );
      }
      return;
    }
    if (!node.fixX && !node.fixY) return;
    // Pinned or on rollers: a triangle, with two circles under a roller.
    final path = Path()
      ..moveTo(p.dx, p.dy + 2)
      ..lineTo(p.dx - 9, p.dy + 18)
      ..lineTo(p.dx + 9, p.dy + 18)
      ..close();
    canvas.drawPath(path, paint);
    if (node.fixY && !node.fixX) {
      canvas.drawCircle(Offset(p.dx - 4, p.dy + 21), 2.6, paint);
      canvas.drawCircle(Offset(p.dx + 4, p.dy + 21), 2.6, paint);
    }
  }

  @override
  bool shouldRepaint(covariant FrameSectionPainter old) =>
      old.frame != frame ||
      old.envelope != envelope ||
      old.sections != sections ||
      old.selectedMember != selectedMember ||
      old.selectedNode != selectedNode ||
      old.t != t;
}
