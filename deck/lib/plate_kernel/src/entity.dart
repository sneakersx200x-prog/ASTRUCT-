import 'dart:math' as math;

import 'geom.dart';

/// Unique ids, so a test can say which entity it measured.
class Ids {
  Ids._();

  static int _n = 0;

  static String next(String prefix) => '$prefix${++_n}';

  static void reset() => _n = 0;
}

/// What an entity is, for counting and for the self-check's report.
enum EntityKind {
  seg,
  poly,
  arc,
  circle,
  solid,
  hatch,
  text,
  dim,
  leader,
  barMark,
  sectionCut,
}

/// Anything a plate can hold, in real millimetres.
abstract class Ent {
  const Ent();

  String get id;
  String get layer;
  EntityKind get kind;
  BBox get bounds;
}

class Seg extends Ent {
  const Seg({
    required this.id,
    required this.layer,
    required this.a,
    required this.b,
  });

  @override
  final String id;
  @override
  final String layer;
  final Pt a, b;

  double get length => a.dist(b);

  @override
  EntityKind get kind => EntityKind.seg;

  @override
  BBox get bounds => BBox.fromPoints(<Pt>[a, b]);
}

class Poly extends Ent {
  const Poly({
    required this.id,
    required this.layer,
    required this.points,
    this.closed = false,
  });

  @override
  final String id;
  @override
  final String layer;
  final List<Pt> points;
  final bool closed;

  @override
  EntityKind get kind => EntityKind.poly;

  @override
  BBox get bounds => BBox.fromPoints(points);
}

class ArcE extends Ent {
  const ArcE({
    required this.id,
    required this.layer,
    required this.center,
    required this.radiusMm,
    required this.startDeg,
    required this.endDeg,
    this.ccw = true,
  });

  @override
  final String id;
  @override
  final String layer;
  final Pt center;
  final double radiusMm;
  final double startDeg, endDeg;
  final bool ccw;

  double get sweepDeg {
    var s = ccw ? normDeg(endDeg - startDeg) : normDeg(startDeg - endDeg);
    if (s == 0) s = 360;
    return s;
  }

  Pt get startPoint => Pt.polar(center, startDeg, radiusMm);
  Pt get endPoint => Pt.polar(center, endDeg, radiusMm);

  @override
  EntityKind get kind => EntityKind.arc;

  @override
  BBox get bounds {
    final pts = <Pt>[startPoint, endPoint];
    for (var q = 0; q < 360; q += 90) {
      final from = startDeg;
      final sweep = ccw ? normDeg(q - from) : normDeg(from - q);
      if (sweep <= sweepDeg + 1e-9) pts.add(Pt.polar(center, q.toDouble(), radiusMm));
    }
    return BBox.fromPoints(pts);
  }
}

class CircleE extends Ent {
  const CircleE({
    required this.id,
    required this.layer,
    required this.center,
    required this.radiusMm,
  });

  @override
  final String id;
  @override
  final String layer;
  final Pt center;
  final double radiusMm;

  @override
  EntityKind get kind => EntityKind.circle;

  @override
  BBox get bounds => BBox.around(center, radiusMm, radiusMm);
}

/// A filled polygon: a solid poché, an arrow head, a filled detail.
class SolidE extends Ent {
  const SolidE({
    required this.id,
    required this.layer,
    required this.points,
  });

  @override
  final String id;
  @override
  final String layer;
  final List<Pt> points;

  @override
  EntityKind get kind => EntityKind.solid;

  @override
  BBox get bounds => BBox.fromPoints(points);
}

/// The hatch patterns a structural plate uses. Each one is a rule, not a
/// texture: the lines are generated from the boundary and the spacing, so a
/// pattern is the same on every sheet.
enum HatchPattern {
  concrete45,
  earth,
  steel,
  none;

  double get angleDeg => switch (this) {
    HatchPattern.concrete45 => 45,
    HatchPattern.earth => 45,
    HatchPattern.steel => 45,
    HatchPattern.none => 0,
  };

  double? get crossAngleDeg => switch (this) {
    HatchPattern.earth => 135,
    _ => null,
  };

  double get spacingMm => switch (this) {
    HatchPattern.concrete45 => 4.0,
    HatchPattern.earth => 3.0,
    HatchPattern.steel => 1.5,
    HatchPattern.none => 0,
  };
}

/// A hatched region. The boundary is model millimetres; [spacingMm] is the
/// spacing on the paper, so the pattern reads the same at every scale.
class HatchE extends Ent {
  const HatchE({
    required this.id,
    required this.layer,
    required this.boundary,
    required this.pattern,
    this.spacingMm,
    this.angleDeg,
  });

