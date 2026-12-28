// The beam's two charts, drawn from the engine's own functions.
//
// The numbers are beam_interaction.dart's: [flexureSamples] calls
// [BeamFlexureCurve.momentKNm] and [shearSamples] calls
// [BeamShearCurve.capacityKN], and nothing here recomputes either. Sampling a
// curve is calling the engine sixty times, not writing a formula sixty times -
// which is why the two are kept as top-level functions: a test compares the
// sample to the function it came from, so a chart that drifts from the curve
// fails instead of looking fine.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/beam/beam_interaction.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';

/// The flexure curve, from the minimum steel to the steel the section is full
/// at. Past that the curve turns over and the extra bars add nothing, so the
/// chart stops where the engine stops.
List<Offset> flexureSamples(BeamFlexureCurve curve, {int count = 60}) {
  final double from = curve.asMinMm2;
  final double to = curve.fullSteelMm2;
  if (!from.isFinite || !to.isFinite || to <= from) {
    return const <Offset>[];
  }
  return <Offset>[
    for (var i = 0; i <= count; i++)
      Offset(
        from + (to - from) * i / count,
        curve.momentKNm(from + (to - from) * i / count),
      ),
  ];
}

/// The shear curve over the spacings a beam is detailed at.
List<Offset> shearSamples(BeamShearCurve curve,
    {double fromMm = 75, double toMm = 300, int count = 45}) {
  if (!fromMm.isFinite || !toMm.isFinite || toMm <= fromMm) {
    return const <Offset>[];
  }
  return <Offset>[
    for (var i = 0; i <= count; i++)
      Offset(
        fromMm + (toMm - fromMm) * i / count,
        curve.capacityKN(fromMm + (toMm - fromMm) * i / count),
      ),
  ];
}

/// The moment the steel in a section carries, against the steel.
class BeamFlexureChart extends StatelessWidget {
  const BeamFlexureChart({super.key, required this.curve, this.point});

  final BeamFlexureCurve curve;

  /// The section the design produced, marked on its own curve.
  final BeamPoint? point;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return SizedBox(
      height: 190,
      child: CustomPaint(
        painter: _ChartPainter(
          samples: flexureSamples(curve),
          markers: <_Marker>[
            if (point != null)
              _Marker(Offset(point!.asMm2, point!.momentKNm), t.blue,
                  tr('the bottom steel')),
            _Marker(Offset(curve.asMinMm2, curve.momentAtMinSteelKNm), t.green,
                tr('As,min')),
            // The ceiling of the section itself: past x = d more steel adds
            // nothing, and a reader who is not told that reads the flat top as
            // the clause's limit rather than the geometry's.
            _Marker(Offset(curve.fullSteelMm2, curve.maxMomentKNm), t.fail,
                tr('x = d, the steel the section is full at')),
          ],
          xLabel: tr('As, mm2'),
          yLabel: tr('Mu, kN.m'),
          token: t,
        ),
        size: Size.infinite,
      ),
    );
  }
}

/// What the section carries against the stirrup spacing.
class BeamShearChart extends StatelessWidget {
  const BeamShearChart({
    super.key,
    required this.curve,
    required this.spacingMm,
    required this.demandKN,
  });

  final BeamShearCurve curve;

  /// The spacing the design details, marked on the curve.
  final double spacingMm;

