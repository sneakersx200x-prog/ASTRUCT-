// A module's mark: the element it designs, drawn small enough for a list row.
//
// The rows carried a Material icon each - a folder for the projects, a grid for
// the footing - and a reader learned the shape of a menu, not the shape of the
// work. A section says what the page does: a slab is a strip with two layers of
// steel in it, a column is a square with four bars at its corners, a stair is
// its steps. The mark is drawn from the same vocabulary as the sheets, at 24
// pixels, and it is the module's own drawing rather than a picture of one.
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Which modules have a mark of their own. A module with no case here falls
/// back to its icon: a mark invented for a page whose element is not known is
/// a picture of nothing.
bool hasModuleMark(String id) => _kind(id) != _Mark.none;

/// The mark an id resolves to, by name, for the guard that no two launcher
/// tiles draw the same thing.
///
/// `walls_guide` carried the wall with a leader and a dot beside it: two enum
/// cases, two drawings, one element. The labels did the work the drawing was
/// supposed to do, and at 24 pixels the two tiles were the same picture. That
/// is a duplicate the eye found and no name would have: the guard below catches
/// a second id pointing at one mark, which is the other half of the same fault.
String moduleMarkName(String id) => _kind(id).name;

/// Every drawing the painter carries, so a case no tile resolves to - a drawing
/// nothing shows - is a test failure rather than dead weight.
List<String> get moduleMarkNames => <String>[
      for (final _Mark m in _Mark.values)
        if (m != _Mark.none) m.name,
    ];

enum _Mark {
  none,
  slab,
  beam,
  tieBeam,
  column,
  footing,
  pileCap,
  stair,
  hollow,
  wall,
  quake,
  frame,
  // The element modules that had an icon while their neighbours had a drawing:
  // two of them are elements the engine designs (a combined footing and a
  // crossed-beam slab), and the rest are pages whose subject is a shape.
  combined,
  panelled,
  influence,
  tank,
  wind,
  geotech,
  site,
  mix,
  loads,
  model3d,
  plan,
}

_Mark _kind(String id) {
  switch (id) {
    case 'slab':
      return _Mark.slab;
    case 'beams':
      return _Mark.beam;
    case 'tie_beams':
      return _Mark.tieBeam;
    case 'columns':
      return _Mark.column;
    case 'footings':
      return _Mark.footing;
    case 'pile_cap':
      return _Mark.pileCap;
    case 'stair':
      return _Mark.stair;
    case 'flat_slab':
      return _Mark.hollow;
    case 'walls':
      return _Mark.wall;
    case 'portal_frame':
      return _Mark.frame;
    case 'seismic':
      return _Mark.quake;
    case 'combined_footing':
      return _Mark.combined;
    case 'panelled':
      return _Mark.panelled;
    case 'influence':
      return _Mark.influence;
    case 'tank':
      return _Mark.tank;
    case 'wind':
      return _Mark.wind;
    case 'geotech':
      return _Mark.geotech;
    case 'site':
      return _Mark.site;
    case 'mix':
      return _Mark.mix;
    case 'loads':
      return _Mark.loads;
    case 'model3d':
      return _Mark.model3d;
    case 'plan':
      return _Mark.plan;
    default:
      return _Mark.none;
  }
}

class ModuleMarkPainter extends CustomPainter {
  const ModuleMarkPainter({
    required this.id,
    required this.ink,
    required this.steel,
    this.stroke = 1.3,
  });

  final String id;
  final Color ink;
  final Color steel;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = math.min(size.width, size.height);
    final Paint line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint bar = Paint()
      ..color = steel
      ..style = PaintingStyle.fill;
    final Paint solid = Paint()
      ..color = ink
      ..style = PaintingStyle.fill;
    void dot(double x, double y, [double r = 1.1]) =>
        canvas.drawCircle(Offset(x, y), r, bar);
    void rect(double l, double t, double r, double b) =>
        canvas.drawRect(Rect.fromLTRB(l, t, r, b), line);

