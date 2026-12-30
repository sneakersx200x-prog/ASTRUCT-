/// The member and the numbers it carries, drawn.
///
/// Three drawings live here, and each one is a drawing of a number the engine
/// produced rather than a chart of a sample:
///
///  * [BeamForcePainter] - the beam as it stands: its supports, the load at the
///    place the reader put it, and the shear and moment diagrams underneath with
///    the governing values written where they happen.
///  * [TrussForcePainter] - the truss with the axial force written on every
///    member, tension and compression in two colours.
///  * [MemberInfluencePainter] - one member's influence line over the chord the
///    unit load walks along, with the load's own position marked on it.
///
/// None of them computes a value. The stations, the extremes, the forces and the
/// positions all arrive from `engine/design/frame/`; these classes decide what a
/// drawing needs beyond a polyline - the axis it is measured from, the member it
/// belongs to, and the number that matters written where it happens.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/frame/beam_model.dart';
import '../engine/design/frame/beam_solver.dart';
import '../engine/design/frame/influence_line.dart';
import '../engine/design/frame/truss_model.dart';
import '../engine/design/frame/truss_solver.dart';
import '../theme/tokens.dart';
import 'drawing_words.dart';

/// The smallest a number is set at, in points on the drawing.
const double kForceMinTextPt = 7;

/// A number as the drawings write it: no trailing zeros, and small values keep
/// the digit that makes them readable.
String forceNumber(double v) {
  final double a = v.abs();
  if (a < 1e-9) return '0';
  if (a >= 1000) return v.toStringAsFixed(0);
  if (a >= 100) return v.toStringAsFixed(1);
  if (a >= 1) return v.toStringAsFixed(2);
  return v.toStringAsFixed(3);
}

class BeamForcePainter extends CustomPainter {
  BeamForcePainter({
    required this.t,
    required this.model,
    required this.solution,
    required this.diagram,
    required this.loadText,
    this.beamTitle,
    this.shearTitle,
    this.momentTitle,
    this.labelStyle,
  });

  final AppTokens t;
  final BeamModel model;
  final BeamSolution solution;
  final BeamDiagram diagram;

  /// The load as the sheet names it, already in the reader's language: the
  /// painter takes words, it does not translate them.
  final String loadText;
  final String? beamTitle;
  final String? shearTitle;
  final String? momentTitle;

  final TextStyle? labelStyle;

  Color get ink => t.text;
  Color get dim => t.muted;

