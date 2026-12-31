/// A stair plate: the flight in plan, a section along each flight, and a
/// transverse section, built from the engine's own numbers.
///
/// Nothing here decides a dimension. The going, the riser, the counts, the
/// width, the waist and the bars all come from [StairInput] and [StairDetail];
/// this file places them and draws them. Every section is built from the same
/// flight record it is labelled with, so two sections of one flight cannot
/// carry different counts.
library;

import 'dart:math' as math;

import '../../../engine/design/stair/stair_detailing.dart';
import '../../../engine/design/stair/stair_engine.dart';
import '../../../engine/design/stair/stair_space.dart';
import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import '../plate_view.dart';

/// One flight as the plate draws it: its own counts, its own run and rise.
class FlightGeometry {
  const FlightGeometry({
    required this.index,
    required this.risers,
    required this.goings,
    required this.goingMm,
    required this.riserMm,
    required this.widthMm,
    required this.thicknessMm,
    required this.y0,
    required this.baseLevelMm,
  });

  final int index;

  /// Risers in this flight; the goings are one fewer.
  final int risers;
  final int goings;
  final double goingMm, riserMm, widthMm, thicknessMm;

  /// Where the flight starts across the stairwell.
  final double y0;

  /// The level this flight's foot stands on, in millimetres above the floor the
  /// stair serves: the risers of every flight below it, added up. A level on a
  /// section that is typed rather than added up is a number that stays put when
  /// the riser changes.
  final double baseLevelMm;

  /// The level at the head of the flight: its own risers above its foot.
  double get headLevelMm => baseLevelMm + risers * riserMm;

  double get runMm => goings * goingMm;
  double get riseMm => risers * riserMm;
  double get slopeDeg => radToDeg(math.atan2(riserMm, goingMm));

  /// The nosing line: through the nosings, from the first one a riser above the
  /// floor to the last one at the landing level. Its slope is the going's, which
  /// is the angle a stair is described by - not rise over run, which is steeper
  /// by one riser over the same run.
  Pt get start => Pt(0, riserMm);
  Pt get end => Pt(runMm, riseMm);

  /// The unit vector up the slope, and the unit normal above it.
  Pt get along => Pt(math.cos(degToRad(slopeDeg)), math.sin(degToRad(slopeDeg)));
  Pt get normal => along.perpCcw;
}

/// Builds the views of one stair.
class StairPlate {
  StairPlate({
    required this.mark,
    required this.input,
    required this.detail,
    required this.space,
    required this.projectName,
    this.scaleDenominator = 20,
    this.revision = 'A',
    this.date,
  });

  final String mark;
  final StairInput input;
  final StairDetail detail;
  final StairSpaceResult space;
  final String projectName;
  final double scaleDenominator;
  final String revision;
  final DateTime? date;

  /// Printed heights, in millimetres on the paper.
  static const double textMm = 2.5;
  /// The smallest word the plate prints. Two millimetres is under the rule:
  /// raising it to 2.5 moves the slope label onto a dimension line at 1:20,
  /// which is the fault to fix before the floor can rise.
  static const double smallMm = 2.5;
  static const double titleMm = 3.5;

  double get _w => input.flightWidthM * 1000;

  double _model(double printedMm) => printedMm * scaleDenominator;

  List<FlightGeometry> get flights {
    var y = 0.0;
    var level = 0.0;
    final out = <FlightGeometry>[];
    for (final f in detail.flights) {
      out.add(
        FlightGeometry(
          index: f.index,
          risers: f.risers,
          goings: f.risers - 1,
          goingMm: input.goingMm,
          riserMm: input.riserMm,
          widthMm: _w,
          thicknessMm: f.thicknessMm,
          y0: y,
          baseLevelMm: level,
        ),
      );
      y += _w + space.flightGapMm;
      level += f.risers * input.riserMm;
    }
    return out;
  }

  /// The bar marks, numbered once, in the order the detailer lists them.
  Map<String, int> get markNumbers {
    final out = <String, int>{};
    var n = 0;
    for (final m in detail.marks) {
      out[m.mark] = ++n;
    }
    return out;
  }

  List<PlateView> views() {
    // A design with no flights has no stair to draw. The plate says so on a
    // view of its own instead of throwing: a generator that crashes leaves the
    // whole set without a sheet, and a sheet that says NOT DRAWN is a sheet a
    // reader can act on.
    if (detail.flights.isEmpty) return <PlateView>[_notDrawn()];
    // A stair with no cover has no effective depth, and the plate does not
    // invent one: the same NOT DRAWN view that a stair with no flights gets.
    // The guard is here, once, so every method below can read the cover.
    if (input.coverMm == null) return <PlateView>[_notDrawn()];
    return <PlateView>[
      _plan(),
      _longitudinal(flights.first, 'A'),
      if (flights.length > 1) _longitudinal(flights[1], 'B'),
      _cross('C'),
      schedule(),
    ];
  }

