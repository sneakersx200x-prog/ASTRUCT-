/// A wall plate: the face the steel is fixed on, and the section that gives
/// the thickness, the cover and the two meshes.
library;

import 'dart:math' as math;

import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import '../plate_view.dart';

/// One mesh of a wall: a diameter at a spacing, on one face.
class WallMesh {
  const WallMesh({
    required this.mark,
    required this.diameterMm,
    required this.spacingMm,
    required this.direction,
    this.face = 'each',
  });

  final String mark;
  final double diameterMm;
  final double spacingMm;

  /// `vertical` or `horizontal`.
  final String direction;

  /// `each`, `near` or `far`.
  final String face;
}

/// What the wall plate needs, from the wall's own schedule row.
class WallPlateInput {
  const WallPlateInput({
    required this.mark,
    required this.lengthMm,
    required this.heightMm,
    required this.thicknessMm,
    required this.coverMm,
    required this.meshes,
    this.fcu,
    this.fy,
    this.ldMm,
    this.lapMm,
    this.axisLabel,
    this.rhoPct,
    this.shearNote,
  });

  final String mark;
  final double lengthMm, heightMm, thicknessMm, coverMm;
  final List<WallMesh> meshes;
  final double? fcu, fy;

  /// The development length and the lap the bars are fixed with, from the
  /// engine's own code module. Null when the design has not given them: a lap
  /// the drawing made up is a lap nobody checked.
  final double? ldMm, lapMm;

  /// The wall's axis, as the plan names it. A wall drawn without one is a wall
  /// the reader has to find on another sheet.
  final String? axisLabel;

  /// The steel ratio the design was held to, per cent.
  final double? rhoPct;

  /// What the design says about 6-8-3-5 / Eq 6-65, printed p.6-92, in the
  /// engine's own words. On a wall whose shear was never entered this is the
  /// sentence that says so: a plate that carries the bars and not the state is
  /// a plate a reader takes for a checked wall.
  final String? shearNote;
}

/// Builds the views of one wall.
class WallPlate {
  const WallPlate({
    required this.input,
    this.scaleDenominator = 20,
    this.printedTextMm = 2.5,
  });

  final WallPlateInput input;
  final double scaleDenominator;
  final double printedTextMm;

  double get _l => input.lengthMm;
  double get _h => input.heightMm;
  double get _t => input.thicknessMm;
  double _model(double printedMm) => printedMm * scaleDenominator;

  List<PlateView> views() => <PlateView>[elevation(), section()];

  // ---------------------------------------------------------------- elevation

  PlateView elevation() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final small = _model(2.0);
    final from = input.coverMm;

    ents.add(Poly(
      id: Ids.next('wall'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(_l, 0), Pt(_l, _h), Pt(0, _h)],
      closed: true,
    ));

    // The mesh as it is fixed on the face: vertical bars at their spacing,
    // horizontal bars at theirs. A wall elevation without them is a rectangle.
    for (final m in input.meshes) {
      if (m.spacingMm <= 0) continue;
      final vertical = m.direction == 'vertical';
      final far = vertical ? _h - from : _l - from;
      final across = vertical ? _l - from : _h - from;
      for (var p = from; p <= across + 0.01; p += m.spacingMm) {
        ents.add(Seg(
          id: Ids.next('wall'),
          layer: vertical ? LayerCatalog.mainSteel : LayerCatalog.mesh,
          a: vertical ? Pt(p, from) : Pt(from, p),
          b: vertical ? Pt(p, far) : Pt(far, p),
        ));
      }
    }

    // The first bar's set-out from the face: without it the fixer starts
    // wherever he likes. It is the cover plus half the bar, read off the
    // section the plate draws beside it - not a number typed here.
    final WallMesh? vMesh = input.meshes
        .cast<WallMesh?>()
        .firstWhere((m) => m!.direction == 'vertical', orElse: () => null);
    final double firstBar = from + (vMesh?.diameterMm ?? 0) / 2;
    if (vMesh != null) {
      // A leader, not a dimension: 30 mm at 1:20 is 1.5 mm on the paper, and a
      // dimension that narrow prints its number on the wall's own edge line.
      // The leader takes the number outside, where nothing is drawn.
      ents.add(Seg(
        id: Ids.next('wall'),
        layer: LayerCatalog.dims,
        a: Pt(firstBar, 0),
        b: Pt(-small * 12, -small * 10),
      ));
      ents.add(Txt(
        id: Ids.next('wall'),
        layer: LayerCatalog.text,
        text: 'FIRST BAR ${firstBar.toStringAsFixed(0)} FROM FACE',
        at: Pt(-small * 13, -small * 11),
        heightMm: t,
        align: HAlign.right,
      ));
    }

