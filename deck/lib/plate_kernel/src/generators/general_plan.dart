/// The general arrangement: the grid, the columns, the beams and the panels of
/// one floor, with the axes named and the bays dimensioned.
///
/// Nothing here decides a size: the grid, the columns and the beams come from
/// the building model. The plan places them and names them.
library;

import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import '../plate_view.dart';

/// One grid line: its name and where it sits, in millimetres from the origin.
class GridLine {
  const GridLine(this.name, this.atMm);

  final String name;
  final double atMm;
}

/// A column as the plan draws it.
class PlanColumn {
  const PlanColumn({
    required this.mark,
    required this.xMm,
    required this.yMm,
    required this.wMm,
    required this.hMm,
  });

  final String mark;
  final double xMm, yMm, wMm, hMm;
}

/// A beam as the plan draws it: a line with a width.
class PlanBeam {
  const PlanBeam({
    required this.mark,
    required this.x0Mm,
    required this.y0Mm,
    required this.x1Mm,
    required this.y1Mm,
    this.widthMm = 250,
    this.note = '',
  });

  final String mark;
  final double x0Mm, y0Mm, x1Mm, y1Mm;
  final double widthMm;

  /// What the beam is, printed beside its mark: the section the design gave it,
  /// such as `250x600`. Empty when the model holds no size, and then the plate
  /// prints the mark alone rather than a size nobody chose.
  final String note;
}

/// A slab panel: its bay and the mark the slab schedule gives it.
class PlanPanel {
  const PlanPanel({
    required this.mark,
    required this.x0Mm,
    required this.y0Mm,
    required this.x1Mm,
    required this.y1Mm,
    this.note = '',
  });

  final String mark;
  final double x0Mm, y0Mm, x1Mm, y1Mm;

  /// What the panel carries besides its mark, such as its thickness and soffit
  /// level on a formwork plan. Empty means the model does not hold it.
  final String note;
}

/// A footing as a plan draws it: the pad, centred on the column it carries.
class PlanFooting {
  const PlanFooting({
    required this.mark,
    required this.xMm,
    required this.yMm,
    required this.wMm,
    required this.hMm,
    this.note = '',
  });

  final String mark;

  /// The centre of the pad, in model millimetres: a footing is under its
  /// column, and the design gives the pad's size, not where it sits.
  final double xMm, yMm;
  final double wMm, hMm;

  /// The pad's size as the schedule states it, such as `2000x2000x450`.
  final String note;
}

/// What the general plan needs.
class GeneralPlanInput {
  const GeneralPlanInput({
    required this.title,
    required this.xLines,
    required this.yLines,
    this.columns = const <PlanColumn>[],
    this.beams = const <PlanBeam>[],
    this.panels = const <PlanPanel>[],
    this.footings = const <PlanFooting>[],
  });

  final String title;
  final List<GridLine> xLines;
  final List<GridLine> yLines;
  final List<PlanColumn> columns;
  final List<PlanBeam> beams;
  final List<PlanPanel> panels;
  final List<PlanFooting> footings;

  double get widthMm =>
      xLines.isEmpty ? 0 : xLines.last.atMm - xLines.first.atMm;
  double get heightMm =>
      yLines.isEmpty ? 0 : yLines.last.atMm - yLines.first.atMm;
}

/// Builds the general arrangement.
class GeneralPlan {
  const GeneralPlan({
    required this.input,
    this.scaleDenominator = 100,
    this.printedTextMm = 2.5,
  });

  final GeneralPlanInput input;
  final double scaleDenominator;
  final double printedTextMm;

  double _model(double printedMm) => printedMm * scaleDenominator;

  double get _x0 => input.xLines.isEmpty ? 0 : input.xLines.first.atMm;
  double get _y0 => input.yLines.isEmpty ? 0 : input.yLines.first.atMm;

  List<PlateView> views() => <PlateView>[view()];

  PlateView view() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final small = _model(2.0);
    final w = input.widthMm;
    final h = input.heightMm;
    final bubble = _model(5.5);
    // The dimension chain sits between the plan and the axis bubbles: a bubble
    // inside the chain is a name with a dimension line through it.
    // The band outside the plan is set in printed millimetres, and it is kept
    // tight: a chain at 16 printed millimetres and an overall at 28 pushed the
    // drawing's own box to twice the drawing, which cost the sheet a scale -
    // a plan that fits at 1:20 was printed at 1:50 because the annotation
    // around it was wider than the building.
    final chain = small * 6;
    // The order from the plan outwards: the chain, the overall size, then the
    // axis bubbles. A bubble inside a dimension line is a name with a line
    // through it.
    final overall = chain + small * 5;
    final out = overall + small * 4;

