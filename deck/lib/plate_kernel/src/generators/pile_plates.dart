// S-04 and S-03B: the pile layout and one cap's detail, as kernel plates.
//
// The set's own register said S-04 and S-03B were not applicable because the
// building had no pile-classified footing. It has them now - the caps engine
// designs one per column on the soil's own capacity - so both plates exist, and
// they exist together: a layout with no cap detail is a sheet a fixer cannot
// build from, and a cap detail with no layout is a cap with no place.
//
// Nothing here decides a number. The caps, the piles and their centres are the
// design's own (`PileCapOnPlan` and `PileCapAtColumn`); this file places them on
// paper, names them, and says which of the sentences on the sheet are practice.
library;

import 'dart:math' as math;

import '../entity.dart';
import '../geom.dart';
import '../plate_view.dart';
import 'schedule_table.dart';
import '../register.dart';

/// One cap as S-04 draws it: where it stands and what it holds.
class PilePlanCap {
  const PilePlanCap({
    required this.mark,
    required this.xMm,
    required this.yMm,
    required this.lengthMm,
    required this.widthMm,
    required this.pileDiameterMm,
    required this.pileFractions,
    required this.pileLengthM,
    this.leastSpacingMm,
    this.overLimit = false,
  });

  final String mark;
  final double xMm, yMm;
  final double lengthMm, widthMm, pileDiameterMm;

  /// Each pile's centre as a fraction of the cap's length and width: the same
  /// pair the cap was designed on.
  final List<(double, double)> pileFractions;
  final double pileLengthM;
  final double? leastSpacingMm;

  int get count => pileFractions.length;

  /// True when a row of the cap's own design is over its limit. The plate marks
  /// the cap and names the sheet that says which row: a plan that draws a cap
  /// that does not close, and says nothing, is a plan that reads as a pass.
  final bool overLimit;

  /// The setout distance from a pile's centre to the cap's face, mm: the number
  /// a setting-out man measures with a tape, and the one number on this plate
  /// that the design holds and the drawing did not print. It is the smallest
  /// such distance over both directions, because the nearest face is the one
  /// that governs the setout.
  double get edgeMm {
    var best = double.infinity;
    for (final (double fx, double fy) in pileFractions) {
      best = math.min(best, math.min(fx, 1 - fx) * lengthMm);
      best = math.min(best, math.min(fy, 1 - fy) * widthMm);
    }
    return best.isFinite ? best : 0;
  }
}

const String _layerGrid = 'grid';
const String _layerCaps = 'pilecaps';
const String _layerPiles = 'piles';
const String _layerDims = 'dims';
const String _layerText = 'text';

/// The axis letters and numbers a plan puts on its bubbles.
String _axisNumber(int i) {
  var n = i + 1;
  var out = '';
  do {
    out = String.fromCharCode(48 + n % 10) + out;
    n = n ~/ 10;
  } while (n > 0);
  return out;
}

String _axisLetter(int i) {
  var n = i;
  var out = '';
  do {
    out = String.fromCharCode(65 + n % 26) + out;
    n = n ~/ 26 - 1;
  } while (n >= 0);
  return out;
}

/// S-04: every cap on the building's grid, every pile at the centre the cap was
/// checked at, and the schedule that names them.
class PileLayoutPlate {
  /// The number this plate is. A register entry that says built names the code
  /// that draws it, and this is that name.
  static const String plateNumber = PlateRegister.pileLayout;

  const PileLayoutPlate({
    required this.xAtMm,
    required this.yAtMm,
    required this.caps,
    this.scaleDenominator = 50,
    this.printedTextMm = 2.5,
    this.pileCapacityKn,
    this.unplaced = const <String>[],
    this.notes = const <String>[],
  });

  /// The axis positions, in millimetres from the model's origin.
  final List<double> xAtMm;
  final List<double> yAtMm;
  final List<PilePlanCap> caps;
  final double scaleDenominator;
  final double printedTextMm;

  /// The allowable capacity one pile was counted against, kN. Printed because a
  /// checker asks for it and it is the number the count came from.
  final double? pileCapacityKn;

  /// The caps the design made that this grid has no column for: named, and not
  /// drawn. A cap drawn at the origin is a cap at a place somebody will build.
  final List<String> unplaced;

  /// Sentences the plate owes its reader, in the language it is printed in.
  final List<String> notes;

