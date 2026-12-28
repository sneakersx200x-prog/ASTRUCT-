// The plan, drawn from the model's own geometry.
//
// Nothing here is measured or assumed: the lines are the model's grid lines,
// the panels are the model's own panels, and a dot sits at each column's own
// coordinates. A drawing that places a column anywhere else would be a picture
// of another building, and the numbers on the screen are computed from these
// same coordinates.
import 'package:flutter/material.dart';

import '../engine/design/model/building_model.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';

class PlanDrawing extends StatelessWidget {
  const PlanDrawing({
    super.key,
    required this.model,
    this.off = const <String>{},
    this.height = 260,
  });

  final BuildingModel model;

  /// The columns taken off, as 'i,j' grid keys. A column that is off is drawn
  /// hollow: the picture has to show what the model holds, not what the grid
  /// would have held.
  final Set<String> off;

  final double height;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _PlanPainter(model, t, off),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _PlanPainter extends CustomPainter {
  _PlanPainter(this.m, this.t, this.off);

  final BuildingModel m;
  final AppTokens t;
  final Set<String> off;

  @override
  void paint(Canvas canvas, Size size) {
    final List<double> xs = m.xLines;
    final List<double> ys = m.yLines;
    final double w = m.widthM;
    final double d = m.depthM;
    if (xs.length < 2 || ys.length < 2 || w <= 0 || d <= 0) return;

    // One scale for both axes, so a 5 x 6 bay looks like a 5 x 6 bay.
    final double scale = (size.width - 24) / (w > d ? w : d);
    final double ox = (size.width - w * scale) / 2;
    final double oy = (size.height - d * scale) / 2;
    Offset at(double x, double y) => Offset(ox + x * scale, oy + (d - y) * scale);

    final Paint fill = Paint()
      ..color = t.text.withValues(alpha: 0.04)
      ..style = PaintingStyle.fill;
    final Paint line = Paint()
      ..color = t.blue.withValues(alpha: 0.55)
      ..strokeWidth = 1;

    for (int i = 0; i < xs.length - 1; i++) {
      for (int j = 0; j < ys.length - 1; j++) {
        canvas.drawRect(
          Rect.fromPoints(at(xs[i], ys[j]), at(xs[i + 1], ys[j + 1])),
          fill,
        );
      }
    }
    for (final double x in xs) {
      canvas.drawLine(at(x, 0), at(x, d), line);
    }
    for (final double y in ys) {
      canvas.drawLine(at(0, y), at(w, y), line);
    }

    final Paint dot = Paint()..color = t.text;
    final Paint ring = Paint()
      ..color = t.text.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final ColumnNode c in m.columns) {
      final Offset p = at(c.xM, c.yM);
      if (off.contains('${c.i},${c.j}')) {
        canvas.drawCircle(p, 4.5, ring);
      } else {
        canvas.drawCircle(p, 4.5, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PlanPainter old) =>
      old.m != m || old.t != t || old.off != off;
}