  @override
  final String id;
  @override
  final String layer;
  final List<Pt> boundary;
  final HatchPattern pattern;
  final double? spacingMm;
  final double? angleDeg;

  double get spacing => spacingMm ?? pattern.spacingMm;
  double get angle => angleDeg ?? pattern.angleDeg;

  @override
  EntityKind get kind => EntityKind.hatch;

  @override
  BBox get bounds => BBox.fromPoints(boundary);
}

enum HAlign { left, center, right }

enum VAlign { baseline, bottom, middle, top }

/// One word, set at a height in model millimetres.
class Txt extends Ent {
  const Txt({
    required this.id,
    required this.layer,
    required this.text,
    required this.at,
    required this.heightMm,
    this.align = HAlign.left,
    this.valign = VAlign.baseline,
    this.rotationDeg = 0,
  });

  @override
  final String id;
  @override
  final String layer;
  final String text;

  /// The anchor point: where the alignment and the baseline meet.
  final Pt at;

  /// The cap height in model millimetres.
  final double heightMm;

  final HAlign align;
  final VAlign valign;
  final double rotationDeg;

  double get widthMm => TextMetrics.widthMm(text, heightMm);

  @override
  EntityKind get kind => EntityKind.text;

  /// The box of the word as drawn, before rotation, in its own frame.
  BBox get localBox {
    final w = widthMm;
    final left = switch (align) {
      HAlign.left => 0.0,
      HAlign.center => -w / 2,
      HAlign.right => -w,
    };
    final bottom = switch (valign) {
      VAlign.baseline => -TextMetrics.descentFactor * heightMm,
      VAlign.bottom => 0.0,
      VAlign.middle => -heightMm / 2,
      VAlign.top => -heightMm,
    };
    final top = switch (valign) {
      VAlign.baseline => TextMetrics.capHeightFactor * heightMm,
      VAlign.bottom => heightMm,
      VAlign.middle => heightMm / 2,
      VAlign.top => 0.0,
    };
    return BBox(left, bottom, left + w, top);
  }

  /// The axis-aligned box the word covers once rotated about its anchor.
  @override
  BBox get bounds {
    final b = localBox;
    if (rotationDeg == 0) {
      return BBox(b.minX + at.x, b.minY + at.y, b.maxX + at.x, b.maxY + at.y);
    }
    final corners = <Pt>[
      Pt(b.minX, b.minY).rotated(Pt.zero, rotationDeg),
      Pt(b.maxX, b.minY).rotated(Pt.zero, rotationDeg),
      Pt(b.maxX, b.maxY).rotated(Pt.zero, rotationDeg),
      Pt(b.minX, b.maxY).rotated(Pt.zero, rotationDeg),
    ];
    return BBox.fromPoints(corners.map((p) => p + at));
  }
}

enum DimKind { linear, aligned, angular, level }

/// A dimension. The number it prints is derived from the same two points its
/// geometry is drawn from, so a plate cannot print one measurement over
/// another: that is the whole reason this class computes [measuredMm] rather
/// than carrying a string.
class DimE extends Ent {
  const DimE({
    required this.id,
    required this.layer,
    required this.dimKind,
    required this.p1,
    required this.p2,
    required this.offsetMm,
    this.textOverride,
    this.decimals = 0,
    this.arrowMm = 2.5,
    this.dimLinePoint,
    this.labelOutside = false,
    this.labelAtFraction = 0.5,
  });

  @override
  final String id;
  @override
  final String layer;
  final DimKind dimKind;
  final Pt p1, p2;

  /// The distance from the measured line to the dimension line, in model mm.
  final double offsetMm;

  final String? textOverride;
  final int decimals;

  /// The arrow length in model millimetres.
  final double arrowMm;

  /// The vertex, for an angular dimension.
  final Pt? dimLinePoint;

  /// Whether the number is set on the far side of the dimension line, away
  /// from the drawing.
  final bool labelOutside;

  /// Where the number sits along the dimension line, 0 at p1 and 1 at p2.
  /// The middle is the default; a long dimension whose middle is busy sets its
  /// number off-centre rather than moving the line.
  final double labelAtFraction;

  /// The number the drawing is of.
  double get measuredMm => switch (dimKind) {
    DimKind.linear || DimKind.aligned => p1.dist(p2),
    DimKind.level => p1.y - p2.y,
    DimKind.angular => _angleAtVertex,
  };

  double get _angleAtVertex {
    final v = dimLinePoint;
    if (v == null) return 0;
    final a0 = v.angleDegTo(p1);
    final a1 = v.angleDegTo(p2);
    var d = normDeg(a1 - a0);
    if (d > 180) d = 360 - d;
    return d;
  }