  /// The plan's own extent, cap edges included: what the plate is measured on.
  ({double minX, double maxX, double minY, double maxY}) get _bounds {
    var minX = xAtMm.isEmpty ? 0.0 : xAtMm.first;
    var maxX = xAtMm.isEmpty ? 0.0 : xAtMm.last;
    var minY = yAtMm.isEmpty ? 0.0 : yAtMm.first;
    var maxY = yAtMm.isEmpty ? 0.0 : yAtMm.last;
    for (final PilePlanCap c in caps) {
      minX = math.min(minX, c.xMm - c.lengthMm / 2);
      maxX = math.max(maxX, c.xMm + c.lengthMm / 2);
      minY = math.min(minY, c.yMm - c.widthMm / 2);
      maxY = math.max(maxY, c.yMm + c.widthMm / 2);
    }
    return (minX: minX, maxX: maxX, minY: minY, maxY: maxY);
  }

  List<PlateView> viewsAt(double d) => <PlateView>[plan(d), schedule(d)];

  /// The plan, with its grid, its bubbles and its dimension chains.
  PlateView plan(double d) {
    double m(double printedMm) => printedMm * d;
    final ({double minX, double maxX, double minY, double maxY}) b = _bounds;
    // The axis runs past the plan, and a cap on the end axis reaches that same
    // edge: the bubble stands clear of the concrete by its own radius.
    final double pad = m(6);
    final double leftTo = b.minX - pad, rightTo = b.maxX + pad;
    final double bottomTo = b.minY - pad, topTo = b.maxY + pad;
    final List<Ent> ents = <Ent>[];
    var id = 0;
    String next() => 's04-${id++}';

    for (final double x in xAtMm) {
      ents.add(Seg(id: next(), layer: _layerGrid, a: Pt(x, bottomTo), b: Pt(x, topTo)));
    }
    for (final double y in yAtMm) {
      ents.add(Seg(id: next(), layer: _layerGrid, a: Pt(leftTo, y), b: Pt(rightTo, y)));
    }
    // The bubbles: a number under the plan, a letter at its side, at both ends
    // so a reader at either edge can follow the axis. They stand past the end
    // of the grid line, not on it: a number with a grid line through it is the
    // one thing the self-check refuses and the one thing a reader cannot read.
    final double bubble = m(4.5);
    final double bubbleGap = m(2);
    for (var i = 0; i < xAtMm.length; i++) {
      for (final double y in <double>[bottomTo - bubble - bubbleGap, topTo + bubble + bubbleGap]) {
        ents.add(CircleE(
          id: next(),
          layer: _layerGrid,
          center: Pt(xAtMm[i], y),
          radiusMm: bubble,
        ));
        ents.add(Txt(
          id: next(),
          layer: _layerText,
          text: _axisNumber(i),
          at: Pt(xAtMm[i], y - m(1.2)),
          heightMm: m(3.2),
          align: HAlign.center,
        ));
      }
    }
    for (var i = 0; i < yAtMm.length; i++) {
      for (final double x in <double>[leftTo - bubble - bubbleGap, rightTo + bubble + bubbleGap]) {
        ents.add(CircleE(
          id: next(),
          layer: _layerGrid,
          center: Pt(x, yAtMm[i]),
          radiusMm: bubble,
        ));
        ents.add(Txt(
          id: next(),
          layer: _layerText,
          text: _axisLetter(i),
          at: Pt(x, yAtMm[i] - m(1.2)),
          heightMm: m(3.2),
          align: HAlign.center,
        ));
      }
    }

    // The caps and their piles: a rectangle per cap, a circle at every centre
    // the cap was designed on.
    for (final PilePlanCap c in caps) {
      final double l = c.lengthMm, w = c.widthMm;
      ents.add(Poly(
        id: next(),
        layer: _layerCaps,
        points: <Pt>[
          Pt(c.xMm - l / 2, c.yMm - w / 2),
          Pt(c.xMm + l / 2, c.yMm - w / 2),
          Pt(c.xMm + l / 2, c.yMm + w / 2),
          Pt(c.xMm - l / 2, c.yMm + w / 2),
        ],
        closed: true,
      ));
      for (final (double fx, double fy) in c.pileFractions) {
        ents.add(CircleE(
          id: next(),
          layer: _layerPiles,
          center: Pt(c.xMm - l / 2 + fx * l, c.yMm - w / 2 + fy * w),
          radiusMm: c.pileDiameterMm / 2,
        ));
      }
      // The tag is the column's own code, and the count and the diameter stand
      // under it: the two numbers a piling rig orders from. The two words are
      // set apart by more than a line height - written 2 mm apart they printed
      // one on the other, which is the pair the self-check named.
      ents.add(Txt(
        id: next(),
        layer: _layerText,
        text: c.mark,
        at: Pt(c.xMm + l / 2 + m(1.5),
            c.yMm + w / 2 + m(c.overLimit ? 8.6 : 5.4)),
        heightMm: m(3.2),
      ));
      ents.add(Txt(
        id: next(),
        layer: _layerText,
        text: '${c.count} \u00d7 \u03c6${c.pileDiameterMm.toStringAsFixed(0)}',
        at: Pt(c.xMm + l / 2 + m(1.5),
            c.yMm + w / 2 + m(c.overLimit ? 4.8 : 1.6)),
        heightMm: m(2.6),
      ));
      // A cap whose section is over a limit says so on the plan, in words, and
      // sends the reader to the sheet that names the row. The mark is a word and
      // not a symbol: a symbol on a plan is read as a setting-out note.
      if (c.overLimit) {
        ents.add(Txt(
          id: next(),
          layer: _layerText,
          // Two words, on the tag's own line and to its left: a sentence here
          // runs across the next grid line, and a word crossed by a line is
          // what the sheet check refuses. The sentence itself is in the notes,
          // which is where a reader has room for it.
          text: 'OVER LIMIT',
          at: Pt(c.xMm + l / 2 + m(1.5), c.yMm + w / 2 + m(1.6)),
          heightMm: m(2.6),
        ));
      }
    }

    // The bays and the overall, outside the bubbles: a plan whose only
    // distances are the caps' sizes is a plan a man cannot set out.
    // The chain runs past the bubbles, not through them: the bubble stands
    // 6.5 mm outside the grid and a chain at 7 mm cut every axis number.
    final double chainY = bottomTo - m(14);
    for (var i = 0; i + 1 < xAtMm.length; i++) {
      ents.add(Seg(
        id: next(),
        layer: _layerDims,
        a: Pt(xAtMm[i], chainY),
        b: Pt(xAtMm[i + 1], chainY),
      ));
      ents.add(Txt(
        id: next(),
        layer: _layerDims,
        text: (xAtMm[i + 1] - xAtMm[i]).toStringAsFixed(0),
        at: Pt((xAtMm[i] + xAtMm[i + 1]) / 2, chainY + m(1.4)),
        heightMm: m(2.6),
        align: HAlign.center,
      ));
    }
    if (xAtMm.length > 1) {
      final double overallY = chainY - m(6);
      ents.add(Seg(
        id: next(),
        layer: _layerDims,
        a: Pt(xAtMm.first, overallY),
        b: Pt(xAtMm.last, overallY),
      ));
      ents.add(Txt(
        id: next(),
        layer: _layerDims,
        text: (xAtMm.last - xAtMm.first).toStringAsFixed(0),
        at: Pt((xAtMm.first + xAtMm.last) / 2, overallY + m(1.4)),
        heightMm: m(2.6),
        align: HAlign.center,
      ));
    }
    final double chainX = leftTo - m(14);
    for (var i = 0; i + 1 < yAtMm.length; i++) {
      ents.add(Seg(
        id: next(),
        layer: _layerDims,
        a: Pt(chainX, yAtMm[i]),
        b: Pt(chainX, yAtMm[i + 1]),
      ));
      ents.add(Txt(
        id: next(),
        layer: _layerDims,
        text: (yAtMm[i + 1] - yAtMm[i]).toStringAsFixed(0),
        at: Pt(chainX - m(1.4), (yAtMm[i] + yAtMm[i + 1]) / 2),
        heightMm: m(2.6),
        align: HAlign.right,
      ));
    }

    return PlateView(maxScaleDenominator: 100, 
      label: 'PILE LAYOUT',
      elementRef: 'S-04',
      notes: <String>[
        ...notes,
        if (unplaced.isNotEmpty)
          '${unplaced.length} cap(s) are not on this grid and are not drawn: '
              '${unplaced.join(', ')}',
        if (caps.any((PilePlanCap c) => c.overLimit))
          'A row of the section is over its limit on '
              '${caps.where((PilePlanCap c) => c.overLimit).map((PilePlanCap c) => c.mark).join(', ')}: '
              'the row is named on the cap detail, S-03B. The cap is drawn '
              'here so its piles are set out; it is not a cap that closes.',
      ],
      view: View(
        name: 'PILE LAYOUT',
        title: 'PILE LAYOUT',
        scaleDenominator: d,
        entities: ents,
      ),
    );
  }