    for (final l in input.xLines) {
      final x = l.atMm - _x0;
      ents.add(Seg(
        id: Ids.next('ga'),
        layer: LayerCatalog.center,
        a: Pt(x, -out),
        b: Pt(x, h + out),
      ));
      _bubble(ents, l.name, Pt(x, -out - bubble), bubble);
    }
    for (final l in input.yLines) {
      final y = l.atMm - _y0;
      ents.add(Seg(
        id: Ids.next('ga'),
        layer: LayerCatalog.center,
        a: Pt(-out, y),
        b: Pt(w + out, y),
      ));
      _bubble(ents, l.name, Pt(-out - bubble, y), bubble);
    }

    for (final b in input.beams) {
      final half = b.widthMm / 2;
      final horizontal = (b.y0Mm - b.y1Mm).abs() < 0.01;
      final a = Pt(b.x0Mm - _x0, b.y0Mm - _y0);
      final c = Pt(b.x1Mm - _x0, b.y1Mm - _y0);
      ents.add(Seg(
        id: Ids.next('ga'),
        layer: LayerCatalog.outline,
        a: horizontal ? Pt(a.x, a.y - half) : Pt(a.x - half, a.y),
        b: horizontal ? Pt(c.x, c.y - half) : Pt(c.x - half, c.y),
      ));
      ents.add(Seg(
        id: Ids.next('ga'),
        layer: LayerCatalog.outline,
        a: horizontal ? Pt(a.x, a.y + half) : Pt(a.x + half, a.y),
        b: horizontal ? Pt(c.x, c.y + half) : Pt(c.x + half, c.y),
      ));
      // A beam plan that draws the beams and does not name them is a grid with
      // lines on it: the mark is what the schedule and the detail sheet are
      // found by.
      if (b.mark.isNotEmpty) {
        final double mid = horizontal ? (a.x + c.x) / 2 : (a.y + c.y) / 2;
        ents.add(Txt(
          id: Ids.next('ga'),
          layer: LayerCatalog.text,
          text: b.note.isEmpty ? b.mark : '${b.mark} ${b.note}',
          at: horizontal
              ? Pt(mid, a.y + half + _model(2.0))
              : Pt(a.x + half + _model(2.0), mid),
          heightMm: _model(2.5),
        ));
      }
    }

    for (final col in input.columns) {
      ents.add(Poly(
        id: Ids.next('ga'),
        layer: LayerCatalog.outline,
        points: <Pt>[
          Pt(col.xMm - _x0, col.yMm - _y0),
          Pt(col.xMm - _x0 + col.wMm, col.yMm - _y0),
          Pt(col.xMm - _x0 + col.wMm, col.yMm - _y0 + col.hMm),
          Pt(col.xMm - _x0, col.yMm - _y0 + col.hMm),
        ],
        closed: true,
      ));
      // The column's own mark, inside it: the plan is the sheet that ties a
      // column to its section, and a column with no name ties to nothing.
      if (col.mark.isNotEmpty) {
        ents.add(Txt(
          id: Ids.next('ga'),
          layer: LayerCatalog.text,
          text: col.mark,
          at: Pt(col.xMm - _x0 + col.wMm + t * 0.5,
              col.yMm - _y0 + col.hMm + t * 0.5),
          heightMm: t,
          align: HAlign.left,
          valign: VAlign.baseline,
        ));
      }
    }