  TextStyle _style(Color color, double size) =>
      arabicReady(labelStyle ?? const TextStyle(fontFamily: 'Inter', fontSize: 9))
          .copyWith(color: color, fontSize: math.max(size, kForceMinTextPt));

  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    TextAlign align = TextAlign.center,
    Color? color,
    double size = 8.5,
    bool halo = false,
  }) {
    final TextStyle style = _style(color ?? dim, size);
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final double dx = align == TextAlign.left
        ? anchor.dx
        : (align == TextAlign.right ? anchor.dx - tp.width : anchor.dx - tp.width / 2);
    final Offset at = Offset(dx, anchor.dy - tp.height / 2);
    if (halo) {
      canvas.drawRect(
        Rect.fromLTWH(at.dx - 2, at.dy - 1, tp.width + 4, tp.height + 2),
        Paint()..color = t.surface,
      );
    }
    tp.paint(canvas, at);
  }

  /// A support, drawn as what it is: a triangle for a pin, the same on rollers,
  /// and a hatched block for a fixed end.
  void _support(Canvas canvas, double x, double y, SupportKind kind) {
    final Paint p = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    if (kind == SupportKind.fixed) {
      canvas.drawLine(Offset(x, y - 10), Offset(x, y + 10), p..strokeWidth = 2.0);
      for (var i = 0; i < 5; i++) {
        final double yy = y - 9 + i * 4.5;
        canvas.drawLine(Offset(x, yy), Offset(x - 5, yy + 4), p..strokeWidth = 0.8);
      }
      return;
    }
    final Path tri = Path()
      ..moveTo(x, y)
      ..lineTo(x - 5, y + 9)
      ..lineTo(x + 5, y + 9)
      ..close();
    canvas.drawPath(tri, p);
    if (kind == SupportKind.roller) {
      canvas.drawCircle(Offset(x - 2.6, y + 11), 1.8, p);
      canvas.drawCircle(Offset(x + 2.6, y + 11), 1.8, p);
    }
  }

  /// The load, in the shape the reader chose: an arrow for a point load, a
  /// trapezium of arrows for an intensity, a couple for an applied moment.
  void _load(Canvas canvas, double baseY, double Function(double) xPix) {
    final Paint arrow = Paint()
      ..color = t.rose
      ..strokeWidth = 1.3;
    for (final BeamLoad l in model.loads) {
      switch (l.kind) {
        case LoadKind.point:
          final double x = xPix(l.x1);
          final double top = baseY - 30;
          canvas.drawLine(Offset(x, top), Offset(x, baseY), arrow);
          canvas.drawPath(
            Path()
              ..moveTo(x, baseY)
              ..lineTo(x - 3.4, baseY - 7)
              ..lineTo(x + 3.4, baseY - 7)
              ..close(),
            Paint()..color = t.rose,
          );
          _text(canvas, loadText, Offset(x, top - 7), color: ink, size: 8.5, halo: true);
        case LoadKind.distributed:
          final double xa = xPix(l.x1), xb = xPix(l.x2);
          final double top = baseY - 26;
          canvas.drawRect(
            Rect.fromLTRB(xa, top, xb, top + 5),
            Paint()..color = t.rose.withValues(alpha: 0.25),
          );
          canvas.drawLine(Offset(xa, top), Offset(xb, top), arrow);
          final int n = math.max(2, ((xb - xa) / 16).round());
          for (var i = 0; i <= n; i++) {
            final double x = xa + (xb - xa) * i / n;
            canvas.drawLine(Offset(x, top + 5), Offset(x, baseY), arrow);
            canvas.drawPath(
              Path()
                ..moveTo(x, baseY)
                ..lineTo(x - 2.6, baseY - 5)
                ..lineTo(x + 2.6, baseY - 5)
                ..close(),
              Paint()..color = t.rose,
            );
          }
          _text(canvas, loadText, Offset((xa + xb) / 2, top - 7),
              color: ink, size: 8.5, halo: true);
        case LoadKind.moment:
          final double x = xPix(l.x1);
          final Rect r = Rect.fromCircle(center: Offset(x, baseY - 13), radius: 11);
          canvas.drawArc(r, math.pi * 0.25, math.pi * 1.4, false, arrow);
          canvas.drawPath(
            Path()
              ..moveTo(x + 11, baseY - 15)
              ..lineTo(x + 5, baseY - 17)
              ..lineTo(x + 8, baseY - 11)
              ..close(),
            Paint()..color = t.rose,
          );
          _text(canvas, loadText, Offset(x, baseY - 32), color: ink, size: 8.5, halo: true);
      }
    }
  }

  /// One diagram, drawn in its own band: the axis, the polyline of stations, the
  /// fill down to the axis, and the two governing numbers written at their
  /// places.
  void _diagramBand(
    Canvas canvas,
    Rect band,
    List<BeamStation> stations,
    double Function(BeamStation) value,
    double maxV,
    double minV,
    double xAtMax,
    double xAtMin,
    String? title,
    String unit,
    double Function(double) xPix,
    double span,
  ) {
    final double peak = math.max(maxV.abs(), minV.abs());
    // The band's own title sits in a strip above the diagram, and the diagram
    // is drawn in what is left. The strip is why the governing value at the
    // left end no longer lands on the words that name the band: the two were
    // written in the same corner, and a number on top of a word is neither.
    final Rect inner = Rect.fromLTRB(band.left, band.top + 12, band.right, band.bottom);
    final double zeroY = inner.center.dy;
    final double half = math.max(inner.height / 2 - 8, 6);
    double yPix(double v) => peak < 1e-12 ? zeroY : zeroY - (v / peak) * half;

    final Paint axis = Paint()
      ..color = dim
      ..strokeWidth = 0.8;
    canvas.drawLine(Offset(inner.left, zeroY), Offset(inner.right, zeroY), axis);

    if (stations.isNotEmpty) {
      final Path line = Path();
      final Path fill = Path()..moveTo(xPix(stations.first.x), zeroY);
      for (var i = 0; i < stations.length; i++) {
        final double px = xPix(stations[i].x);
        final double py = yPix(value(stations[i]));
        if (i == 0) {
          line.moveTo(px, py);
        } else {
          line.lineTo(px, py);
        }
        fill.lineTo(px, py);
      }
      fill.lineTo(xPix(stations.last.x), zeroY);
      fill.close();
      canvas.drawPath(fill, Paint()..color = t.blue.withValues(alpha: 0.10));
      canvas.drawPath(
        line,
        Paint()
          ..color = t.blue
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke,
      );
    }

    // The two numbers a designer carries away: the extreme each way, with the
    // place it happens. A diagram without them is a shape.
    //
    // The place is read off the stations the band was drawn from, not passed in:
    // the shear's two extremes are the two ends of a jump, and the caller gave
    // the same station for both, so the two numbers were written on top of each
    // other at the right-hand end. The station that holds each value is the
    // station it belongs to.
    double placeOf(double v) {
      if (stations.isEmpty) return 0;
      var best = stations.first;
      for (final BeamStation s in stations) {
        if ((value(s) - v).abs() < (value(best) - v).abs()) best = s;
      }
      return best.x;
    }

    final double xMax = stations.isEmpty ? xAtMax : placeOf(maxV);
    final double xMin = stations.isEmpty ? xAtMin : placeOf(minV);
    // Two numbers on one pixel are one number over another; the second is left
    // to the table rather than printed twice in the same place.
    final bool samePlace = (xPix(xMax) - xPix(xMin)).abs() < 10;
    var drawn = 0;
    for (final (double v, double x) in <(double, double)>[(maxV, xMax), (minV, xMin)]) {
      if (v.abs() < 1e-9) continue;
      if (drawn > 0 && samePlace) continue;
      drawn++;
      final double px = xPix(x).clamp(inner.left + 14, inner.right - 14).toDouble();
      final double py = yPix(v);
      canvas.drawCircle(Offset(px, py), 1.6, Paint()..color = t.blue);
      // Kept inside the band: a value written past the band's own edge is a
      // value cut in half by the panel under it.
      final double labelY = (v >= 0 ? py - 8 : py + 8)
          .clamp(inner.top + 7, inner.bottom - 5)
          .toDouble();
      _text(
        canvas,
        '${forceNumber(v)} $unit',
        Offset(px, labelY),
        color: ink,
        size: 8.5,
        halo: true,
      );
    }

    if (title != null) {
      _text(canvas, title, Offset(band.left, band.top + 2),
          align: TextAlign.left, color: ink, size: 9);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    const double pad = 10;
    final double span = model.length;
    if (span <= 0) return;
    final Rect plot = Rect.fromLTRB(pad + 12, pad, size.width - pad - 12, size.height - pad);
    double xPix(double x) => plot.left + (x / span) * plot.width;

    // The three bands: the beam on top, then the shear, then the moment. The
    // beam gets the most room because the load is drawn on it.
    final double beamBand = plot.height * 0.40;
    final double diagBand = (plot.height - beamBand) / 2;
    final Rect beamRect = Rect.fromLTWH(plot.left, plot.top, plot.width, beamBand);
    final Rect shearRect = Rect.fromLTWH(plot.left, beamRect.bottom, plot.width, diagBand);
    final Rect momentRect = Rect.fromLTWH(plot.left, shearRect.bottom, plot.width, diagBand);

    final double beamY = beamRect.top + beamBand * 0.62;
    if (beamTitle != null) {
      _text(canvas, beamTitle!, Offset(beamRect.left, beamRect.top + 2),
          align: TextAlign.left, color: ink, size: 9);
    }
    canvas.drawLine(
      Offset(beamRect.left, beamY),
      Offset(beamRect.right, beamY),
      Paint()
        ..color = ink
        ..strokeWidth = 2.4,
    );

    for (var i = 0; i < model.supportPositions.length; i++) {
      final List<SupportKind> kinds = model.supports.whereType<SupportKind>().toList();
      final SupportKind kind = i < kinds.length ? kinds[i] : SupportKind.roller;
      _support(canvas, xPix(model.supportPositions[i]), beamY, kind);
    }

    _load(canvas, beamY, xPix);

    // The span, dimensioned under the beam: a drawing without its length on it
    // is a shape.
    final double dimY = beamRect.bottom - 8;
    canvas.drawLine(Offset(beamRect.left, dimY), Offset(beamRect.right, dimY),
        Paint()
          ..color = dim
          ..strokeWidth = 0.7);
    _text(canvas, '${forceNumber(span)} m', Offset(beamRect.center.dx, dimY - 6),
        color: ink, size: 8.5, halo: true);

    _diagramBand(
      canvas,
      shearRect,
      diagram.stations,
      (BeamStation s) => s.q,
      diagram.maxQ,
      diagram.minQ,
      diagram.stations.isEmpty ? 0 : diagram.xAtMaxAbsQ,
      diagram.stations.isEmpty ? 0 : diagram.xAtMaxAbsQ,
      shearTitle,
      'kN',
      xPix,
      span,
    );
    _diagramBand(
      canvas,
      momentRect,
      diagram.stations,
      (BeamStation s) => s.m,
      diagram.maxM,
      diagram.minM,
      diagram.xAtMaxM,
      diagram.xAtMinM,
      momentTitle,
      'kN·m',
      xPix,
      span,
    );

  }

  @override
  bool shouldRepaint(covariant BeamForcePainter old) =>
      old.model != model ||
      old.solution != solution ||
      old.diagram != diagram ||
      old.loadText != loadText ||
      old.t != t;
}