  /// The caps as a table: one row per cap, so a mark on the plan and a row here
  /// are one cap.
  PlateView schedule(double d) => ScheduleTable(
    title: 'PILE SCHEDULE',
    scaleDenominator: d,
    printedTextMm: printedTextMm,
    columns: const <ScheduleColumn>[
      ScheduleColumn('CAP', 20),
      ScheduleColumn('SIZE mm', 34),
      ScheduleColumn('PILES', 16),
      ScheduleColumn('\u03c6 mm', 16),
      ScheduleColumn('SPACING mm', 26),
      ScheduleColumn('EDGE mm', 20),
      ScheduleColumn('LENGTH m', 22),
    ],
    rows: <List<String>>[
      for (final PilePlanCap c in caps)
        <String>[
          c.mark,
          '${c.lengthMm.toStringAsFixed(0)}x${c.widthMm.toStringAsFixed(0)}',
          '${c.count}',
          c.pileDiameterMm.toStringAsFixed(0),
          c.leastSpacingMm?.toStringAsFixed(0) ?? '-',
          c.edgeMm.toStringAsFixed(0),
          c.pileLengthM.toStringAsFixed(2),
        ],
    ],
  ).view();
}

/// One cap as S-03B details it: the plan a fixer sets the piles out from, and
/// the section that gives the thickness, the cover and the steel.
class PileCapPlate {
  /// The number this plate is: the cap's detail sheet.
  static const String plateNumber = PlateRegister.pileCapDetail;