  /// The view a plate carries when the design has nothing to draw.
  PlateView _notDrawn() {
    // A not-to-scale view is placed as printed millimetres at 1:1, so its words
    // are written at the size they print, not at a model size divided by a
    // scale the sheet does not carry.
    const double t = textMm;
    const double small = smallMm;
    return PlateView(maxScaleDenominator: 20, 
      label: 'STAIR $mark - NOT DRAWN',
      view: View(
        name: 'NOT DRAWN',
        title: 'NOT DRAWN',
        scaleDenominator: 1,
        entities: <Ent>[
          Txt(
            id: Ids.next('nd'),
            layer: LayerCatalog.title,
            text: 'STAIR $mark - NOT DRAWN',
            at: Pt(0, small * 6),
            heightMm: t,
          ),
          // The design's own words, not the plate's: the refusal already says
          // which input is missing, and a plate that paraphrases it sends the
          // reader to the stair page for a sentence it could have printed.
          Txt(
            id: Ids.next('nd'),
            layer: LayerCatalog.text,
            text: detail.refusal ??
                'The design reached no flights for this stair, so there is '
                    'nothing to draw.',
            at: Pt(0, 0),
            heightMm: small,
          ),
        ],
      ),
      elementRef: mark,
      layerSet: LayerCatalog.standard,
      notToScale: true,
    );
  }

  // ---------------------------------------------------------------- the plan

