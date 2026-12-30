import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../engine/input/tools/aggregate_iso_geometry.dart';
import '../theme/tokens.dart';
import 'draw_utils.dart';
import 'text_direction.dart';
import 'drawing_words.dart';

/// The aggregate, drawn: the grains in isometric beside a cube of known size.
///
/// The decision this serves, in one line: a grain of the chosen nominal size
/// against a 20 mm cube, so the engineer sees the proportion instead of reading
/// a number and imagining it. It claims nothing else - not a grading curve, not
/// a shape the supplier will deliver - and the size stays his to type, because
/// the code prints no grade list.
///
/// The geometry is the engine's (`aggregate_iso_geometry.dart`): the projection,
/// the cube's own corners and edges, the grain's outline and the count that goes
/// with a size. This file only puts it on a canvas.
class AggregateIsoPainter extends CustomPainter {
  AggregateIsoPainter({
    required this.sizeMm,
    required this.angular,
    required this.t,
    this.labelStyle,
  });

  final double sizeMm;

  /// Crushed (sharp, uneven) or rounded (gravel).
  final bool angular;
  final AppTokens t;

  /// The face the labels are set in, from the caller's theme.
  ///
  /// The painter has no widget tree and so no theme to read one from. Leaving
  /// the family to the platform default drew every Latin label - `20 mm`, the
  /// size the picture is about - as a row of boxes in any environment whose
  /// default face is the test one, and a fallback list does not save it: the
  /// default face claims every glyph, so the fallback is never reached.
  final TextStyle? labelStyle;

  /// The reference cube's side, mm. It is a 20 mm grain's size on purpose: one
  /// glance says whether the chosen grain is bigger or smaller than the size
  /// most mixes are called at.
  static const double referenceMm = 20;

  int _seed = 1;

  @override
  void paint(Canvas canvas, Size size) {
    // One scale for the whole picture, chosen so the heap and the cube both
    // fit their own half of it. The comparison the picture exists for is a
    // comparison of sizes, and it survives the scene being made smaller; a heap
    // drawn at a scale that runs into the cube does not.
    final count = grainCountFor(sizeMm, referenceMm: referenceMm);
    final perRow = math.max(1, math.sqrt(count * 1.2).ceil());
    final rows = (count / perRow).ceil();
    final stepX = sizeMm * 1.15;
    final stepY = sizeMm * 0.78;
    final scale = math.min(
      math.min(size.width * 0.26 / referenceMm, size.height * 0.42 / referenceMm),
      math.min(
        size.width * 0.50 / math.max(1.0, perRow * stepX),
        size.height * 0.62 / math.max(1.0, rows * stepY),
      ),
    );

    // The ground line: the cube and the grains stand on the same plane, or the
    // comparison the picture exists for is a comparison of two drawings.
    canvas.drawLine(
      Offset(size.width * 0.08, size.height * 0.82),
      Offset(size.width * 0.92, size.height * 0.82),
      Paint()
        ..color = t.muted.withValues(alpha: 0.45)
        ..strokeWidth = 1,
    );

    _drawCube(canvas, size, scale);
    _drawGrains(canvas, size, scale, count, perRow, rows);

    _label(
      canvas,
      // The unit keeps its own direction inside the Arabic line: without
      // the isolate the size prints `mm 20`, which reads as a unit in front of
      // its own number.
      _unitRun(trf('reference cube {0} mm', [referenceMm.toStringAsFixed(0)])),
      Offset(size.width * 0.16, size.height * 0.90),
      size.width * 0.45,
    );
    _label(
      canvas,
      _unitRun(trf('grain {0} mm', [sizeMm.toStringAsFixed(0)])),
      Offset(size.width * 0.62, size.height * 0.90),
      size.width * 0.38,
    );
  }