/// The truss with its axial force on every member.
class TrussForcePainter extends CustomPainter {
  TrussForcePainter({
    required this.t,
    required this.model,
    required this.solution,
    required this.loadText,
    this.title,
    this.selectedMember,
    this.labelStyle,
    this.tensionWord,
    this.compressionWord,
  });

  final AppTokens t;
  final TrussModel model;
  final TrussSolution solution;
  final String loadText;
  final String? title;

  /// The member whose influence line the screen is showing, drawn thicker.
  final String? selectedMember;
  final TextStyle? labelStyle;
  final String? tensionWord;
  final String? compressionWord;

  Color get ink => t.text;
  Color get dim => t.muted;

  TextStyle _style(Color color, double size) =>
      arabicReady(labelStyle ?? const TextStyle(fontFamily: 'Inter', fontSize: 9))
          .copyWith(color: color, fontSize: math.max(size, kForceMinTextPt));

  void _text(Canvas canvas, String text, Offset anchor,
      {TextAlign align = TextAlign.center, Color? color, double size = 8, bool halo = false}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: _style(color ?? dim, size)),
      textDirection: TextDirection.ltr,
    )..layout();
    final double dx = align == TextAlign.left
        ? anchor.dx
        : (align == TextAlign.right ? anchor.dx - tp.width : anchor.dx - tp.width / 2);
    final Offset at = Offset(dx, anchor.dy - tp.height / 2);
    if (halo) {
      canvas.drawRect(
        Rect.fromLTWH(at.dx - 2, at.dy - 1, tp.width + 4, tp.height + 2),
        Paint()..color = t.surface,
      );
    }
    tp.paint(canvas, at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (model.joints.isEmpty) return;
    const double pad = 14;
    var minX = double.infinity, maxX = double.negativeInfinity;
    var minY = double.infinity, maxY = double.negativeInfinity;
    for (final TrussJoint j in model.joints) {
      minX = math.min(minX, j.x);
      maxX = math.max(maxX, j.x);
      minY = math.min(minY, j.y);
      maxY = math.max(maxY, j.y);
    }
    final double w = math.max(maxX - minX, 1e-6);
    final double h = math.max(maxY - minY, 1e-6);
    final Rect plot = Rect.fromLTRB(pad + 24, pad + 18, size.width - pad - 24, size.height - pad - 22);
    // One scale for both axes, so the truss keeps its shape: a member's slope is
    // part of what the drawing says.
    final double k = math.min(plot.width / w, plot.height / h);
    final double ox = plot.left + (plot.width - w * k) / 2;
    final double oy = plot.bottom - (plot.height - h * k) / 2;
    Offset at(TrussJoint j) => Offset(ox + (j.x - minX) * k, oy - (j.y - minY) * k);

    if (title != null) {
      _text(canvas, title!, Offset(plot.left, plot.top - 10), align: TextAlign.left,
          color: ink, size: 9);
    }

    // The members first, then the joints on top of them: a member's line runs
    // under its joint, which is how a truss is drawn.
    for (var i = 0; i < model.members.length; i++) {
      final TrussMember m = model.members[i];
      final double n = i < solution.memberForces.length ? solution.memberForces[i] : 0;
      final bool tension = n >= 0;
      final bool selected = selectedMember != null && m.label == selectedMember;
      canvas.drawLine(
        at(model.joints[m.i]),
        at(model.joints[m.j]),
        Paint()
          ..color = selected ? t.violet : (tension ? t.blue : t.rose)
          ..strokeWidth = selected ? 3.2 : 1.6,
      );
      final Offset mid = Offset(
        (at(model.joints[m.i]).dx + at(model.joints[m.j]).dx) / 2,
        (at(model.joints[m.i]).dy + at(model.joints[m.j]).dy) / 2,
      );
      // The force, written on the member: the number the member was designed
      // for, not a legend under the drawing.
      _text(canvas, forceNumber(n), mid, color: ink, size: 8, halo: true);
    }

    for (final TrussJoint j in model.joints) {
      canvas.drawCircle(at(j), 2.2, Paint()..color = ink);
    }

    for (final MapEntry<int, TrussSupport> e in model.supports.entries) {
      final Offset p = at(model.joints[e.key]);
      final Paint sp = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      final Path tri = Path()
        ..moveTo(p.dx, p.dy + 3)
        ..lineTo(p.dx - 5, p.dy + 12)
        ..lineTo(p.dx + 5, p.dy + 12)
        ..close();
      canvas.drawPath(tri, sp);
      if (e.value == TrussSupport.roller) {
        canvas.drawCircle(Offset(p.dx - 2.6, p.dy + 14), 1.8, sp);
        canvas.drawCircle(Offset(p.dx + 2.6, p.dy + 14), 1.8, sp);
      }
    }

    // The load, at the joint it stands on.
    for (final MapEntry<int, (double, double)> e in model.loads.entries) {
      final Offset p = at(model.joints[e.key]);
      final (double fx, double fy) = e.value;
      final double scale = math.max(math.sqrt(fx * fx + fy * fy), 1e-9);
      final Offset dir = Offset(fx / scale, -fy / scale);
      final Offset tip = p + dir * 24;
      canvas.drawLine(p, tip, Paint()
        ..color = t.rose
        ..strokeWidth = 1.4);
      _text(canvas, loadText, tip + dir * 8, color: ink, size: 8.5, halo: true);
    }

    // What the two colours mean, once, in the reader's words.
    if (tensionWord != null || compressionWord != null) {
      final double y = size.height - 8;
      if (tensionWord != null) {
        _text(canvas, tensionWord!, Offset(plot.left + 4, y), align: TextAlign.left,
            color: t.blue, size: 8);
      }
      if (compressionWord != null) {
        _text(canvas, compressionWord!, Offset(plot.left + 90, y), align: TextAlign.left,
            color: t.rose, size: 8);
      }
    }
  }

  @override
  bool shouldRepaint(covariant TrussForcePainter old) =>
      old.model != model ||
      old.solution != solution ||
      old.selectedMember != selectedMember ||
      old.t != t;
}