  PlateView _plan() {
    final ents = <Ent>[];
    final t = _model(textMm);
    final small = _model(smallMm);
    final f1 = flights.first;
    final f2 = flights.length > 1 ? flights[1] : flights.first;
    final landing = detail.landingMm;
    final totalW = f1.widthMm + space.flightGapMm + f2.widthMm;
    final run1 = f1.runMm;
    final run2 = f2.runMm;

    // The stairwell: the opening the flights and the landings sit in.
    final outline = <Pt>[
      Pt(-landing, 0),
      Pt(run1 + landing, 0),
      Pt(run1 + landing, totalW),
      Pt(-landing, totalW),
    ];
    ents.add(Poly(
      id: Ids.next('plan'),
      layer: LayerCatalog.outline,
      points: outline,
      closed: true,
    ));

    // Each flight: its two long edges and a line per tread.
    for (final f in flights) {
      final y0 = f.y0;
      ents.add(Seg(
        id: Ids.next('plan'),
        layer: LayerCatalog.outline,
        a: Pt(0, y0),
        b: Pt(f.runMm, y0),
      ));
      ents.add(Seg(
        id: Ids.next('plan'),
        layer: LayerCatalog.outline,
        a: Pt(0, y0 + f.widthMm),
        b: Pt(f.runMm, y0 + f.widthMm),
      ));
      // A half-turn stair turns: the second flight is climbed the other way, so
      // its treads are measured from the far end. Treads at the same x on both
      // flights read as one line crossing the well.
      final mirrored = f.index.isEven;
      for (var i = 1; i < f.goings; i++) {
        final x = mirrored ? f.runMm - i * f.goingMm : i * f.goingMm;
        // The tread stops short of the flight's own edge, the way a drawn line
        // does not touch the line it runs into: the two flights of a half-turn
        // stair share their tread positions, and treads drawn edge to edge
        // join across the well into one line the eye reads as a grid.
        ents.add(Seg(
          id: Ids.next('plan'),
          layer: LayerCatalog.tread,
          a: Pt(x, y0 + small * 0.7),
          b: Pt(x, y0 + f.widthMm - small * 0.7),
        ));
      }
    }

    // The mid landing and the top landing, with their edges.
    ents.add(Seg(
      id: Ids.next('plan'),
      layer: LayerCatalog.outline,
      a: Pt(-landing, 0),
      b: Pt(-landing, totalW),
    ));
    ents.add(Seg(
      id: Ids.next('plan'),
      layer: LayerCatalog.outline,
      a: Pt(0, f1.widthMm),
      b: Pt(-landing, f1.widthMm),
    ));
    ents.add(Seg(
      id: Ids.next('plan'),
      layer: LayerCatalog.outline,
      a: Pt(0, f1.widthMm + space.flightGapMm),
      b: Pt(-landing, f1.widthMm + space.flightGapMm),
    ));
    ents.add(Seg(
      id: Ids.next('plan'),
      layer: LayerCatalog.outline,
      a: Pt(run1, f1.widthMm),
      b: Pt(run1 + landing, f1.widthMm),
    ));
    ents.add(Seg(
      id: Ids.next('plan'),
      layer: LayerCatalog.outline,
      a: Pt(run1, f1.widthMm + space.flightGapMm),
      b: Pt(run1 + landing, f1.widthMm + space.flightGapMm),
    ));

    // The way up: an arrow with a tail and a head, labelled with its count.
    final yUp = f1.widthMm / 2;
    ents.add(Seg(
      id: Ids.next('plan'),
      layer: LayerCatalog.center,
      a: Pt(f1.goingMm * 0.6, yUp),
      b: Pt(run1 - f1.goingMm * 0.6, yUp),
    ));
    // The head is a fixed size on the paper, not a share of a going: at
    // 0.8 of a 293 mm going it printed 23 mm long and read as a bar of ink
    // with a point on it.
    final double headMm = _model(5);
    final double halfMm = _model(1.6);
    ents.add(SolidE(
      id: Ids.next('plan'),
      layer: LayerCatalog.center,
      points: <Pt>[
        Pt(run1 - f1.goingMm * 0.6, yUp),
        Pt(run1 - f1.goingMm * 0.6 + headMm, yUp - halfMm),
        Pt(run1 - f1.goingMm * 0.6 + headMm, yUp + halfMm),
      ],
    ));
    ents.add(Txt(
      id: Ids.next('plan'),
      layer: LayerCatalog.text,
      text: 'UP ${f1.risers}R',
      // In the gap between the flights, centred in it: a word set inside the
      // strip has a tread line through it, and a word taller than the gap
      // reaches the flight edge on the other side. Both are a sheet the
      // self-check refuses.
      // Inside the flight, in a bay between two treads: a word that runs
      // across a tread is a word with a line through it, and the gap between
      // the flights is not tall enough to hold a line of text.
      at: Pt(
          (run1 * 0.35 / f1.goingMm).floorToDouble() * f1.goingMm +
              (f1.goingMm - TextMetrics.widthMm('UP ${f1.risers}R', t)) / 2,
          yUp + small * 1.2),
      heightMm: t,
    ));
    // The second flight is climbed the other way, so its arrow runs the other
    // way: one arrow on a half-turn stair says the stair goes up once, and the
    // man on the landing has to work out the rest.
    if (flights.length > 1) {
      final double y2 = f2.y0 + f2.widthMm / 2;
      ents.add(Seg(
        id: Ids.next('plan'),
        layer: LayerCatalog.center,
        a: Pt(run2 - f2.goingMm * 0.6, y2),
        b: Pt(f2.goingMm * 0.6, y2),
      ));
      ents.add(SolidE(
        id: Ids.next('plan'),
        layer: LayerCatalog.center,
        points: <Pt>[
          Pt(f2.goingMm * 0.6, y2),
          Pt(f2.goingMm * 0.6 - headMm, y2 - halfMm),
          Pt(f2.goingMm * 0.6 - headMm, y2 + halfMm),
        ],
      ));
      // The count is in the section's own title; here the arrow says the
      // direction, and a word set across the tread lines is a word with a
      // tread through it.
    }

    // The cut lines. A flight runs along x, so a section that shows its risers
    // is cut along x: the line lies in the flight's own strip, and the arrows
    // look across it. A cross section is the one cut across the run.
    ents.add(SectionCutE(
      id: Ids.next('plan'),
      layer: LayerCatalog.section,
      // A third of the way across, not the middle: the middle is the walk
      // line, and the arrow that says which way the flight climbs is drawn
      // there. A cut line laid on the arrow prints a black bar over it.
      // The cut runs from outside the outline: its letter is the far end of
      // the line, and a letter set inside the landing lands on its bars.
      a: Pt(-landing - small, f1.y0 + f1.widthMm * 0.32),
      b: Pt(run1 + small * 6, f1.y0 + f1.widthMm * 0.32),
      letter: 'A',
      arrowMm: _model(6),
      lookRight: false,
    ));
    if (flights.length > 1) {
      ents.add(SectionCutE(
        id: Ids.next('plan'),
        layer: LayerCatalog.section,
        a: Pt(-landing - small, f2.y0 + f2.widthMm * 0.32),
        b: Pt(run2 + small * 6, f2.y0 + f2.widthMm * 0.32),
        letter: 'B',
        arrowMm: _model(6),
        lookRight: false,
      ));
    }
    // C-C is cut across flight 1, between its start and its first tread.
    ents.add(SectionCutE(
      id: Ids.next('plan'),
      layer: LayerCatalog.section,
      a: Pt(run1 * 0.12, f1.y0 - small * 5),
      b: Pt(run1 * 0.12, f1.y0 + f1.widthMm + small * 5),
      letter: 'C',
      arrowMm: _model(6),
      lookRight: true,
    ));

    // The steel the plan names, drawn before it is called: a mark whose
    // leader ends in the empty part of a landing points at nothing, and the
    // fixer cannot tell which bar it means. Every bar a mark calls is drawn
    // here, at the spacing the schedule gives it, and the leader ends on it.
    final Map<String, StairBarMark> byTag = <String, StairBarMark>{
      for (final m in detail.marks) m.mark: m,
    };
    double spacingOf(String tag) {
      final StairBarMark? m = byTag[tag];
      final double sp = m?.spacingMm ?? 200;
      return sp <= 0 ? 200 : sp;
    }

    final double sp1 = spacingOf('S4A');
    final double sp4 = spacingOf('S4');
    final double firstBay = run1 * 0.12;
    // A landing's mesh is shown by its extent and its mark, not bar by bar: at
    // 200 mm on a 1:20 sheet the bars land every 10 mm, and a mesh drawn line
    // for line reads as a second set of treads. Three bars and the mark say
    // which way the steel runs; the schedule says how often.
    final List<double> s1aYs = <double>[
      for (var y = sp1, n = 0; y < f1.widthMm - 1 && n < 3; y += sp1, n++) y,
    ];
    final List<double> s4Xs = <double>[
      for (var x = -landing + sp4, n = 0; x < -1 && n < 3; x += sp4, n++) x,
    ];
    final double s3X = run1 * 0.25;

    // Where each mark's circle sits. It stands in a bay of the mesh, clear of
    // every bar, and a leader reaches from it to the bar it calls.
    final double bayX = s4Xs.length >= 2 ? (s4Xs[0] + s4Xs[1]) / 2 : -landing * 0.5;
    final double bayX2 = s4Xs.length >= 3 ? (s4Xs[1] + s4Xs[2]) / 2 : bayX;
    final Map<String, Pt> markAt = <String, Pt>{
      'S4A': Pt(bayX, sp1 * 4.5),
      'S4': Pt(bayX2, sp1 * 2.5),
      'S5': Pt(bayX, sp1 * 7),
    };

    // A bar is interrupted where its mark stands: a circle with a bar's line
    // through it is a call nobody can read.
    double radiusOf(String tag) {
      final int? n = markNumbers[tag];
      final StairBarMark? m = byTag[tag];
      if (n == null || m == null) return t;
      return math.max(
        t * 0.9,
        TextMetrics.widthMm('$n\u00D8${m.diameterMm.toStringAsFixed(0)}', t * 0.95) /
                2 +
            t * 0.5,
      );
    }

    bool hits(Pt a, Pt b, Pt c, double r) {
      final double gap = r + small * 0.5;
      if ((a.y - b.y).abs() < 1e-6) {
        if ((c.y - a.y).abs() > gap) return false;
        return c.x > math.min(a.x, b.x) - gap && c.x < math.max(a.x, b.x) + gap;
      }
      if ((a.x - b.x).abs() < 1e-6) {
        if ((c.x - a.x).abs() > gap) return false;
        return c.y > math.min(a.y, b.y) - gap && c.y < math.max(a.y, b.y) + gap;
      }
      return false;
    }

    void bar(Pt a, Pt b) {
      final List<(Pt, Pt)> pieces = <(Pt, Pt)>[(a, b)];
      final bool horizontal = (a.y - b.y).abs() < 1e-6;
      for (final MapEntry<String, Pt> e in markAt.entries) {
        final double r = radiusOf(e.key);
        final List<(Pt, Pt)> next = <(Pt, Pt)>[];
        for (final (Pt p, Pt q) in pieces) {
          if (!hits(p, q, e.value, r)) {
            next.add((p, q));
            continue;
          }
          final double gap = r + small * 0.5;
          if (horizontal) {
            final double dir = q.x > p.x ? 1 : -1;
            final double cut1 = e.value.x - dir * gap;
            final double cut2 = e.value.x + dir * gap;
            if ((cut1 - p.x) * dir > 0) {
              next.add((p, Pt(cut1, p.y)));
            }
            if ((q.x - cut2) * dir > 0) {
              next.add((Pt(cut2, q.y), q));
            }
          } else {
            final double dir = q.y > p.y ? 1 : -1;
            final double cut1 = e.value.y - dir * gap;
            final double cut2 = e.value.y + dir * gap;
            if ((cut1 - p.y) * dir > 0) {
              next.add((p, Pt(p.x, cut1)));
            }
            if ((q.y - cut2) * dir > 0) {
              next.add((Pt(q.x, cut2), q));
            }
          }
        }
        pieces
          ..clear()
          ..addAll(next);
      }
      for (final (Pt p, Pt q) in pieces) {
        ents.add(Seg(
          id: Ids.next('bar'),
          layer: LayerCatalog.mesh,
          a: p,
          b: q,
        ));
      }
    }

    // S4A: the landing's bottom bars that run along the flight, out of the
    // landing and past the kink. The design names them apart from S4, the bars
    // across the flights, and a schedule row that names a mark the drawing
    // never calls is a row the fixer cannot place.
    // flight. Drawn into the first bay so the reader sees them carry on.
    for (final double y in s1aYs) {
      bar(Pt(-landing, y), Pt(firstBay, y));
    }
    // S4: the landing's bottom steel, both ways.
    for (final double x in s4Xs) {
      bar(Pt(x, 0), Pt(x, totalW));
    }
    for (var y = f1.widthMm + space.flightGapMm + sp4, n = 0;
        y < totalW - 1 && n < 3;
        y += sp4, n++) {
      bar(Pt(-landing, y), Pt(0, y));
    }
    // S5: the top bars over the flight edge, laid across the landing.
    for (final double y in <double>[
      f1.widthMm,
      f1.widthMm + space.flightGapMm,
    ]) {
      bar(Pt(-landing, y), Pt(0, y));
    }
    // S3: distribution across the flight, drawn once, where the mark calls it.
    bar(Pt(s3X, f1.y0), Pt(s3X, f1.y0 + f1.widthMm));
    if (flights.length > 1) {
      bar(Pt(run2 * 0.7, f2.y0), Pt(run2 * 0.7, f2.y0 + f2.widthMm));
    }

    void markOnBar(String tag, Pt barPoint, Pt circle) {
      // The leader starts on the circle's edge, not at its centre: a leader
      // drawn from the centre runs through the mark's own words.
      final double r = radiusOf(tag);
      final double dx = barPoint.x - circle.x;
      final double dy = barPoint.y - circle.y;
      final double len = math.sqrt(dx * dx + dy * dy);
      final Pt from = len < 1e-9
          ? circle
          : Pt(circle.x + dx * r / len, circle.y + dy * r / len);
      ents.add(LeaderE(
        id: Ids.next('lead'),
        layer: LayerCatalog.dims,
        points: <Pt>[from, barPoint],
      ));
      ents.addAll(_barMark(tag, circle, t));
    }

    markOnBar('S4A', Pt(bayX, s1aYs.isEmpty ? sp1 : s1aYs.last), markAt['S4A']!);
    markOnBar('S4', Pt(s4Xs.isEmpty ? -landing : s4Xs.first, markAt['S4']!.y),
        markAt['S4']!);
    markOnBar('S5', Pt(bayX, f1.widthMm), markAt['S5']!);
    markOnBar('S3', Pt(s3X, f1.y0 + f1.widthMm * 0.8),
        Pt(s3X + small * 6, f1.y0 + f1.widthMm * 0.8));
    if (flights.length > 1) {
      markOnBar('S3', Pt(run2 * 0.7, f2.y0 + f2.widthMm * 0.8),
          Pt(run2 * 0.7 + small * 6, f2.y0 + f2.widthMm * 0.8));
    }

    // The level the flight starts from, on the plan as well as the section: a
    // plan that gives no level leaves the site to work out which floor it is.
    // Below the outline, clear of the landing's bars.
    ents.add(Txt(
      id: Ids.next('plan'),
      layer: LayerCatalog.text,
      text: '${f1.baseLevelMm < -0.5 ? '-' : '+'}'
          '${(f1.baseLevelMm.abs() / 1000).toStringAsFixed(3)} FLOOR LEVEL',
      at: Pt(-landing, -small * 5),
      heightMm: t,
    ));

    // A break line along the well: the two flights of a half-turn stair share
    // their tread positions, and without a break between them the plan reads
    // as one grid rather than two flights.
    final double breakY = f1.widthMm + space.flightGapMm / 2;
    final double zig = small * 0.8;
    final List<Pt> breakPts = <Pt>[];
    // Across the flights, not across the landings: a break line that runs into
    // the landing breaks the landing, which is not two drawings.
    for (var x = 0.0; x <= math.min(run1, run2); x += small * 4) {
      breakPts.add(Pt(x, breakY + (breakPts.length.isEven ? zig : -zig)));
    }
    ents.add(Poly(
      id: Ids.next('break'),
      layer: LayerCatalog.section,
      points: breakPts,
      closed: false,
    ));

    // The landing is dimensioned, not left to subtraction: a drawing where a
    // reader has to take 4984 - 2638 - 1173 is a drawing that will be read
    // wrong once, and that once is a wall in the wrong place.
    ents.add(DimE(
      id: Ids.next('plan'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: Pt(-landing, 0),
      p2: Pt(0, 0),
      // In the chain under the plan, beside the run and the opening: a
      // dimension drawn inside the landing is a dimension with the landing's
      // own bars through it.
      offsetMm: -small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
    ));

    // The dimensions the plan owns: the run, the two widths, the opening.
    ents.add(DimE(
      id: Ids.next('plan'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: Pt(0, 0),
      p2: Pt(run1, 0),
      offsetMm: -small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
    ));
    ents.add(DimE(
      id: Ids.next('plan'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: Pt(run1, 0),
      p2: Pt(run1 + landing, 0),
      offsetMm: -small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
    ));
    // The other axis. The plan carried its length and not its width: a reader
    // had 4984 across the top and nothing down the side, so the well and the
    // two flights had no number anywhere on the drawing. One chain, on the
    // side the landing leaves free.
    ents.add(DimE(
      id: Ids.next('plan'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: Pt(-landing, 0),
      p2: Pt(-landing, totalW),
      offsetMm: small * 6,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
    ));

    // The overall width, taken round the outside above the plan: a number
    // between two edges inside a drawing is a number with a line through it.
    ents.add(DimE(
      id: Ids.next('plan'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: Pt(-landing, totalW),
      p2: Pt(run1 + landing, totalW),
      offsetMm: small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
    ));

    return PlateView(maxScaleDenominator: 50, 
      label: 'STAIR $mark - PLAN',
      view: View(
        name: 'PLAN',
        title: 'PLAN',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: mark,
      layerSet: LayerCatalog.standard,
    );
  }

  // ------------------------------------------------- section along the flight

  /// A section along a flight: the cut line in the plan runs with the flight,
  /// because a section that shows ten risers was not cut across them.
  /// A level at [at], read off the risers: a line, the triangle that says the
  /// line is a level and not an edge, and the value in metres to three places.
  ///
  /// The mark is drawn on the landing side, [reach] millimetres along x, so it
  /// sits clear of the flight rather than across it.
  List<Ent> _level(
    double levelMm,
    Pt at,
    double reach,
    double small,
    double t,
  ) {
    final double side = reach.isNegative ? -1 : 1;
    final double lineEnd = at.x + side * small * 10;
    final String text = levelMm < -0.5
        ? '-${(levelMm.abs() / 1000).toStringAsFixed(3)}'
        : '+${(levelMm / 1000).toStringAsFixed(3)}';
    return <Ent>[
      Seg(
        id: Ids.next('lvl'),
        layer: LayerCatalog.dims,
        a: Pt(at.x, at.y),
        b: Pt(lineEnd, at.y),
      ),
      // The triangle points down onto the line, the way a level is marked.
      Poly(
        id: Ids.next('lvl'),
        layer: LayerCatalog.dims,
        points: <Pt>[
          Pt(lineEnd - small * 1.6, at.y + small * 2.2),
          Pt(lineEnd + small * 1.6, at.y + small * 2.2),
          Pt(lineEnd, at.y),
        ],
        closed: true,
      ),
      Txt(
        id: Ids.next('lvl'),
        layer: LayerCatalog.text,
        text: text,
        at: Pt(lineEnd + side * small * 0.6, at.y + small * 2.8),
        heightMm: t,
        align: side.isNegative ? HAlign.right : HAlign.left,
      ),
    ];
  }

  PlateView _longitudinal(FlightGeometry f, String letter) {
    final ents = <Ent>[];
    final t = _model(textMm);
    final small = _model(smallMm);
    final landing = detail.landingMm;

    final axis0 = f.start;
    final axis1 = f.end;
    final u = axis0.unitTo(axis1);
    final n = u.perpCcw;
    final thickness = f.thicknessMm;

    // The concrete: the steps on top, the soffit under them. The soffit is the
    // nosing line offset perpendicular by the waist, so the thickness measured
    // normal to the slope is the same at both ends and in the middle.
    final steps = <Pt>[const Pt(0, 0)];
    for (var i = 0; i < f.goings; i++) {
      final x = i * f.goingMm;
      final y = i * f.riserMm;
      steps.add(Pt(x, y + f.riserMm));
      steps.add(Pt(x + f.goingMm, y + f.riserMm));
    }
    final soffitTop = axis1 - n * thickness;
    final soffitBottom = axis0 - n * thickness;

    final concrete = <Pt>[...steps, soffitTop, soffitBottom];
    ents.add(Poly(
      id: Ids.next('secA'),
      layer: LayerCatalog.outline,
      points: concrete,
      closed: true,
    ));
    // One region, one hatch: the concrete is the whole section, the steps and
    // the waist together, and it is hatched once on its own outline.
    ents.add(HatchE(
      id: Ids.next('secA'),
      layer: LayerCatalog.hatch,
      boundary: concrete,
      pattern: HatchPattern.concrete45,
      spacingMm: 1.2,
    ));
    // The nosing line is a reference for the waist, not an edge: thin, dashed,
    // and drawn over the hatch rather than under it.
    ents.add(Seg(
      id: Ids.next('secA'),
      layer: LayerCatalog.center,
      a: axis0,
      b: axis1,
    ));

    // The landings, at the foot and at the head of the flight.
    final footLanding = <Pt>[
      Pt(-landing, 0),
      Pt(0, 0),
      soffitBottom,
      Pt(-landing, soffitBottom.y),
    ];
    ents.add(Poly(
      id: Ids.next('secA'),
      layer: LayerCatalog.outline,
      points: footLanding,
      closed: true,
    ));
    final headLanding = <Pt>[
      axis1,
      Pt(f.runMm + landing, f.riseMm),
      Pt(f.runMm + landing, soffitTop.y),
      soffitTop,
    ];
    ents.add(Poly(
      id: Ids.next('secA'),
      layer: LayerCatalog.outline,
      points: headLanding,
      closed: true,
    ));

    // The bars the detailer lists, drawn where it says they run.
    ents.addAll(_bottomBars(axis0, axis1, n, thickness, small, t));
    ents.addAll(_topBars(axis1, n, small, t));

    // The levels, at the foot and at the head. Both are added up from the
    // risers of the flights below, so a level cannot say one thing while the
    // section draws another.
    ents.addAll(_level(f.baseLevelMm, const Pt(0, 0), -landing, small, t));
    ents.addAll(_level(f.headLevelMm, Pt(f.runMm, f.riseMm), landing, small, t));

    // The slope line and the angle it makes, from the same two points the
    // drawing is built on.
    ents.add(DimE(
      id: Ids.next('secA'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.angular,
      p1: axis1,
      p2: Pt(f.runMm, f.riserMm),
      offsetMm: small * 26,
      decimals: 2,
      arrowMm: _model(2.5),
      dimLinePoint: axis0,
    ));
    ents.add(DimE(
      id: Ids.next('secA'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(f.runMm, 0),
      offsetMm: -small * 4,
      decimals: 0,
      arrowMm: _model(2.5),
      textOverride: 'RUN ${f.runMm.toStringAsFixed(0)} mm',
    ));
    ents.add(DimE(
      id: Ids.next('secA'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: axis1,
      p2: Pt(f.runMm, 0),
      offsetMm: small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
    ));
    // The waist, named where it can be read: a leader out of the band to a
    // horizontal word, not a dimension turned on its end.
    final waistAt = axis0 + (axis1 - axis0) * 0.45 - n * (thickness * 0.5);
    ents.add(LeaderE(
      id: Ids.next('secA'),
      layer: LayerCatalog.dims,
      points: <Pt>[waistAt, waistAt - n * (small * 6), waistAt - n * (small * 6) + Pt(small * 8, 0)],
    ));
    ents.add(Txt(
      id: Ids.next('secA'),
      layer: LayerCatalog.text,
      text: 'WAIST ${thickness.toStringAsFixed(0)}',
      at: waistAt - n * (small * 6) + Pt(small * 9, -t * 0.35),
      heightMm: t,
    ));

    ents.addAll(_barMark('S1', Pt(f.runMm * 0.30, -thickness - small * 3), t));
    ents.addAll(_barMark('S2', Pt(f.runMm * 0.62, f.riseMm * 0.62 + small * 9), t));
    ents.addAll(_barMark('N1', Pt(f.goingMm * 0.4, f.riserMm * 3.4), t));

    return PlateView(maxScaleDenominator: 20, 
      // In words: "10R / 9G" reads as "10R / 90" at 2.5 mm, and a title that
      // prints a number the drawing does not have is worse than a long one.
      label: 'STAIR $mark - SECTION $letter-$letter  (FLIGHT ${f.index}: '
          '${f.risers} RISERS / ${f.goings} GOINGS)',
      view: View(
        name: 'SECTION $letter-$letter',
        title: 'SECTION $letter-$letter',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: mark,
      detailOf: '$letter-$letter',
      layerSet: LayerCatalog.standard,
    );
  }

  List<Ent> _bottomBars(
    Pt a0,
    Pt a1,
    Pt n,
    double thickness,
    double small,
    double textMm,
  ) {
    final out = <Ent>[];
    final u = a0.unitTo(a1);
    // Inside the waist: below the nosing line, a cover and a bar radius up from
    // the soffit, and no further than the concrete it is cast in.
    final inset = n * -(thickness - input.coverMm! - input.barMm / 2);
    final p0 = a0 + inset + u * (small * 2);
    final p1 = a1 + inset - u * (small * 2);
    out.add(Seg(
      id: Ids.next('steel'),
      layer: LayerCatalog.mainSteel,
      a: p0,
      b: p1,
    ));
    return out;
  }

  List<Ent> _topBars(Pt a1, Pt n, double small, double textMm) {
    final out = <Ent>[];
    final u = Pt(1, 0);
    final p0 = a1 - n * (input.coverMm! + input.barMm / 2) - u * (small * 6);
    final p1 = a1 - n * (input.coverMm! + input.barMm / 2) + u * (small * 4);
    out.add(Seg(
      id: Ids.next('steel'),
      layer: LayerCatalog.mainSteel,
      a: p0,
      b: p1,
    ));
    return out;
  }

  // --------------------------------------------------- section across a flight

  /// A section across a flight: the slab's width and thickness, its bars in
  /// section. It cannot show risers, so it carries no flight counts.
  PlateView _cross(String letter) {
    final f = flights.first;
    final ents = <Ent>[];
    final t = _model(textMm);
    final small = _model(smallMm);
    final w = f.widthMm;
    final th = f.thicknessMm;

    ents.add(Poly(
      id: Ids.next('secB'),
      layer: LayerCatalog.outline,
      points: <Pt>[Pt(0, 0), Pt(w, 0), Pt(w, th), Pt(0, th)],
      closed: true,
    ));
    ents.add(HatchE(
      id: Ids.next('secB'),
      layer: LayerCatalog.hatch,
      boundary: <Pt>[Pt(0, 0), Pt(w, 0), Pt(w, th), Pt(0, th)],
      pattern: HatchPattern.concrete45,
      spacingMm: 1.2,
    ));

    // The main bars, as dots at the detailer's spacing, and the distribution
    // bars over them.
    final spacing = detail.marks
        .firstWhere((m) => m.mark == 'S1', orElse: () => detail.marks.first)
        .spacingMm;
    var x = input.coverMm! + input.barMm / 2;
    while (x < w - input.coverMm!) {
      ents.add(CircleE(
        id: Ids.next('secB'),
        layer: LayerCatalog.mainSteel,
        center: Pt(x, input.coverMm! + input.barMm / 2),
        // A 12 mm bar at 1:20 is 0.6 mm: drawn at its true radius it is a
        // dot the reader takes for a speck of the hatch. The section states
        // the bars, so they are drawn at a size that says 'bar'.
        radiusMm: math.max(input.barMm / 2, _model(0.75)),
      ));
      x += spacing;
    }
    // The upper layer, as dots too: a distribution bar runs along the flight,
    // so the section cuts it, and a cut bar is a dot. It was drawn as one long
    // line, which reads as the top of the hatch and left the section looking
    // like a single-layer slab.
    // Only when the design has top steel: a section that draws a second layer
    // nobody designed is a claim about steel that is not in the schedule.
    final bool hasTop =
        detail.marks.any((StairBarMark m) => (m.role ?? '').contains('top'));
    var xt = input.coverMm! + input.barMm / 2;
    while (hasTop && xt < w - input.coverMm!) {
      ents.add(CircleE(
        id: Ids.next('secB'),
        layer: LayerCatalog.mesh,
        center: Pt(xt, th - input.coverMm! - input.barMm / 2),
        radiusMm: math.max(input.barMm / 2, _model(0.6)),
      ));
      xt += spacing;
    }

    ents.add(DimE(
      id: Ids.next('secB'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: Pt(0, 0),
      p2: Pt(w, 0),
      offsetMm: -small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
    ));
    // The thickness is named on the longitudinal section, where the waist is
    // read; here the width is the dimension the cross section owns, and a second
    // number crowded against the bars is a number with a line through it.
    ents.addAll(_barMark('S3', Pt(w * 0.5, th + small * 2.5), t));
    // The cover, measured on the section that shows it: from the soffit to the
    // first bar. A section that draws bars without saying how far they sit
    // from the face leaves the fixer a bar to place by eye.
    ents.add(Txt(
      id: Ids.next('secB'),
      layer: LayerCatalog.text,
      text: 'COVER ${input.coverMm!.toStringAsFixed(0)}',
      at: Pt(-small * 3, th * 0.5),
      heightMm: t,
      align: HAlign.right,
    ));
    ents.add(Seg(
      id: Ids.next('secB'),
      layer: LayerCatalog.dims,
      a: Pt(-small * 2, th * 0.5),
      b: Pt(input.coverMm! * 0.5, input.coverMm! * 0.5 + 0.01),
    ));

    return PlateView(maxScaleDenominator: 20, 
      label: 'STAIR $mark - SECTION $letter-$letter  (CROSS)',
      view: View(
        name: 'SECTION $letter-$letter',
        title: 'SECTION $letter-$letter',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: mark,
      detailOf: '$letter-$letter',
      layerSet: LayerCatalog.standard,
    );
  }

  List<Ent> _barMark(String tag, Pt at, double textMm) {
    final n = markNumbers[tag];
    if (n == null) return const <Ent>[];
    final mark = detail.marks.firstWhere((m) => m.mark == tag);
    return <Ent>[
      BarMarkE(
        id: Ids.next('mark'),
        layer: LayerCatalog.rebar,
        center: at,
        // The circle has to hold its own call: a mark whose text is wider than
        // the circle is a call with a piece missing.
        radiusMm: math.max(
          textMm * 0.9,
          TextMetrics.widthMm('${n}\u00D8${mark.diameterMm.toStringAsFixed(0)}',
                  textMm * 0.95) /
              2 +
              textMm * 0.5,
        ),
        number: n,
        diameterMm: mark.diameterMm,
        barTag: tag,
      ),
    ];
  }

  // -------------------------------------------------------------- the schedule

  /// The bar schedule, generated from the detailer's marks: one row per mark,
  /// and no row that has no mark.
  PlateView schedule() {
    final ents = <Ent>[];
    final rowH = _model(6);
    final colW = <double>[
      _model(12),
      _model(14),
      _model(12),
      _model(14),
      _model(14),
      _model(20),
      _model(16),
      _model(18),
    ];
    final headers = <String>[
      'MARK',
      'BAR',
      'No.',
      'SPACING',
      'CUT LEN',
      'SHAPE',
      'BENDS',
      'MASS kg',
    ];
    final numbers = markNumbers;
    final marks = detail.marks;
    final width = colW.fold<double>(0, (a, b) => a + b);

    // The grid, from the rows that are actually there: the header, one row per
    // mark, and a border on all four sides. A frame counted from a constant
    // leaves the last row outside it.
    final bands = marks.length + 1;
    final top = 0.0;
    final bottom = -bands * rowH;
    for (var i = 0; i <= bands; i++) {
      final y = top - i * rowH;
      ents.add(Seg(
        id: Ids.next('sched'),
        layer: LayerCatalog.outline,
        a: Pt(0, y),
        b: Pt(width, y),
      ));
    }
    var x = 0.0;
    for (var c = 0; c <= colW.length; c++) {
      ents.add(Seg(
        id: Ids.next('sched'),
        layer: LayerCatalog.outline,
        a: Pt(x, top),
        b: Pt(x, bottom),
      ));
      if (c < colW.length) x += colW[c];
    }

    // The header, then a row per mark.
    var cx = 0.0;
    for (var c = 0; c < headers.length; c++) {
      ents.add(Txt(
        id: Ids.next('sched'),
        layer: LayerCatalog.title,
        text: headers[c],
        at: Pt(cx + _model(1), -rowH * 0.65),
        heightMm: _model(2.5),
      ));
      cx += colW[c];
    }
    for (var r = 0; r < marks.length; r++) {
      final m = marks[r];
      final y = -rowH * (r + 1) - rowH * 0.65;
      final cells = <String>[
        '${numbers[m.mark] ?? '-'}',
        '\u00D8${m.diameterMm.toStringAsFixed(0)}',
        '${m.count}',
        '@${m.spacingMm.toStringAsFixed(0)}',
        m.cutLengthMm.toStringAsFixed(0),
        m.shape,
        '${_bends(m.shape)}',
        (m.cutLengthMm / 1000 * m.count * _unitMass(m.diameterMm))
            .toStringAsFixed(1),
      ];
      var x2 = 0.0;
      for (var c = 0; c < cells.length; c++) {
        ents.add(Txt(
          id: Ids.next('sched'),
          layer: LayerCatalog.text,
          text: cells[c],
          at: Pt(x2 + _model(1), y),
          heightMm: _model(2.5),
        ));
        x2 += colW[c];
      }
    }
    ents.add(Txt(
      id: Ids.next('sched'),
      layer: LayerCatalog.title,
      text: 'BAR SCHEDULE - STAIR $mark',
      at: Pt(0, rowH * 0.8),
      heightMm: _model(2.5),
    ));

    return PlateView(
      label: 'BAR SCHEDULE',
      view: View(
        name: 'SCHEDULE',
        title: 'BAR SCHEDULE',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: mark,
      // The table is built at the plate's own denominator, so that is the only
      // scale it may be drawn at: placed at any other, its 2.5 mm words print at
      // the ratio between the two. It declared no maximum at all, and a drawing
      // that does not say how small it may print is a drawing the composer has
      // to refuse by name - which it did, and the whole stair plate with it.
      maxScaleDenominator: scaleDenominator,
      layerSet: LayerCatalog.standard,
    );
  }

  static int _bends(String shape) {
    final s = shape.toLowerCase();
    if (s.contains('two cranks')) return 4;
    if (s.contains('crank')) return 2;
    if (s.contains('nosing')) return 1;
    return 0;
  }

  /// Unit mass of a bar, kg per metre: d^2 / 162.
  static double _unitMass(double d) => d * d / 162;
}
