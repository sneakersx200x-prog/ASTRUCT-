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
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../engine/design/frame/frame_envelope.dart';
import '../engine/design/frame/moment_display.dart';
import '../engine/input/text/language.dart';
import '../engine/design/frame/frame_solver.dart';
import '../theme/tokens.dart';

/// A label the drawing wanted, and the box it ended up in.
///
/// Read back by the tests: a number that sits on another number, or that runs
/// off the canvas, is a number the reader cannot read, and a picture cannot be
/// checked by looking at it.
class FrameLabelBox {
  FrameLabelBox({
    required this.text,
    required this.wanted,
    required this.placed,
    this.anchor,
    this.lane = false,
    this.owner,
  });

  final String text;

  /// The point the label belongs to.
  final Offset? anchor;

  /// A joint's number, which may slide along its own band and not leave it.
  final bool lane;

  /// The member whose section this label names, or null for a label that
  /// belongs to no member. Read by the tests: a section's name that ends up
  /// away from its member is a name on the wrong beam.
  final int? owner;

  /// Where the drawing asked for it, before anything was moved out of the way.
  final Rect wanted;

  /// Where it is printed.
  final Rect placed;

  bool get moved => wanted != placed;
}

/// One label, before it is placed.
class _Wanted {
  _Wanted(
    this.text,
    this.at,
    this.align,
    this.color,
    this.size,
    this.rotated, {
    this.lane = false,
    this.banded = false,
    this.slideY = false,
    this.band,
    this.owner,
    this.rtl = false,
    Offset? anchor,
  }) : anchor = anchor ?? at;
  final String text;
  final Offset at;
  final TextAlign align;
  final Color color;
  final double size;
  final bool rotated;

  /// True for a number that belongs to a joint: it keeps the height of the
  /// joint's own band and may only slide along it.
  final bool lane;

  /// True for a section's name: it keeps the side of its member it was written
  /// on and slides along the member. A beam's b×h that is pushed off its own
  /// beam lands in the panel below, where it reads as the next beam's - two
  /// rows of '250×600' that look like one number written twice.
  final bool banded;

  /// A section on a column is written along it, so its band slides in y.
  final bool slideY;

  /// The member the label belongs to. A banded label may slide along its member
  /// and no further: one that slid to the edge of the sheet printed a section
  /// outside the frame, on nothing.
  final Rect? band;

  /// Which member the label names.
  final int? owner;

  /// True for a sentence rather than a number: the words follow the app's
  /// language, and an Arabic sentence laid out on a left-to-right line puts its
  /// unit at the far end of the line instead of beside the words it belongs to.
  final bool rtl;