/// One member's influence line over the chord the unit load walks along.
class MemberInfluencePainter extends CustomPainter {
  MemberInfluencePainter({
    required this.t,
    required this.line,
    required this.spanM,
    required this.unitLoadAtM,
    this.title,
    this.ordinateUnit = '',
    this.labelStyle,
  });

  final AppTokens t;
  final InfluenceLine line;
  final double spanM;

  /// Where the unit load stands now, in metres along the chord: the same number
  /// the slider moves, drawn where it is, so the line and the load are one
  /// picture.
  final double unitLoadAtM;
  final String? title;
  final String ordinateUnit;
  final TextStyle? labelStyle;

  Color get ink => t.text;
  Color get dim => t.muted;

  TextStyle _style(Color color, double size) =>
      arabicReady(labelStyle ?? const TextStyle(fontFamily: 'Inter', fontSize: 9))
          .copyWith(color: color, fontSize: math.max(size, kForceMinTextPt));

  void _text(Canvas canvas, String text, Offset anchor,
      {TextAlign align = TextAlign.center, Color? color, double size = 8.5, bool halo = false}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: _style(color ?? dim, size)),
      textDirection: TextDirection.ltr,
    )..layout();
    final double dx = align == TextAlign.left
        ? anchor.dx
        : (align == TextAlign.right ? anchor.dx - tp.width : anchor.dx - tp.width / 2);
    final Offset at = Offset(dx, anchor.dy - tp.height / 2);
    if (halo) {
      canvas.drawRect(
        Rect.fromLTWH(at.dx - 2, at.dy - 1, tp.width + 4, tp.height + 2),
        Paint()..color = t.surface,
      );
    }
    tp.paint(canvas, at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (spanM <= 0 || line.positions.isEmpty) return;
    const double pad = 12;
    final Rect plot = Rect.fromLTRB(pad + 30, pad + 18, size.width - pad - 30, size.height - 30);
    double xPix(double x) => plot.left + (x / spanM) * plot.width;

    var peak = 0.0;
    for (final double v in line.values) {
      peak = math.max(peak, v.abs());
    }
    if (peak < 1e-12) peak = 1;
    final double zeroY = plot.center.dy;
    final double half = plot.height / 2 - 10;
    double yPix(double v) => zeroY - (v / peak) * half;

    if (title != null) {
      _text(canvas, title!, Offset(plot.right, pad + 2), align: TextAlign.right,
          color: ink, size: 9);
    }

    // The chord the load walks on, and the axis the line is measured from.
    canvas.drawLine(Offset(plot.left, zeroY), Offset(plot.right, zeroY),
        Paint()
          ..color = ink
          ..strokeWidth = 1.0);

    final Path path = Path();
    for (var i = 0; i < line.positions.length; i++) {
      final Offset p = Offset(xPix(line.positions[i]), yPix(line.values[i]));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path, Paint()
      ..color = t.violet
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke);

    for (final (double x, double v) in <(double, double)>[
      (line.xAtMaxValue, line.maxValue),
      (line.xAtMinValue, line.minValue),
    ]) {
      if (v.abs() < 1e-9) continue;
      final double px = xPix(x), py = yPix(v);
      canvas.drawCircle(Offset(px, py), 1.8, Paint()..color = t.violet);
      _text(
        canvas,
        '${forceNumber(v)}${ordinateUnit.isEmpty ? '' : ' $ordinateUnit'}',
        Offset(px.clamp(plot.left + 18, plot.right - 18).toDouble(),
            v >= 0 ? py - 8 : py + 8),
        color: ink,
        size: 8.5,
        halo: true,
      );
    }

    // Where the load is now, drawn as a line through the whole height so the
    // reader can read the ordinate he is standing on.
    final double lx = xPix(unitLoadAtM.clamp(0.0, spanM).toDouble());
    canvas.drawLine(Offset(lx, plot.top), Offset(lx, plot.bottom),
        Paint()
          ..color = t.rose
          ..strokeWidth = 1.0);
    _text(canvas, '${forceNumber(unitLoadAtM)} m',
        Offset(lx.clamp(plot.left + 16, plot.right - 16).toDouble(),
        plot.bottom + 8), color: ink, size: 8, halo: true);
  }

  @override
  bool shouldRepaint(covariant MemberInfluencePainter old) =>
      old.line != line || old.spanM != spanM || old.unitLoadAtM != unitLoadAtM || old.t != t;
}