  const PileCapPlate({
    required this.mark,
    required this.lengthMm,
    required this.widthMm,
    required this.thicknessMm,
    required this.coverMm,
    required this.pileDiameterMm,
    required this.pileFractions,
    required this.columnBMm,
    required this.columnHMm,
    required this.barsX,
    required this.barsY,
    required this.bottomBarMm,
    this.topBarMm = 16,
    this.scaleDenominator = 20,
    this.printedTextMm = 2.5,
    this.notes = const <String>[],
  });

  final String mark;
  final double lengthMm, widthMm, thicknessMm, coverMm;
  final double pileDiameterMm;
  final List<(double, double)> pileFractions;
  final double columnBMm, columnHMm;

  /// The bottom mat, both ways: how many bars and of what diameter.
  final int barsX, barsY;
  final double bottomBarMm;
  final double topBarMm;

  final double scaleDenominator;
  final double printedTextMm;
  final List<String> notes;

  List<PlateView> viewsAt(double d) => <PlateView>[plan(d), section(d)];

  /// The cap in plan: its outline, its column, its piles, and the two sizes.
  PlateView plan(double d) {
    double m(double printedMm) => printedMm * d;
    final List<Ent> ents = <Ent>[];
    var id = 0;
    String next() => 's03b-${id++}';
    final double l = lengthMm, w = widthMm;
    ents.add(Poly(
      id: next(),
      layer: _layerCaps,
      points: <Pt>[Pt(0, 0), Pt(l, 0), Pt(l, w), Pt(0, w)],
      closed: true,
    ));
    ents.add(Poly(
      id: next(),
      layer: _layerCaps,
      points: <Pt>[
        Pt(l / 2 - columnBMm / 2, w / 2 - columnHMm / 2),
        Pt(l / 2 + columnBMm / 2, w / 2 - columnHMm / 2),
        Pt(l / 2 + columnBMm / 2, w / 2 + columnHMm / 2),
        Pt(l / 2 - columnBMm / 2, w / 2 + columnHMm / 2),
      ],
      closed: true,
    ));
    for (final (double fx, double fy) in pileFractions) {
      ents.add(CircleE(
        id: next(),
        layer: _layerPiles,
        center: Pt(fx * l, fy * w),
        radiusMm: pileDiameterMm / 2,
      ));
    }
    ents.add(Txt(
      id: next(),
      layer: _layerDims,
      text: '${l.toStringAsFixed(0)} x ${w.toStringAsFixed(0)}',
      at: Pt(l / 2, w + m(2)),
      heightMm: m(2.6),
      align: HAlign.center,
    ));
    return PlateView(maxScaleDenominator: 100, 
      label: '$mark - PLAN',
      elementRef: mark,
      notes: notes,
      groupKey: mark,
      view: View(
        name: 'PLAN',
        title: 'PLAN',
        scaleDenominator: d,
        entities: ents,
      ),
    );
  }