    // The lap at the floor: the vertical bars of this storey are spliced to the
    // starters below, and the length is the code's, from the engine, not this
    // file's. The band is drawn where the splice is so the fixer can see how
    // far it reaches up the wall.
    final double? lap = input.lapMm;
    if (lap != null && lap > 0) {
      final band = <Pt>[const Pt(0, 0), Pt(_l, 0), Pt(_l, lap), Pt(0, lap)];
      ents.add(Poly(
        id: Ids.next('wall'),
        layer: LayerCatalog.hatch,
        points: band,
        closed: true,
      ));
      // The words stand outside the wall, clear of the two curtains: a label
      // set inside a wall's face lands on a bar at one scale or another, and
      // the plate's own check refuses a word crossed by a line.
      ents.add(Txt(
        id: Ids.next('wall'),
        layer: LayerCatalog.text,
        text: 'LAP ${lap.toStringAsFixed(0)} - SPLICE ZONE',
        at: Pt(_l + small * 2, lap * 0.5),
        heightMm: t,
        align: HAlign.left,
      ));
      // The floor the wall stands on: a line, the slab under it, and the
      // starters coming out of that slab. A comb of bars hanging in the air is
      // a detail the fixer cannot set out from.
      ents.add(Seg(
        id: Ids.next('wall'),
        layer: LayerCatalog.outline,
        a: Pt(-small * 6, 0),
        b: Pt(_l + small * 6, 0),
      ));
      final double slabDepth = small * 10;
      final slab = <Pt>[
        Pt(-small * 6, -lap - slabDepth),
        Pt(_l + small * 6, -lap - slabDepth),
        Pt(_l + small * 6, -lap),
        Pt(-small * 6, -lap),
      ];
      ents.add(Poly(
        id: Ids.next('wall'),
        layer: LayerCatalog.outline,
        points: slab,
        closed: true,
      ));
      ents.add(HatchE(
        id: Ids.next('wall'),
        layer: LayerCatalog.hatch,
        boundary: slab,
        pattern: HatchPattern.concrete45,
        spacingMm: 1.2,
      ));
      // Left of the height dimension, not on it. The label was at -small*7 and
      // the dimension line stands at +small*8 from the face; measured at 1:20
      // the words ran from paper x 44.2 to 59.6 across the line at x 50, and
      // the sheet refused it with `1 words crossed by a line, first: "FLOOR
      // LEVEL"`. The label moves out by five steps of the same unit, so its
      // right edge sits clear of the line rather than beside it.
      ents.add(Txt(
        id: Ids.next('wall'),
        layer: LayerCatalog.text,
        text: 'FLOOR LEVEL',
        at: Pt(-small * 12, small * 2),
        heightMm: t,
        align: HAlign.right,
      ));
      ents.add(Txt(
        id: Ids.next('wall'),
        layer: LayerCatalog.text,
        text: 'SLAB BELOW - SCHEMATIC',
        at: Pt(-small * 7, -lap - slabDepth - small * 3),
        heightMm: t,
        align: HAlign.right,
      ));
      if (vMesh != null) {
        for (var p = firstBar; p <= _l - from + 0.01; p += vMesh.spacingMm) {
          ents.add(Seg(
            id: Ids.next('wall'),
            layer: LayerCatalog.mainSteel,
            a: Pt(p, -lap),
            b: Pt(p, 0),
          ));
        }
        // The starters' length, on the paper: the same lap the splice zone
        // states, measured where the bars are.
        ents.add(DimE(
          id: Ids.next('wall'),
          layer: LayerCatalog.dims,
          dimKind: DimKind.aligned,
          p1: Pt(_l + small * 3, -lap),
          p2: Pt(_l + small * 3, 0),
          offsetMm: small * 4,
          decimals: 0,
          arrowMm: _model(1.2),
          labelOutside: true,
          labelAtFraction: 0.5,
        ));
      }
    }