  void _drawCube(Canvas canvas, Size size, double scale) {
    // The cube's lowest corner lands on the floor line, not its back corner.
    final origin = IsoPoint(
      size.width * 0.66,
      size.height * 0.80 - referenceMm * scale,
    );
    final corners = [
      for (final c in cubeCorners(referenceMm))
        project(c, scale: scale, origin: origin),
    ];

    // Three tones, one per visible face. A cube drawn in one colour reads as a
    // flat hexagon, and the whole picture is a comparison of volumes: the reader
    // has to see a cube before he can see a grain against it.
    final tones = [
      t.text.withValues(alpha: 0.06),
      t.text.withValues(alpha: 0.13),
      t.text.withValues(alpha: 0.22),
    ];
    final edge = Paint()
      ..color = t.text.withValues(alpha: 0.65)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    var face = 0;
    for (final f in cubeVisibleFaces) {
      final facePaint = Paint()..color = tones[face % tones.length];
      face++;
      final path = Path()..moveTo(corners[f.first].x, corners[f.first].y);
      for (final i in f.skip(1)) {
        path.lineTo(corners[i].x, corners[i].y);
      }
      path.close();
      canvas.drawPath(path, facePaint);
      canvas.drawPath(path, edge);
      facePaint.color = tones[face % tones.length];
    }
    for (final e in cubeEdges) {
      canvas.drawLine(
        Offset(corners[e[0]].x, corners[e[0]].y),
        Offset(corners[e[1]].x, corners[e[1]].y),
        edge,
      );
    }
  }

  void _drawGrains(
    Canvas canvas,
    Size size,
    double scale,
    int count,
    int perRow,
    int rows,
  ) {
    if (count <= 0) return;
    // A heap in near-equal rows: every grain is drawn, because the count is
    // half the point - a smaller size means more grains in the same volume.
    final cx = size.width * 0.28;
    final baseY = size.height * 0.80;
    var placed = 0;
    for (var row = 0; row < rows && placed < count; row++) {
      final inRow = math.min(count - placed, perRow);
      for (var i = 0; i < inRow; i++) {
        final dx = (i - (inRow - 1) / 2) * sizeMm * 1.15 * scale;
        final dy = -row * sizeMm * 0.78 * scale;
        _drawGrain(canvas, Offset(cx + dx, baseY + dy), scale);
        placed++;
      }
    }
  }

  void _drawGrain(Canvas canvas, Offset at, double scale) {
    final g = grain(
      sizeMm: sizeMm,
      at: IsoVec(0, 0, 0),
      angular: angular,
      seed: _seed++,
    );
    final path = Path();
    for (var k = 0; k < g.outline.length; k++) {
      final p = project(
        IsoVec(g.outline[k].x, g.outline[k].y, 0),
        scale: scale,
        origin: IsoPoint(at.dx, at.dy),
      );
      if (k == 0) {
        path.moveTo(p.x, p.y);
      } else {
        path.lineTo(p.x, p.y);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = t.blue.withValues(alpha: 0.16));
    canvas.drawPath(
      path,
      Paint()
        ..color = t.text.withValues(alpha: 0.75)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );
    final facet = Path();
    for (var k = 0; k < g.facet.length; k++) {
      final p = project(
        g.facet[k],
        scale: scale,
        origin: IsoPoint(at.dx, at.dy),
      );
      if (k == 0) {
        facet.moveTo(p.x, p.y);
      } else {
        facet.lineTo(p.x, p.y);
      }
    }
    facet.close();
    canvas.drawPath(facet, Paint()..color = t.blue.withValues(alpha: 0.30));
  }

  /// A size and its unit are one run, or the unit prints in front of its own
  /// number: in a right-to-left line the neutral space between `20` and `mm`
  /// takes the paragraph's direction, and the pair comes out `mm 20`. The
  /// dictionary's own isolates wrap the number alone, which is the same fault
  /// one step along.
  String _unitRun(String s) => s.replaceAllMapped(
    RegExp(r'([0-9][0-9.,]*\s[A-Za-z]+)'),
    (Match m) => '\u2066${m[1]}\u2069',
  );

  void _label(Canvas canvas, String text, Offset at, double maxWidth) {
    final TextStyle base = arabicReady(labelStyle);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: base.copyWith(
          // The Arabic face is a fallback on whatever family the theme names:
          // a label is Arabic with a Latin size inside it, and the chain picks
          // per glyph.
          fontFamilyFallback: <String>[
            ...?base.fontFamilyFallback,
            'NotoSansArabic',
          ],
          color: t.muted,
          fontSize: 10,
        ),
      ),
      // The direction is the text's own: the label is Arabic with a Latin size
      // in it, and forcing left to right printed the word backwards.
      textDirection: directionOf(text),
    )..layout(maxWidth: maxWidth);
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(covariant AggregateIsoPainter old) =>
      old.sizeMm != sizeMm || old.angular != angular || old.t != t;
}