  /// The section through the cap: its thickness, the cover, the piles under it
  /// and the bottom mat with its marks.
  PlateView section(double d) {
    double m(double printedMm) => printedMm * d;
    final List<Ent> ents = <Ent>[];
    var id = 0;
    String next() => 's03b-s${id++}';
    final double l = lengthMm, t = thicknessMm;
    ents.add(Poly(
      id: next(),
      layer: _layerCaps,
      points: <Pt>[Pt(0, 0), Pt(l, 0), Pt(l, t), Pt(0, t)],
      closed: true,
    ));
    // The piles below the cap, drawn to their own diameter, under the centres
    // the plan gives them.
    for (final (double fx, double _) in pileFractions) {
      final double cx = fx * l;
      ents.add(Poly(
        id: next(),
        layer: _layerPiles,
        points: <Pt>[
          Pt(cx - pileDiameterMm / 2, -m(6)),
          Pt(cx + pileDiameterMm / 2, -m(6)),
          Pt(cx + pileDiameterMm / 2, 0),
          Pt(cx - pileDiameterMm / 2, 0),
        ],
        closed: true,
      ));
    }
    // The bottom mat, drawn as the bars a man counts in a section: one dot per
    // bar, at the cover the design states. A section at 1:5 with a single line
    // and a sentence beside it is a section nobody can measure steel off, and
    // the sentence is the only thing that would have said how many.
    final double barY = coverMm + bottomBarMm / 2;
    final int bars = barsX > 0 ? barsX : 1;
    final double across = l - 2 * coverMm;
    final double gap = bars > 1 ? across / (bars - 1) : 0;
    final double dot = math.max(bottomBarMm / 2, m(0.6));
    for (var i = 0; i < bars; i++) {
      ents.add(CircleE(
        id: next(),
        layer: 'bars',
        center: Pt(coverMm + gap * i, barY),
        radiusMm: dot,
      ));
    }
    // The top mesh: the same treatment, one cover down from the top, at the
    // bar the design gives it.
    if (topBarMm > 0) {
      final double topY = t - coverMm - topBarMm / 2;
      final double topDot = math.max(topBarMm / 2, m(0.6));
      final int topBars = gap > 0 ? ((across / gap).round() + 1) : 1;
      for (var i = 0; i < topBars; i++) {
        ents.add(CircleE(
          id: next(),
          layer: 'bars',
          center: Pt(coverMm + gap * i, topY),
          radiusMm: topDot,
        ));
      }
    }
    ents.add(Txt(
      id: next(),
      layer: _layerText,
      text: '$barsX \u03c6${bottomBarMm.toStringAsFixed(0)} bottom each way',
      at: Pt(0, -m(11)),
      heightMm: m(2.6),
    ));
    ents.add(Txt(
      id: next(),
      layer: _layerText,
      text: 'top ${topBarMm.toStringAsFixed(0)} mm mesh',
      at: Pt(0, -m(14.5)),
      heightMm: m(2.6),
    ));
    ents.add(Txt(
      id: next(),
      layer: _layerDims,
      // The word before each number, not a single letter: `t 450` prints as
      // `t450` at the sizes this sheet is read at, and `t450` was read off a
      // render as `1450` - a wrong thickness on a construction drawing, made by
      // a label. The letters are spelled out so the two numbers cannot run
      // together.
      text: 'THICKNESS ${t.toStringAsFixed(0)}   COVER '
          '${coverMm.toStringAsFixed(0)}',
      at: Pt(l / 2, t + m(2)),
      heightMm: m(2.6),
      align: HAlign.center,
    ));
    return PlateView(maxScaleDenominator: 20, 
      label: '$mark - SECTION',
      elementRef: mark,
      groupKey: mark,
      detailOf: mark,
      view: View(
        name: 'SECTION',
        title: 'SECTION',
        scaleDenominator: d,
        entities: ents,
      ),
    );
  }
}