    // The axis the wall stands on, as the plan names it: a wall drawn without
    // one is a wall the reader has to go and find on another sheet.
    final String? axis = input.axisLabel;
    if (axis != null && axis.isNotEmpty) {
      for (final x in <double>[0, _l]) {
        ents.add(Txt(
          id: Ids.next('wall'),
          layer: LayerCatalog.text,
          text: 'AXIS $axis',
          at: Pt(x, _h + small * 9),
          heightMm: t,
          align: x == 0 ? HAlign.left : HAlign.right,
        ));
      }
    }

    // The marks, in the margin above the wall.
    var k = 0;
    for (final m in input.meshes) {
      final at = Pt(_l * (0.28 + 0.4 * k), _h + small * 18);
      ents.add(BarMarkE(
        id: Ids.next('mark'),
        layer: LayerCatalog.rebar,
        center: at,
        radiusMm: math.max(
          t * 1.2,
          TextMetrics.widthMm(m.mark, t * 0.95) / 2 + t * 0.5,
        ),
        number: int.tryParse(m.mark.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1,
        diameterMm: m.diameterMm,
        barTag: m.mark,
        callOverride: m.mark,
      ));
      ents.add(Txt(
        id: Ids.next('wall'),
        layer: LayerCatalog.text,
        text: '${m.direction == 'vertical' ? 'V' : 'H'} \u00D8'
            '${m.diameterMm.toStringAsFixed(0)}'
            '@${m.spacingMm.toStringAsFixed(0)}',
        at: Pt(at.x, at.y - t * 4),
        heightMm: t,
        align: HAlign.center,
      ));
      k++;
    }

    // The length and the height, outside.
    ents.add(DimE(
      id: Ids.next('wall'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      // Along the top edge: below the wall is the starter zone, and a
      // dimension line drawn through the bars is a line the reader reads as a
      // bar. Set inside the wall it crosses the curtains instead.
      p1: Pt(0, _h),
      p2: Pt(_l, _h),
      offsetMm: small * 4,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.35,
    ));
    ents.add(DimE(
      id: Ids.next('wall'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(0, _h),
      // Clear of the face it measures: at -small*4 the number sat on the
      // vertical bar of the face, which the sheet's own check refuses.
      //
      // And -small*8 put it inside the wall. The dimension is measured on the
      // left edge and `offsetMm` is a distance along the edge's normal, so a
      // negative offset walks INTO the elevation: measured at 1:20 the number
      // stood at paper x 84.35 with the wall's own edge at 66, and its rotated
      // glyphs crossed the horizontal mesh line at y 126.3 - the sheet refused
      // it with `1 words crossed by a line`. Positive walks out, which is what
      // the comment above always said it did.
      offsetMm: small * 8,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.35,
    ));

    return PlateView(maxScaleDenominator: 50, 
      label: 'WALL ${input.mark} - ELEVATION',
      view: View(
        name: 'ELEVATION',
        title: 'ELEVATION',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: input.mark,
      minScaleDenominator: 20,
      layerSet: LayerCatalog.standard,
      notes: <String>[
        'COVER ${input.coverMm.toStringAsFixed(0)} MM TO ALL REINFORCEMENT.',
        if (input.lapMm != null && input.lapMm! > 0)
          'VERTICAL BARS SPLICED AT EVERY FLOOR: LAP '
              '${input.lapMm!.toStringAsFixed(0)} MM (4-58).',
        if (input.ldMm != null)
          'DEVELOPMENT LENGTH '
              '${input.ldMm!.toStringAsFixed(0)} MM INTO THE SUPPORT.',
        if (input.rhoPct != null)
          'STEEL RATIO NOT LESS THAN '
              '${input.rhoPct!.toStringAsFixed(2)} PER CENT, EACH FACE, EACH '
              'DIRECTION.',
        'THE TWO CURTAINS ARE LINKED THROUGH THE WALL THICKNESS.',
        if (input.shearNote != null && input.shearNote!.isNotEmpty)
          input.shearNote!,
      ],
    );
  }

  // ------------------------------------------------------------------ section

  PlateView section() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final small = _model(2.0);
    final cover = input.coverMm;
    final band = <Pt>[const Pt(0, 0), Pt(_t, 0), Pt(_t, _h), Pt(0, _h)];

    ents.add(Poly(
      id: Ids.next('sec'),
      layer: LayerCatalog.outline,
      points: band,
      closed: true,
    ));
    ents.add(HatchE(
      id: Ids.next('sec'),
      layer: LayerCatalog.hatch,
      boundary: band,
      pattern: HatchPattern.concrete45,
      spacingMm: 1.2,
    ));

    // The two meshes, a cover in from each face, drawn as dots a reader can
    // see: a 10 mm bar is 0.5 mm at 1:20.
    final dot = _model(0.75);
    final vertical = input.meshes.where((m) => m.direction == 'vertical');
    // Two curtains, one against each face. The old loop counted the faces it
    // had drawn and stopped after the first, so a wall whose steel is 'each'
    // face printed one line of dots and the section read as a single curtain -
    // which is a different wall, and a weaker one.
    for (final m in vertical) {
      final List<double> xs = switch (m.face) {
        'near' => <double>[cover + m.diameterMm / 2],
        'far' => <double>[_t - cover - m.diameterMm / 2],
        _ => <double>[
            cover + m.diameterMm / 2,
            _t - cover - m.diameterMm / 2,
          ],
      };
      for (final double x in xs) {
        for (var y = cover + m.diameterMm / 2;
            y <= _h - cover;
            y += m.spacingMm) {
          ents.add(CircleE(
            id: Ids.next('sec'),
            layer: LayerCatalog.mainSteel,
            center: Pt(x, y),
            radiusMm: math.max(m.diameterMm / 2, dot),
          ));
        }
      }
    }

    // The links that hold the two curtains apart and at the thickness: drawn
    // at the vertical bars' own spacing, which is the design's number, not a
    // number this file made up.
    final double? vSpace = vertical.isEmpty ? null : vertical.first.spacingMm;
    final double vMeshDiameter =
        vertical.isEmpty ? 0 : vertical.first.diameterMm;
    if (vSpace != null && vSpace > 0) {
      // The link itself, with a hook at each end: a line between the curtains
      // is the bar, and the hooks are what hold the two curtains at the
      // thickness. Drawn on the main-steel weight, because a link on the mesh
      // weight is a line the reader cannot see at 1:20 - and a label over a
      // line nobody can see is a note about nothing.
      final double hook = math.max(vMeshDiameter * 4, 40);
      for (var y = cover + vSpace; y < _h - cover; y += vSpace) {
        ents.add(Seg(
          id: Ids.next('sec'),
          layer: LayerCatalog.mainSteel,
          a: Pt(cover, y),
          b: Pt(_t - cover, y),
        ));
        ents.add(Seg(
          id: Ids.next('sec'),
          layer: LayerCatalog.mainSteel,
          a: Pt(cover, y),
          b: Pt(cover, y + hook),
        ));
        ents.add(Seg(
          id: Ids.next('sec'),
          layer: LayerCatalog.mainSteel,
          a: Pt(_t - cover, y),
          b: Pt(_t - cover, y - hook),
        ));
      }
      ents.add(Txt(
        id: Ids.next('sec'),
        layer: LayerCatalog.text,
        text: 'LINKS AT ${vSpace.toStringAsFixed(0)} VERTICAL',
        at: Pt(_t + small * 4, _h * 0.35),
        heightMm: t,
      ));
    }

    ents.add(DimE(
      id: Ids.next('sec'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(_t, 0),
      offsetMm: -small * 4,
      decimals: 0,
      arrowMm: _model(1.2),
      labelOutside: true,
      labelAtFraction: 0.5,
    ));
    // The cover's own leader: from the words, across the band, and stopping in
    // the gap between the concrete face and the first bar - which is the thing
    // the number measures. An arrow that ends in the middle of the hatch
    // points at concrete.
    ents.add(Seg(
      id: Ids.next('sec'),
      layer: LayerCatalog.dims,
      a: Pt(-small * 3, _h * 0.45),
      b: Pt(cover * 0.5, _h * 0.45),
    ));
    ents.add(Txt(
      id: Ids.next('sec'),
      layer: LayerCatalog.text,
      text: 'COVER ${cover.toStringAsFixed(0)}',
      at: Pt(-small * 4, _h * 0.45),
      heightMm: t,
      align: HAlign.right,
    ));

    return PlateView(maxScaleDenominator: 20, 
      label: 'WALL ${input.mark} - SECTION',
      view: View(
        name: 'SECTION',
        title: 'SECTION',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: input.mark,
      minScaleDenominator: 20,
      layerSet: LayerCatalog.standard,
    );
  }
}