  String get label {
    final o = textOverride;
    if (o != null) return o;
    final v = measuredMm;
    final s = v.toStringAsFixed(decimals);
    if (dimKind == DimKind.angular) return '$s\u00B0';
    if (dimKind == DimKind.level) {
      final sign = v >= 0 ? '+' : '-';
      return '$sign${v.abs().toStringAsFixed(decimals)}';
    }
    return s;
  }

  /// The two ends of the dimension line, offset from the measured points.
  List<Pt> get dimensionLine {
    if (dimKind == DimKind.angular) {
      final v = dimLinePoint;
      if (v == null) return <Pt>[p1, p2];
      return <Pt>[
        Pt.polar(v, v.angleDegTo(p1), offsetMm),
        Pt.polar(v, v.angleDegTo(p2), offsetMm),
      ];
    }
    if (dimKind == DimKind.level) {
      return <Pt>[Pt(p1.x, p1.y + offsetMm), Pt(p2.x, p2.y + offsetMm)];
    }
    final n = p1.unitTo(p2).perpCcw;
    return <Pt>[p1 + n * offsetMm, p2 + n * offsetMm];
  }

  @override
  EntityKind get kind => EntityKind.dim;

  @override
  BBox get bounds {
    final dl = dimensionLine;
    return BBox.fromPoints(<Pt>[p1, p2, ...dl]);
  }
}

/// A leader from a point of the drawing to a word.
class LeaderE extends Ent {
  const LeaderE({
    required this.id,
    required this.layer,
    required this.points,
    this.arrowAtFirst = true,
  });

  @override
  final String id;
  @override
  final String layer;
  final List<Pt> points;
  final bool arrowAtFirst;

  @override
  EntityKind get kind => EntityKind.leader;

  @override
  BBox get bounds => BBox.fromPoints(points);
}

/// A bar mark: a numbered circle with the bar's call, and the tag that ties it
/// to the schedule.
class BarMarkE extends Ent {
  const BarMarkE({
    required this.id,
    required this.layer,
    required this.center,
    required this.radiusMm,
    required this.number,
    required this.diameterMm,
    required this.barTag,
    this.bendCount = 0,
    this.callOverride,
  });

  @override
  final String id;
  @override
  final String layer;
  final Pt center;
  final double radiusMm;
  final int number;
  final double diameterMm;
  final String barTag;
  final int bendCount;

  /// The words inside the circle when they are not `number diameter`, such as
  /// a stirrup's `2 dia @ 150`.
  final String? callOverride;

  String get diameterText {
    final d = diameterMm;
    return d == d.roundToDouble()
        ? d.toStringAsFixed(0)
        : d.toStringAsFixed(1);
  }

  /// What goes inside the circle.
  String get call => callOverride ?? '$number\u00D8$diameterText';

  @override
  EntityKind get kind => EntityKind.barMark;

  @override
  BBox get bounds => BBox.around(center, radiusMm, radiusMm);
}

/// A cut line: where a section is taken, and which way it looks.
class SectionCutE extends Ent {
  const SectionCutE({
    required this.id,
    required this.layer,
    required this.a,
    required this.b,
    required this.letter,
    this.arrowMm = 6,
    this.lookRight = true,
    this.lettersBeyondEnds = false,
  });

  @override
  final String id;
  @override
  final String layer;
  final Pt a, b;
  final String letter;

  /// Arrow length and the tick that carries the letter, in model mm.
  final double arrowMm;

  /// Whether the section looks towards the right-hand side of a->b.
  final bool lookRight;

  /// Put the letters past the ends of the cut, in the margin, instead of
  /// beside the arrows. A cut that crosses a bar field has no clear space
  /// inside it for a letter.
  final bool lettersBeyondEnds;

  Pt get lookDir {
    final d = a.unitTo(b);
    return lookRight ? d.perpCw : d.perpCcw;
  }

  @override
  EntityKind get kind => EntityKind.sectionCut;

  @override
  BBox get bounds => BBox.fromPoints(<Pt>[a, b]).expand(arrowMm * 1.4);
}

/// One view of a plate: a named drawing at a scale, in real millimetres.
class View {
  const View({
    required this.name,
    required this.title,
    required this.scaleDenominator,
    required this.entities,
  });

  /// Machine name, e.g. `PLAN`.
  final String name;

  /// What the plate prints under it, e.g. `PLAN`.
  final String title;

  /// The scale the view is drawn at: 1 over this number.
  final double scaleDenominator;