    switch (_kind(id)) {
      case _Mark.slab:
        rect(2.5, 8, s - 2.5, 16);
        for (double x = 5.5; x < s - 3; x += 4.2) {
          dot(x, 10.6);
          dot(x, 13.4);
        }
      case _Mark.beam:
        // A beam is long: the row's whole width, shallow, with the slab it
        // carries hatched on its top face.
        rect(2.0, 10, s - 2.0, 15);
        for (double x = 4.5; x < s - 3; x += 3) {
          canvas.drawLine(Offset(x, 10), Offset(x + 1.4, 7.6), line);
        }
        dot(5.5, 12.5, 0.9);
        dot(s - 5.5, 12.5, 0.9);
      case _Mark.tieBeam:
        // A tie runs between two columns, and it is short and deep: the two
        // ends are the columns it ties.
        rect(1.5, 6, 5, s - 6);
        rect(s - 5, 6, s - 1.5, s - 6);
        rect(4.5, 10, s - 4.5, 15);
        dot(7, 12.5, 0.9);
        dot(s - 7, 12.5, 0.9);
      case _Mark.column:
        rect(6.5, 6.5, s - 6.5, s - 6.5);
        rect(8.6, 8.6, s - 8.6, s - 8.6);
        dot(7.6, 7.6, 1.2);
        dot(s - 7.6, 7.6, 1.2);
        dot(7.6, s - 7.6, 1.2);
        dot(s - 7.6, s - 7.6, 1.2);
      case _Mark.footing:
        // A pad footing stands on the ground: the base, the column on it, and
        // the ground line under it.
        rect(2.5, 11, s - 2.5, 17);
        rect(9, 4.5, s - 9, 11);
        canvas.drawLine(Offset(1.5, 19.5), Offset(s - 1.5, 19.5), line);
        dot(6, 14, 0.9);
        dot(s - 6, 14, 0.9);
      case _Mark.pileCap:
        // A pile cap is the cap and the piles under it: without the piles it
        // is the pad footing's drawing, and two rows read the same.
        rect(2.5, 8, s - 2.5, 15);
        rect(9.5, 3, s - 9.5, 8);
        for (final double x in <double>[6.5, 12, 17.5]) {
          canvas.drawLine(Offset(x, 15), Offset(x, s - 2.5), line);
        }
      case _Mark.stair:
        canvas.drawPath(
          Path()
            ..moveTo(3, s - 4)
            ..lineTo(8, s - 4)
            ..lineTo(8, s - 9)
            ..lineTo(13, s - 9)
            ..lineTo(13, s - 14)
            ..lineTo(18, s - 14)
            ..lineTo(18, s - 19)
            ..lineTo(s - 3, s - 19),
          line,
        );
      case _Mark.hollow:
        rect(2.5, 8, s - 2.5, 16);
        for (double x = 6; x < s - 3; x += 5) {
          canvas.drawCircle(Offset(x, 12), 1.9, line);
        }
      case _Mark.wall:
        // One wall, tall and thin, hatched - the element itself.
        rect(8, 2.5, s - 8, s - 2.5);
        for (double y = 5; y < s - 4; y += 3.2) {
          canvas.drawLine(Offset(8, y), Offset(s - 8, y + 2.2), line);
        }
      case _Mark.frame:
        canvas.drawPath(
          Path()
            ..moveTo(4, s - 3)
            ..lineTo(4, 7)
            ..lineTo(s - 4, 7)
            ..lineTo(s - 4, s - 3),
          line,
        );
        canvas.drawLine(Offset(1.5, s - 3), Offset(7, s - 3), line);
        canvas.drawLine(Offset(s - 7, s - 3), Offset(s - 1.5, s - 3), line);
      case _Mark.quake:
        // The ground moving under a base: a base with a zigzag running under
        // it. A portal frame is a structure; this is the action on one.
        rect(7, 3, s - 7, 10);
        canvas.drawPath(
          Path()
            ..moveTo(2, 14)
            ..lineTo(6, 17)
            ..lineTo(10, 13)
            ..lineTo(14, 17)
            ..lineTo(18, 13)
            ..lineTo(s - 2, 16),
          line,
        );
      case _Mark.combined:
        // Two columns on one footing: the shape that is not a pad. The footing
        // and the cap have their own marks, so this element having an icon was
        // the one difference a reader could see and not explain.
        rect(1.5, 12.5, 22.5, 18);
        rect(4.5, 4, 9.5, 12.5);
        rect(14.5, 4, 19.5, 12.5);
        canvas.drawLine(const Offset(1, 20.5), const Offset(23, 20.5), line);
      case _Mark.panelled:
        // Crossed beams: the bay, and two members crossing it. One runs
        // through and the other stops well clear of its face, which is what
        // "crossed" means - they meet at two levels, they do not join at one.
        // The gap is wider than the band: a break narrower than the member it
        // breaks reads as a joint, and at 24 pixels it disappears.
        rect(2.5, 2.5, 21.5, 21.5);
        canvas.drawRect(const Rect.fromLTRB(2.5, 10.7, 21.5, 13.3), solid);
        rect(10.7, 2.5, 13.3, 7.6);
        rect(10.7, 16.4, 13.3, 21.5);
      case _Mark.influence:
        // The influence line of a simple span is a TRIANGLE: the reaction rises
        // in a straight line from zero at one support to one at the other. An
        // arch reads as a bending moment or a deflection, which is a different
        // diagram about a different question.
        //
        // The member runs past both supports, and the supports stand under it:
        // a triangle alone reads as the letter delta, and the point of the mark
        // is that the triangle belongs to a beam.
        canvas.drawLine(const Offset(1.5, 20), const Offset(22.5, 20), line);
        canvas.drawPath(
          Path()
            ..moveTo(5, 20)
            ..lineTo(12, 5)
            ..lineTo(19, 20),
          line,
        );
        for (final double x in <double>[5, 19]) {
          canvas.drawPath(
            Path()
              ..moveTo(x - 2.4, 23)
              ..lineTo(x, 20)
              ..lineTo(x + 2.4, 23),
            line,
          );
        }
      case _Mark.tank:
        // The section: the walls, the water in them, and its level.
        rect(4, 4, 20, 20.5);
        canvas.drawPath(
          Path()
            ..moveTo(4, 11)
            ..lineTo(7.5, 9.8)
            ..lineTo(11.5, 11.4)
            ..lineTo(15.5, 9.8)
            ..lineTo(20, 11.2),
          line,
        );
        for (double x = 7; x < 18; x += 4.5) {
          canvas.drawLine(Offset(x, 14.5), Offset(x, 19), line);
        }
      case _Mark.wind:
        // Pressure on a face: arrows into a wall, which is what the page reads.
        rect(14.5, 3, 20, 21);
        for (final double y in <double>[7, 12, 17]) {
          canvas.drawLine(Offset(2.5, y), Offset(11.5, y), line);
          canvas.drawPath(
            Path()
              ..moveTo(9.4, y - 1.7)
              ..lineTo(11.6, y)
              ..lineTo(9.4, y + 1.7),
            line,
          );
        }
      case _Mark.geotech:
        // Two layers and one borehole: the ground, and the hole the report is
        // read from. The hatch went with the third layer - at 24 pixels a
        // hatch is a texture, and a texture is not information.
        canvas.drawLine(const Offset(3, 11), const Offset(21, 11), line);
        canvas.drawLine(const Offset(3, 17.5), const Offset(21, 17.5), line);
        canvas.drawLine(const Offset(12, 4), const Offset(12, 21.5), line);
        canvas.drawLine(const Offset(9.6, 4), const Offset(14.4, 4), line);
      case _Mark.site:
        // The plot with its boundary, and the pin that says where it is.
        // A plot with its two dimensions, and the pin on it: the ground the
        // wind and the seismic chapters are read from.
        rect(3, 9.5, 21, 21);
        canvas.drawCircle(const Offset(12, 4.5), 2.2, line);
        canvas.drawPath(
          Path()
            ..moveTo(9.9, 4.5)
            ..lineTo(12, 9.5)
            ..lineTo(14.1, 4.5),
          line,
        );
      case _Mark.mix:
        // The cubic metre, and the aggregate in it.
        rect(3.5, 5.5, 20.5, 20.5);
        for (final List<double> p in <List<double>>[
          <double>[6.5, 9],
          <double>[11, 8],
          <double>[15.5, 10.5],
          <double>[8, 14.5],
          <double>[13, 15],
          <double>[17.5, 17.5],
          <double>[9.5, 18],
        ]) {
          dot(p[0], p[1], 1.2);
        }
      case _Mark.loads:
        // The member, and the load coming down on it.
        canvas.drawLine(const Offset(2.5, 18), const Offset(21.5, 18), line);
        for (final double x in <double>[5.5, 10, 14.5, 19]) {
          canvas.drawLine(Offset(x, 4), Offset(x, 16), line);
          canvas.drawPath(
            Path()
              ..moveTo(x - 1.7, 14)
              ..lineTo(x, 16.2)
              ..lineTo(x + 1.7, 14),
            line,
          );
        }
      case _Mark.model3d:
        // The building seen from a corner: a box in axonometric, not a cube
        // symbol.
        rect(3.5, 8, 16, 20.5);
        canvas.drawPath(
          Path()
            ..moveTo(3.5, 8)
            ..lineTo(8, 3.5)
            ..lineTo(20.5, 3.5)
            ..lineTo(16, 8),
          line,
        );
        canvas.drawPath(
          Path()
            ..moveTo(16, 8)
            ..lineTo(20.5, 3.5)
            ..lineTo(20.5, 16)
            ..lineTo(16, 20.5),
          line,
        );
      case _Mark.plan:
        // The plan: bays, and the columns where they meet.
        rect(2.5, 3, 21.5, 21);
        canvas.drawLine(const Offset(8.8, 3), const Offset(8.8, 21), line);
        canvas.drawLine(const Offset(15.2, 3), const Offset(15.2, 21), line);
        canvas.drawLine(const Offset(2.5, 8.8), const Offset(21.5, 8.8), line);
        canvas.drawLine(const Offset(2.5, 15.2), const Offset(21.5, 15.2), line);
        for (final double x in <double>[8.8, 15.2]) {
          for (final double y in <double>[8.8, 15.2]) {
            dot(x, y, 1.3);
          }
        }
      case _Mark.none:
        break;
    }
  }

  @override
  bool shouldRepaint(ModuleMarkPainter old) =>
      old.id != id || old.ink != ink || old.steel != steel;
}