    // The pads first: a footing plan is read for where the concrete is, and a
    // pad drawn over its column hides the column mark rather than the pad.
    //
    // Each pad carries a small square inside it and nothing else: a number
    // written across the pad lands on the column or on a grid centre line at
    // one scale or another, and a plate whose numbers lie on lines is not a
    // plate. The call goes on the end of a leader that leaves the grid
    // downwards, and the leaders run straight down from different columns, so
    // no two of them cross.
    final double gridTop = input.yLines.isEmpty
        ? 0
        : input.yLines.last.atMm - _y0;
    // The call-outs sit in rows of their own below the grid, one row per row of
    // pads: four pads on one grid line share one x, and twelve call-outs on one
    // line would be twelve words on top of each other.
    final List<double> padRows = <double>[
      for (final PlanFooting f in input.footings) f.yMm,
    ]..sort((double a, double b) => b.compareTo(a));
    final Map<double, int> rowOf = <double, int>{};
    for (final double y in padRows) {
      rowOf.putIfAbsent(y, () => rowOf.length);
    }
    // The call-outs go above the grid: the dimension strings and the grid
    // bubbles are along the bottom and the left, and a leader that runs down
    // through them puts its line through the very numbers the plan is read by.
    final double tallestPad = input.footings.isEmpty
        ? 0
        : input.footings
            .map((PlanFooting f) => f.hMm)
            .reduce((double a, double b) => a > b ? a : b);
    // Clear of the north arrow, which sits above the grid's right-hand corner:
    // a call-out written through the arrow is a word on a line and a reader who
    // cannot tell the arrow from a call.
    final double callOutY = gridTop + tallestPad / 2 + _model(26);
    for (final f in input.footings) {
      final double x0 = f.xMm - f.wMm / 2 - _x0;
      final double y0 = f.yMm - f.hMm / 2 - _y0;
      ents.add(Poly(
        id: Ids.next('ga'),
        layer: LayerCatalog.outline,
        points: <Pt>[
          Pt(x0, y0),
          Pt(x0 + f.wMm, y0),
          Pt(x0 + f.wMm, y0 + f.hMm),
          Pt(x0, y0 + f.hMm),
        ],
        closed: true,
      ));
      // The tag: a small square in the pad's upper corner, clear of the column
      // in the middle and of the pad's own edge.
      final double sq = _model(3.0);
      final double sx = x0 + f.wMm - sq * 2.2;
      final double sy = y0 + f.hMm - sq * 2.2;
      ents.add(Poly(
        id: Ids.next('ga'),
        layer: LayerCatalog.mainSteel,
        points: <Pt>[
          Pt(sx, sy),
          Pt(sx + sq, sy),
          Pt(sx + sq, sy + sq),
          Pt(sx, sy + sq),
        ],
        closed: true,
      ));
      // The leader is an elbow, not a straight drop: it leaves the pad's own
      // left edge, runs out into the gap between two columns of pads, and turns
      // up to the call. Four pads stacked on one grid line share a centre, so
      // four straight leaders from that centre are one stem with four names
      // hanging off it, and a leader drawn down the middle crosses the column
      // mark of every pad under it. Each pad gets its own channel in the gap,
      // and the channels are one per row, so no two leaders cross.
      final int row = rowOf[f.yMm] ?? 0;
      // On the right of the pad: the Y grid bubbles and the level dimensions
      // are down the left edge, and a channel there puts its line through them.
      final double channelX = x0 + f.wMm + _model(6.0) * (row + 1);
      final double padMidY = y0 + f.hMm / 2;
      final double yText = callOutY + _model(4.5) * row;
      ents.add(Seg(
        id: Ids.next('ga'),
        layer: LayerCatalog.dims,
        a: Pt(x0 + f.wMm, padMidY),
        b: Pt(channelX, padMidY),
      ));
      ents.add(Seg(
        id: Ids.next('ga'),
        layer: LayerCatalog.dims,
        a: Pt(channelX, padMidY),
        b: Pt(channelX, yText),
      ));
      // Every call starts at the same x, past the last channel, and the rows
      // differ only in height: a call that starts at its own channel runs over
      // the channels of the rows below it, and a word on a leader is a word on
      // a line.
      final double textX = x0 + f.wMm + _model(30);
      ents.add(Seg(
        id: Ids.next('ga'),
        layer: LayerCatalog.dims,
        a: Pt(channelX, yText),
        b: Pt(textX - _model(1.0), yText),
      ));
      final double midX = textX;
      if (f.mark.isNotEmpty) {
        ents.add(Txt(
          id: Ids.next('ga'),
          layer: LayerCatalog.text,
          // The mark only: the pad's size is on the footing schedule, which is
          // where a reader looks it up, and a call-out long enough to carry both
          // runs into the next column's leader.
          text: f.mark,
          // The call sits above its own leader line, not across it: a word on
          // the line it hangs from is a word on a line.
          at: Pt(midX, yText + _model(0.8)),
          heightMm: t,
          valign: VAlign.bottom,
          align: HAlign.left,
        ));
      }
    }

    // G1 is not a grid line and a reader is owed the word: the pad marks carry
    // the pad's type after the column it sits under, and the type is the
    // schedule's, printed where the plan can say so.
    if (input.footings.isNotEmpty) {
      ents.add(Txt(
        id: Ids.next('ga'),
        layer: LayerCatalog.text,
        text: 'PAD MARK = COLUMN-GROUP: THE GROUP IS THE PAD TYPE, '
            'SEE THE FOOTING SCHEDULE',
        at: Pt(
          (input.xLines.isEmpty ? 0 : input.xLines.first.atMm - _x0),
          (input.yLines.isEmpty ? 0 : input.yLines.first.atMm - _y0) -
              _model(62),
        ),
        heightMm: t,
      ));
    }