  /// The shear the beam is asked to carry.
  final double demandKN;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return SizedBox(
      height: 190,
      child: CustomPaint(
        painter: _ChartPainter(
          samples: shearSamples(curve),
          markers: <_Marker>[
            if (spacingMm.isFinite)
              _Marker(Offset(spacingMm, curve.capacityKN(spacingMm)), t.blue,
                  tr('the spacing the design details')),
          ],
          lines: <_Line>[
            _Line(curve.concreteKN, t.green, tr('the concrete alone')),
            _Line(curve.ceilingKN, t.fail, tr('the ceiling of Eq 4-27')),
            _Line(demandKN, t.amber, tr('the shear the beam is asked to carry')),
          ],
          xLabel: tr('stirrup spacing, mm'),
          yLabel: tr('V, kN'),
          token: t,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _Marker {
  const _Marker(this.at, this.color, this.label);
  final Offset at;
  final Color color;

  /// Named on the chart: a curve that stops at a point and does not say why
  /// reads as a curve that is broken.
  final String label;
}

/// A horizontal line across the chart: a ceiling, a floor, a demand.
class _Line {
  const _Line(this.y, this.color, this.label);
  final double y;
  final Color color;
  final String label;
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.samples,
    required this.xLabel,
    required this.yLabel,
    required this.token,
    this.markers = const <_Marker>[],
    this.lines = const <_Line>[],
  });

  final List<Offset> samples;
  final List<_Marker> markers;
  final List<_Line> lines;
  final String xLabel;
  final String yLabel;
  final AppTokens token;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty || size.width <= 0 || size.height <= 0) return;

    const double leftPad = 46;
    const double bottomPad = 26;
    const double topPad = 8;
    const double rightPad = 10;
    final Rect plot = Rect.fromLTRB(
        leftPad, topPad, size.width - rightPad, size.height - bottomPad);
    if (plot.width <= 0 || plot.height <= 0) return;

    double minX = samples.first.dx;
    double maxX = samples.first.dx;
    double minY = samples.first.dy;
    double maxY = samples.first.dy;
    for (final Offset p in samples) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    for (final _Line l in lines) {
      minY = math.min(minY, l.y);
      maxY = math.max(maxY, l.y);
    }
    // A flat axis is not a chart: the two ends are pulled apart so a single
    // value is drawn as a line rather than as a division by zero.
    if (maxX - minX < 1e-9) {
      minX -= 1;
      maxX += 1;
    }
    if (maxY - minY < 1e-9) {
      minY -= 1;
      maxY += 1;
    }

    Offset at(Offset p) => Offset(
          plot.left + (p.dx - minX) / (maxX - minX) * plot.width,
          plot.bottom - (p.dy - minY) / (maxY - minY) * plot.height,
        );

    final Paint frame = Paint()
      ..color = token.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawRect(plot, frame);

    final Paint curvePaint = Paint()
      ..color = token.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final Path path = Path();
    for (var i = 0; i < samples.length; i++) {
      final Offset p = at(samples[i]);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path, curvePaint);

    for (final _Line l in lines) {
      final double y = at(Offset(minX, l.y)).dy;
      canvas.drawLine(
        Offset(plot.left, y),
        Offset(plot.right, y),
        Paint()
          ..color = l.color
          ..strokeWidth = 1.2,
      );
      // The label sits on the line at its right end, inside the frame.
      _text(canvas, l.label, Offset(plot.right - 150, y - 12),
          align: TextAlign.right, width: 148, color: l.color);
    }

    for (final _Marker m in markers) {
      final Offset p = at(m.at);
      canvas.drawCircle(p, 3.2, Paint()..color = m.color);
      // Above the point, and flipped to the left when the point is near the
      // right edge, so the label stays inside the frame.
      final bool flip = p.dx > plot.right - 90;
      _text(canvas, m.label,
          Offset(flip ? p.dx - 96 : p.dx + 5, p.dy - 13),
          align: flip ? TextAlign.right : TextAlign.left, width: 92, color: m.color);
    }

    _text(canvas, xLabel, Offset(plot.center.dx, size.height - 14),
        align: TextAlign.center, width: plot.width);
    _text(canvas, yLabel, Offset(2, plot.top - 2), align: TextAlign.left,
        width: leftPad * 2);
    _text(canvas, maxY.toStringAsFixed(0), Offset(2, plot.top),
        align: TextAlign.left, width: leftPad - 4);
    _text(canvas, minY.toStringAsFixed(0), Offset(2, plot.bottom - 12),
        align: TextAlign.left, width: leftPad - 4);
    _text(canvas, minX.toStringAsFixed(0), Offset(plot.left, plot.bottom + 2),
        align: TextAlign.left, width: 60);
    _text(canvas, maxX.toStringAsFixed(0),
        Offset(plot.right - 60, plot.bottom + 2),
        align: TextAlign.right, width: 60);
  }

  void _text(Canvas canvas, String text, Offset at,
      {required TextAlign align, required double width, Color? color}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color ?? token.muted, fontSize: 9),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: width);
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.samples != samples ||
      old.markers != markers ||
      old.lines != lines ||
      old.xLabel != xLabel ||
      old.yLabel != yLabel;
}
