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
  wallGuide,
  quake,
  frame,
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
    case 'walls_guide':
      return _Mark.wallGuide;
    case 'portal_frame':
      return _Mark.frame;
    case 'seismic':
      return _Mark.quake;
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
      case _Mark.wallGuide:
        // The guide is the wall with a callout on it: a leader and a dot. It is
        // the page that explains the wall, and a reader has to see the
        // difference before he reads the two labels.
        rect(10, 4, s - 5, s - 2.5);
        for (double y = 6.5; y < s - 4; y += 3.2) {
          canvas.drawLine(Offset(10, y), Offset(s - 5, y + 2.2), line);
        }
        canvas.drawLine(Offset(2.5, 6), Offset(10, 6), line);
        dot(2.5, 6, 1.4);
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
      case _Mark.none:
        break;
    }
  }

  @override
  bool shouldRepaint(ModuleMarkPainter old) =>
      old.id != id || old.ink != ink || old.steel != steel;
}