  /// The point the label belongs to: a joint's own position, which is not the
  /// point the label is written at.
  final Offset anchor;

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
  double marginBottom = 74,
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

/// Where a joint's moment came from: a beam end or a column end. A reader is
/// told which, because at a rigid joint the two are equal and opposite and two
/// numbers with two signs and no names read as a mistake.
enum FrameLabelSource { beam, column }

/// One number for one joint: the moment the joint carries, and the member that
/// gave it.
class FrameJointMoment {
  const FrameJointMoment(this.node, this.valueKNm, this.source);
  final int node;
  final double valueKNm;
  final FrameLabelSource source;
}

/// The joints of [frame] and the moment each one carries, one entry per joint.
///
/// This is the data, not the drawing: no canvas, no placement, no text. A
/// member's envelope gives the end it governs; the joint takes the largest of
/// the members that meet it, and the member kind that carried it is kept so the
/// label can say where the number came from. Tested on its own, so a wrong
/// count or a wrong value is a data fault and not a layout one.
List<FrameJointMoment> frameJointMoments(Frame frame, FrameEnvelope? envelope) {
  if (envelope == null) return const <FrameJointMoment>[];
  final Map<int, FrameJointMoment> byNode = <int, FrameJointMoment>{};

  // Two passes, in the order a joint is read. A joint where a beam arrives
  // takes the beam's moment - the beam is what the joint is designed for - and
  // a joint with columns only takes the column's. The value is written through
  // [displayMoment], so every number on the drawing is sagging-positive and
  // the two ends of one member read as one moment, not two signs.
  void pass(bool beams) {
    for (int i = 0; i < frame.members.length; i++) {
      final FrameMember m = frame.members[i];
      final FrameNode a = frame.nodes[m.i];
      final FrameNode b = frame.nodes[m.j];
      final bool vertical = (b.y - a.y).abs() > (b.x - a.x).abs();
      if (vertical == beams) continue;
      final FrameMemberEnvelope? e = envelope.of(i);
      if (e == null) continue;
      for (final (int node, double local, bool atJ) in <(int, double, bool)>[
        (m.i, e.endMomentIKNm, false),
        (m.j, e.endMomentJKNm, true),
      ]) {
        final double shown = displayMoment(local, atJ: atJ);
        final FrameJointMoment? had = byNode[node];
        // The joint takes the largest of the members that meet it, and only
        // within its own kind: a beam's moment beats a column's at a joint a
        // beam arrives at. Taking the first member instead made two mirror
        // joints of a symmetric frame print two different members' numbers -
        // -97.23 at one and -92.04 at the other - which reads as a frame that
        // is not symmetric.
        final bool sameKind =
            (had?.source == FrameLabelSource.beam) == beams;
        if (had == null || (sameKind && shown.abs() > had.valueKNm.abs())) {
          byNode[node] = FrameJointMoment(
            node,
            shown,
            vertical ? FrameLabelSource.column : FrameLabelSource.beam,
          );
        }
      }
    }
  }

  pass(true); // beams first
  pass(false); // then the joints no beam reaches
  final List<FrameJointMoment> out = byNode.values.toList()
    ..sort((FrameJointMoment x, FrameJointMoment y) => x.node - y.node);
  return out;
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

  /// Each member's own box on the sheet, in member order. Read by the tests to
  /// say whether a section's name is on its own member.
  final List<Rect> memberBoxes = <Rect>[];

  final List<_Wanted> _wanted = <_Wanted>[];

  /// A label is wanted at [at]; where it is printed is decided once the whole
  /// drawing is known, in [_paintLabels].
  void _want(
    String text,
    Offset at, {
    bool lane = false,
    bool banded = false,
    bool slideY = false,
    Rect? band,
    int? owner,
    bool rtl = false,
    Offset? anchor,
    TextAlign align = TextAlign.center,
    Color? color,
    double? size,
    bool rotated = false,
  }) {
    _wanted.add(
      _Wanted(
        text,
        at,
        align,
        color ?? dim,
        size ?? 9.5,
        rotated,
        lane: lane,
        banded: banded,
        slideY: slideY,
        band: band,
        owner: owner,
        rtl: rtl,
        anchor: anchor,
      ),
    );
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
    // The joint numbers are placed first, before the sections' names and the
    // dimensions. A number has to sit beside its own joint; a section's name
    // has a whole member to be written on. Placed in the order they were
    // wanted, the numbers came last into a full sheet and the crowd pushed one
    // of them a hundred pixels off its joint, which is the one thing the sheet
    // may not do.
    final List<_Wanted> ordered = <_Wanted>[
      ..._wanted.where((_Wanted w) => w.lane),
      ..._wanted.where((_Wanted w) => !w.lane),
    ];
    for (final _Wanted w in ordered) {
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
      // A section's name is written beside its own member, so it must be
      // allowed to touch that member: keeping it clear of its own concrete
      // pushed every column's name off its column and onto the edge of the
      // paper. Every other solid is still avoided.
      final List<Rect> avoid = w.band == null
          ? taken
          : <Rect>[for (final Rect r in taken) if (r != w.band) r];
      Rect? placed = _place(wanted, avoid, size,
          lane: w.lane, banded: w.banded, slideY: w.slideY, band: w.band);
      if (placed == null && w.lane) {
        // The other side of the joint's own line: sixteen points above a joint
        // and sixteen below are both inside its band.
        placed = _place(
          wanted.shift(Offset(0, 2 * (w.anchor.dy - wanted.center.dy))),
          taken,
          size,
          lane: true,
        );
      }
      if (placed == null && w.banded) {
        // A section's name shrinks before it leaves its own member: a smaller
        // name on the right beam is worth more than a full-sized one on the
        // wrong beam. Three steps down, and then it is not printed at all -
        // a name on the wrong member is a lie, and a name left off is a gap
        // the table under the drawing does not have.
        for (final double step in <double>[0.85, 0.72, 0.6]) {
          tp.dispose();
          tp = _layout(w, room, scale: step);
          wanted = w.rectFor(tp);
          placed = _place(wanted, avoid, size,
              banded: true, slideY: w.slideY, band: w.band);
          if (placed != null) break;
        }
        if (placed == null) {
          tp.dispose();
          continue;
        }
      }
      for (int attempt = 0; attempt < 4 && placed == null; attempt++) {
        tp.dispose();
        room = math.max(60, room * 0.55);
        tp = _layout(w, room);
        wanted = w.rectFor(tp);
        placed = _place(wanted, taken, size);
      }
      final Rect box = placed ?? _inside(wanted, size);
      taken.add(box);
      labels.add(
        FrameLabelBox(
          text: w.text,
          wanted: wanted,
          placed: box,
          anchor: w.anchor,
          lane: w.lane,
          owner: w.owner,
        ),
      );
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

  TextPainter _textPainter(String text, Color color, double size, TextAlign align,
          {TextDirection direction = TextDirection.ltr}) =>
      TextPainter(
        text: TextSpan(
          text: text,
          style: labelStyle.copyWith(color: color, fontSize: size),
        ),
        textDirection: direction,
        textAlign: align,
      );

  TextPainter _layout(_Wanted w, double room, {double scale = 1}) =>
      _textPainter(
        w.text,
        w.color,
        w.size * scale,
        w.align,
        direction: w.rtl ? TextDirection.rtl : TextDirection.ltr,
      )..layout(maxWidth: room);

  /// The box a label is printed in: [wanted] when it is clear, and the nearest
  /// box that is clear when it is not.
  /// How many times a label asked the sheet for a place. Read by the tests
  /// against [labels]: a label drawn without asking is a label that can land on
  /// another one.
  int placeCalls = 0;

  /// The size the last paint was given: the canvas the screen actually hands
  /// this painter, which is not always the box the drawing was measured for.
  Size? canvasSize;

  Rect? _place(Rect wanted, List<Rect> taken, Size size,
      {bool lane = false, bool banded = false, bool slideY = false,
      Rect? band}) {
    placeCalls++;
    bool free(Rect c) => !taken.any((Rect o) => o.inflate(_gap / 2).overlaps(c));

    final Rect start = _inside(wanted, size);
    if (free(start)) return start;
    if (lane || banded) {
      // Along its own band only: the number keeps the height of the joint it
      // belongs to, so however far it slides it still reads as that joint's.
      // Sliding is bounded by the row, not by a step count: a joint number that
      // gives up its row to find room is a number a reader can hang on the
      // wrong joint, which is worse than a number three columns to the side.
      // Along the band only: in x for a number beside a joint and for a beam's
      // name, in y for a column's name, which is written up the column.
      if (slideY) {
        final double lo = band == null ? _gap : math.max(_gap, band.top);
        // A band shorter than the label gives hi below lo, and clamp throws on
        // that. The label keeps its own line instead: crowded is better than a
        // drawing that cannot be built.
        final double hi = math.max(
            lo,
            band == null
                ? size.height - _gap - start.height
                : math.min(size.height - _gap - start.height,
                    band.bottom - start.height));
        final double stepY = start.height + _gap;
        for (int k = 1; k <= 8; k++) {
          for (final double dir in <double>[-1, 1]) {
            final double top = (start.top + dir * k * stepY).clamp(lo, hi);
            final Rect c =
                Rect.fromLTWH(start.left, top, start.width, start.height);
            if (free(c)) return c;
          }
        }
        for (double top = lo; top <= hi; top += 2) {
          final Rect c =
              Rect.fromLTWH(start.left, top, start.width, start.height);
          if (free(c)) return c;
        }
        // A joint's number sits beside the same column, and the two just touch.
        // The name steps a few points to its own side before it gives up: it is
        // still written up its own column, which is the whole point of it.
        for (final double dx in <double>[8, -8, 16, -16]) {
          final double left =
              (start.left + dx).clamp(_gap, size.width - _gap - start.width);
          for (double top = lo; top <= hi; top += 2) {
            final Rect c =
                Rect.fromLTWH(left, top, start.width, start.height);
            if (free(c)) return c;
          }
        }
        return null;
      }
      final double lo = band == null ? _gap : math.max(_gap, band.left);
      final double hi = math.max(
          lo,
          band == null
              ? size.width - _gap - start.width
              : math.min(size.width - _gap - start.width,
                  band.right - start.width));
      final double step = start.width / 2 + 2;
      for (int k = 1; k <= 8; k++) {
        for (final double dir in <double>[-1, 1]) {
          final double left = (start.left + dir * k * step).clamp(lo, hi);
          final Rect c =
              Rect.fromLTWH(left, start.top, start.width, start.height);
          if (free(c)) return c;
        }
      }
      // The row itself, from one end to the other, before the number leaves it.
      for (double left = lo; left <= hi; left += 2) {
        final Rect c =
            Rect.fromLTWH(left, start.top, start.width, start.height);
        if (free(c)) return c;
      }
      return null;
    }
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
    // Then the whole sheet, on a grid, before giving up: the two steps above
    // are the places a reader expects a number to go, and the grid is the rest
    // of the paper. The old code returned null here and the caller printed the
    // label where it wanted it, which is how two numbers ended up on one
    // another - the number that a reader needs is worth a line of its own
    // anywhere on the sheet.
    for (double y = _gap; y + wanted.height <= size.height - _gap; y += 3) {
      for (double x = _gap; x + wanted.width <= size.width - _gap; x += 3) {
        final Rect c = Rect.fromLTWH(x, y, wanted.width, wanted.height);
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

  /// The worst a joint number sits from its own joint, in pixels.
  double get worstJointGap {
    var worst = 0.0;
    for (final FrameLabelBox l in labels) {
      final Offset? at = l.anchor;
      if (!l.lane || at == null) continue;
      final Rect r = l.placed;
      final double gapY = math.max(0, math.max(r.top - at.dy, at.dy - r.bottom));
      final double gapX = math.max(0, math.max(r.left - at.dx, at.dx - r.right));
      if (gapY > worst) worst = gapY;
      if (gapX > worst) worst = gapX;
    }
    return worst;
  }

  /// The most a joint number may sit from its joint.
  ///
  /// Twenty, not eighteen: a base's number is written 22 px below the joint so
  /// it clears the cast block and its hatching, and the number's own box is
  /// about 7 px tall, so its near edge lands 18.5 px from the joint. The bound
  /// is the design's, and the test reads this constant rather than repeating a
  /// number of its own.
  static const double maxJointGap = 20;

  /// The size the joint numbers are printed at. A crowded sheet prints them
  /// smaller rather than leaving them off: every joint carries its number, and
  /// a number two points smaller is still that joint's number.
  double jointFontSize = _jointFontTop;

  static const double _jointFontTop = 8.5;
  static const List<double> _jointFontSteps = <double>[8.5, 8.0, 7.5, 7.0, 6.5];

  /// How many times the sheet was painted. Read by the tests: a painter asked
  /// to paint twice on one card prints its labels twice, and the picture shows
  /// two section names on one member with nothing in the code that would.
  int paintCalls = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paintCalls++;
    // A joint number is never left off the drawing. The sheet is drawn with the
    // numbers at their own size; if one of them could not keep its row the
    // numbers are drawn a step smaller and the sheet is drawn again, because a
    // smaller number fits where a larger one did not. Only if every size is
    // crowded does the last one stand, and then the table under the drawing
    // still carries every joint - the drawing is the second copy, not the only
    // one.
    ui.Picture? best;
    for (final double size0 in _jointFontSteps) {
      jointFontSize = size0;
      final ui.PictureRecorder rec = ui.PictureRecorder();
      _draw(Canvas(rec), size);
      final ui.Picture picture = rec.endRecording();
      best?.dispose();
      best = picture;
      if (worstJointGap <= maxJointGap) break;
    }
    canvas.drawPicture(best!);
    best.dispose();
  }

  void _draw(Canvas canvas, Size size) {
    // The sections are metres. A caller that passes millimetres draws a frame
    // 300 m wide: the members become solids covering the whole sheet, every
    // label falls back to where it wanted to be, and the drawing comes out with
    // its numbers on top of each other - silently. Nothing here converts the
    // number for the caller: a guard that fixes the unit hides the caller's
    // mistake in the next place that reads it.
    for (final (double, double) s in sections) {
      if (s.$1 > 20 || s.$2 > 20) {
        throw StateError(
          'FrameSectionPainter takes its sections in metres, and this one is '
          '${s.$1} x ${s.$2}: a section over 20 m is a section in millimetres. '
          'The drawing refuses rather than draw a frame 300 m wide.',
        );
      }
    }
    canvasSize = size;
    placeCalls = 0;
    _wanted.clear();
    solids.clear();
    memberBoxes.clear();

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
    // The words on the drawing follow the app's language like every other
    // sentence in it. They were English literals inside the painter, so an
    // Arabic project printed an English sheet.
    final String? slabText = slabThicknessM > 0 && topXs.length > 1
        ? trf('slab {0} mm', <String>[_fmt(slabThicknessM * 1000)])
        : null;
    final FrameEnvelope? e = envelope;
    final String? noteText = e == null
        ? null
        : (e.caseCount == 1
              ? trf('one case: {0}', <String>[e.cases.first])
              : trf('envelope of {0} cases · governing: {1}', <String>[
                  '${e.caseCount}',
                  e.governingCase,
                ]));
    // The unit is written only when the drawing carries numbers to read: a
    // note about units above a sheet with no numbers is a promise about
    // nothing.
    final String? unitNote = e == null
        ? null
        : trf('all numbers are in {0}', <String>['kN·m']);
    final String? noteLine = noteText == null || unitNote == null
        ? noteText
        : '$noteText · $unitNote';

    double noteH = 0, noteW = 0, slabH = 0, slabW = 0;
    if (noteLine != null) {
      final TextPainter tp = _textPainter(noteLine, accent, 9, TextAlign.right)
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
    final double bandH = slabText == null && noteLine == null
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
        _want(slabText, Offset(6, slabY),
            align: TextAlign.left, rtl: currentLanguage == 'ar');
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
      while (memberBoxes.length < i) {
        memberBoxes.add(Rect.zero);
      }
      if (memberBoxes.length == i) {
        memberBoxes.add(path.getBounds());
      } else {
        memberBoxes[i] = path.getBounds();
      }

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
        // A column's name is written once per column line, on the storey that
        // stands on the base. Every storey naming its own column put three
        // names up the same line, and on a three-storey frame none of them
        // found room between the joint numbers above and below - so the sheet
        // came out with nine beam names and no column name at all. A drawing
        // of a frame with no column in it is a drawing of its beams.
        //
        // The frame carries one column section for the whole building, so the
        // line's name is the same on every storey: written once, it is not
        // less true. A frame with a different section per storey would need a
        // name per change, and this is where that would go.
        // Either end: the frame's members are not all listed base first, and a
        // column whose base is its `j` end was named on no storey at all.
        if (!(a.fixX || a.fixY || b.fixX || b.fixY)) continue;
        final side = mid.dx < centreX ? 1.0 : -1.0;
        // The band is the member itself: a name that leaves its own line to
        // find room is not placed, it is lost, and the sheet then shows a
        // column with no section in it.
        _want(
          sizeText,
          Offset(
            mid.dx + side * (math.max(thickness, 3) / 2 + 12),
            mid.dy,
          ),
          color: selected ? accent : dim,
          size: 9,
          rotated: true,
          banded: true,
          slideY: true,
          owner: i,
          band: path.getBounds(),
        );
      } else {
        _want(
          sizeText,
          Offset(mid.dx, mid.dy - math.max(thickness, 3) / 2 - 8),
          color: selected ? accent : dim,
          size: 9,
          banded: true,
          owner: i,
          band: path.getBounds(),
        );
      }

      // The member's own moment is not written here: a joint carries one
      // number, and it is written once, below, from the ends of every member
      // that meets it.

    }

    // One number per joint, at the joint: the moment the joint carries, from
    // the member that gave it. A rigid joint's beam and column moments are
    // equal and opposite, so writing each member's own number printed the same
    // value twice with two signs and nothing saying which was which.
    final double frameMidY = box
            .at(
              0,
              frame.nodes.map((FrameNode n) => n.y).reduce((double a, double b) => a + b) /
                  frame.nodes.length,
            )
            .dy;
    for (final FrameJointMoment jm in frameJointMoments(frame, envelope)) {
      final FrameNode n = frame.nodes[jm.node];
      final Offset p = box.at(n.x, n.y);
      // Above a joint that sits at the bottom of the drawing, so the number is
      // not written across the support it stands on; below one at the top.
      // A base's number goes BELOW the support it stands on: above it is the
      // column's own body, and the cast block and the hatching there printed
      // over the number. A joint at the top goes below too, inside the frame.
      final bool atBase = n.fixX || n.fixY;
      final double side = atBase ? 1 : (p.dy < frameMidY ? -1 : 1);
      // Two decimals, always: one label printed '-18' beside one printed
      // '29.85' reads as two different precisions for one quantity.
      // A moment smaller than half a hundredth is zero: '-0.00' is a number
      // nobody believes, and an engineer reads it as a sign error.
      final double shown = jm.valueKNm.abs() < 0.005 ? 0.0 : jm.valueKNm;
      // The number alone, in its joint's own band: the unit is written once
      // under the drawing, and a number that keeps its line can never belong
      // to the joint above it.
      _want(
        shown.toStringAsFixed(2),
        Offset(p.dx, p.dy + side * (atBase ? 22 : 16)),
        color: accent,
        size: jointFontSize,
        lane: true,
        anchor: p,
      );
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
      final dimY = b.dy + 46;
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
    if (noteLine != null) {
      _want(
        noteLine,
        Offset(size.width - 6, noteY),
        align: TextAlign.right,
        color: accent,
        size: 9,
        rtl: currentLanguage == 'ar',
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
    solids.add(Rect.fromLTWH(p.dx - 12, p.dy, 24, 24));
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