  final List<Ent> entities;

  BBox get bounds {
    if (entities.isEmpty) {
      throw StateError('View $name has no entities and no extent');
    }
    var b = entities.first.bounds;
    for (final e in entities.skip(1)) {
      b = b.union(e.bounds);
    }
    return b;
  }

  /// The model size of the view, in printed millimetres at its own scale.
  double get printedWidthMm => bounds.w / scaleDenominator;
  double get printedHeightMm => bounds.h / scaleDenominator;

  /// The model height of a word that prints [printedMm] tall in this view.
  double modelTextMm(double printedMm) => printedMm * scaleDenominator;

  /// The same view with every entity moved by [d] model millimetres.
  View translated(Pt d) => View(
    name: name,
    title: title,
    scaleDenominator: scaleDenominator,
    entities: <Ent>[for (final e in entities) _moved(e, d)],
  );

  static Ent _moved(Ent e, Pt d) {
    Pt t(Pt p) => p + d;
    List<Pt> moved(List<Pt> l) => <Pt>[for (final p in l) t(p)];
    return switch (e) {
      Seg s => Seg(id: s.id, layer: s.layer, a: t(s.a), b: t(s.b)),
      Poly p => Poly(
        id: p.id,
        layer: p.layer,
        points: moved(p.points),
        closed: p.closed,
      ),
      ArcE a => ArcE(
        id: a.id,
        layer: a.layer,
        center: t(a.center),
        radiusMm: a.radiusMm,
        startDeg: a.startDeg,
        endDeg: a.endDeg,
        ccw: a.ccw,
      ),
      CircleE c => CircleE(
        id: c.id,
        layer: c.layer,
        center: t(c.center),
        radiusMm: c.radiusMm,
      ),
      SolidE s => SolidE(id: s.id, layer: s.layer, points: moved(s.points)),
      HatchE h => HatchE(
        id: h.id,
        layer: h.layer,
        boundary: moved(h.boundary),
        pattern: h.pattern,
        spacingMm: h.spacingMm,
        angleDeg: h.angleDeg,
      ),
      Txt x => Txt(
        id: x.id,
        layer: x.layer,
        text: x.text,
        at: t(x.at),
        heightMm: x.heightMm,
        align: x.align,
        valign: x.valign,
        rotationDeg: x.rotationDeg,
      ),
      DimE dm => DimE(
        id: dm.id,
        layer: dm.layer,
        dimKind: dm.dimKind,
        p1: t(dm.p1),
        p2: t(dm.p2),
        offsetMm: dm.offsetMm,
        textOverride: dm.textOverride,
        decimals: dm.decimals,
        arrowMm: dm.arrowMm,
        dimLinePoint: dm.dimLinePoint == null ? null : t(dm.dimLinePoint!),
        labelOutside: dm.labelOutside,
      ),
      LeaderE l => LeaderE(
        id: l.id,
        layer: l.layer,
        points: moved(l.points),
        arrowAtFirst: l.arrowAtFirst,
      ),
      BarMarkE b => BarMarkE(
        id: b.id,
        layer: b.layer,
        center: t(b.center),
        radiusMm: b.radiusMm,
        number: b.number,
        diameterMm: b.diameterMm,
        barTag: b.barTag,
        bendCount: b.bendCount,
      ),
      SectionCutE s => SectionCutE(
        id: s.id,
        layer: s.layer,
        a: t(s.a),
        b: t(s.b),
        letter: s.letter,
        arrowMm: s.arrowMm,
        lookRight: s.lookRight,
      ),
      _ => e,
    };
  }

  /// The kinds present, counted. The self-check reports these so a plate that
  /// lost its dimensions cannot pass as complete.
  Map<EntityKind, int> get counts {
    final out = <EntityKind, int>{};
    for (final e in entities) {
      out[e.kind] = (out[e.kind] ?? 0) + 1;
    }
    return out;
  }

  /// The smallest word in the view, in model millimetres. Infinity when the
  /// view carries no words at all, so a caller that divides by it is not told a
  /// wordless view has a zero-height word.
  double get smallestTextMm {
    var m = double.infinity;
    for (final e in entities) {
      if (e is Txt && e.heightMm < m) m = e.heightMm;
    }
    return m;
  }
}

/// Kept for callers that compare distances with a tolerance.
bool nearlyEqual(double a, double b, [double eps = 1e-6]) =>
    (a - b).abs() <= eps;

/// The angle of a slope line through [p1] and [p2], in degrees.
double slopeAngleDeg(Pt p1, Pt p2) => radToDeg(math.atan2(p2.y - p1.y, p2.x - p1.x));