    for (final p in input.panels) {
      ents.add(Txt(
        id: Ids.next('ga'),
        layer: LayerCatalog.text,
        text: p.mark,
        at: Pt((p.x0Mm + p.x1Mm) / 2 - _x0, (p.y0Mm + p.y1Mm) / 2 - _y0),
        heightMm: t * 1.4,
        align: HAlign.center,
        valign: VAlign.middle,
      ));
      if (p.note.isNotEmpty) {
        ents.add(Txt(
          id: Ids.next('ga'),
          layer: LayerCatalog.text,
          text: p.note,
          at: Pt(
            (p.x0Mm + p.x1Mm) / 2 - _x0,
            (p.y0Mm + p.y1Mm) / 2 - _y0 - t * 2.2,
          ),
          heightMm: t,
          align: HAlign.center,
          valign: VAlign.middle,
        ));
      }
    }

    var prev = 0.0;
    for (var i = 0; i < input.xLines.length; i++) {
      final x = input.xLines[i].atMm - _x0;
      if (i > 0) {
        ents.add(DimE(
          id: Ids.next('ga'),
          layer: LayerCatalog.dims,
          dimKind: DimKind.aligned,
          p1: Pt(prev, 0),
          p2: Pt(x, 0),
          offsetMm: -chain,
          decimals: 0,
          arrowMm: _model(2.0),
          labelOutside: true,
          labelAtFraction: 0.5,
        ));
      }
      prev = x;
    }
    prev = 0.0;
    for (var i = 0; i < input.yLines.length; i++) {
      final y = input.yLines[i].atMm - _y0;
      if (i > 0) {
        ents.add(DimE(
          id: Ids.next('ga'),
          layer: LayerCatalog.dims,
          dimKind: DimKind.aligned,
          p1: Pt(0, prev),
          p2: Pt(0, y),
          offsetMm: chain,
          decimals: 0,
          arrowMm: _model(2.0),
          labelOutside: true,
          labelAtFraction: 0.5,
        ));
      }
      prev = y;
    }

    // The overall size, outside the chain, and a north arrow: a plan without
    // them is a diagram.
    if (w > 0 && h > 0) {
      // The overall size is printed once per direction, and only where it says
      // something the chain does not: a grid with one bay in a direction has a
      // chain of one segment, and the overall beside it repeats the same number
      // on the same two lines. A plan printed 5000 twice, stacked, is a plan a
      // reader stops to check.
      if (input.xLines.length > 2) {
        ents.add(DimE(
          id: Ids.next('ga'),
          layer: LayerCatalog.dims,
          dimKind: DimKind.aligned,
          p1: const Pt(0, 0),
          p2: Pt(w, 0),
          offsetMm: -overall,
          decimals: 0,
          arrowMm: _model(2.0),
          labelOutside: true,
          labelAtFraction: 0.5,
        ));
      }
      if (input.yLines.length > 2) {
        ents.add(DimE(
          id: Ids.next('ga'),
          layer: LayerCatalog.dims,
          dimKind: DimKind.aligned,
          p1: const Pt(0, 0),
          p2: Pt(0, h),
          offsetMm: overall,
          decimals: 0,
          arrowMm: _model(2.0),
          labelOutside: true,
          // Off the middle: a grid line runs through the middle of the plan.
          labelAtFraction: 0.3,
        ));
      }
      final nx = w + out + bubble * 3;
      final ny = h + out + bubble * 3;
      ents.add(Seg(
        id: Ids.next('ga'),
        layer: LayerCatalog.text,
        a: Pt(nx, ny - bubble * 1.6),
        b: Pt(nx, ny),
      ));
      ents.add(Poly(
        id: Ids.next('ga'),
        layer: LayerCatalog.text,
        points: <Pt>[
          Pt(nx, ny),
          Pt(nx - bubble * 0.7, ny - bubble * 1.4),
          Pt(nx + bubble * 0.7, ny - bubble * 1.4),
        ],
        closed: true,
      ));
      ents.add(Txt(
        id: Ids.next('ga'),
        layer: LayerCatalog.text,
        text: 'N',
        at: Pt(nx, ny + bubble * 0.2),
        heightMm: t,
        align: HAlign.center,
      ));
    }

    return PlateView(maxScaleDenominator: 100, 
      label: input.title,
      view: View(
        name: input.title,
        title: input.title,
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: input.title,
      minScaleDenominator: 50,
      layerSet: LayerCatalog.standard,
    );
  }

  void _bubble(List<Ent> ents, String name, Pt at, double r) {
    ents.add(CircleE(
      id: Ids.next('ga'),
      layer: LayerCatalog.grid,
      center: at,
      radiusMm: r,
    ));
    ents.add(Txt(
      id: Ids.next('ga'),
      layer: LayerCatalog.grid,
      text: name,
      at: at,
      heightMm: r * 0.9,
      align: HAlign.center,
      valign: VAlign.middle,
    ));
  }
}
