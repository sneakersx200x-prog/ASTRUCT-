/// A footing plate: the footing in plan with its bottom mesh both ways, and the
/// section that gives the bender the thickness and the cover.
///
/// Nothing here decides a bar: the size, the thickness, the cover, the column
/// and the mesh come from the footing's own schedule row.
library;

import 'dart:math' as math;

import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import '../plate_view.dart';

/// One mesh line of a footing: a diameter and a spacing in one direction.
class FootingBarLine {
  const FootingBarLine({
    required this.mark,
    required this.diameterMm,
    required this.spacingMm,
    required this.direction,
    this.role = 'bottom',
  });

  final String mark;
  final double diameterMm;
  final double spacingMm;

  /// `x` runs along the length, `y` along the width.
  final String direction;
  final String role;
}

/// What the footing plate needs, taken from the footing's schedule row.
class FootingPlateInput {
  const FootingPlateInput({
    required this.mark,
    required this.lengthMm,
    required this.widthMm,
    required this.thicknessMm,
    required this.coverMm,
    required this.bars,
    this.columnLengthMm = 0,
    this.columnWidthMm = 0,
    this.columnMark = '',
    this.fcu,
    this.fy,
  });

  final String mark;
  final double lengthMm, widthMm, thicknessMm, coverMm;
  final List<FootingBarLine> bars;

  /// The column the footing carries. Zero means the model does not hold it, and
  /// then the plan draws no stub rather than an invented one.
  final double columnLengthMm, columnWidthMm;
  final String columnMark;

  final double? fcu, fy;

  bool get columnKnown => columnLengthMm > 0 && columnWidthMm > 0;
}

/// Builds the views of one footing.
class FootingPlate {
  const FootingPlate({
    required this.input,
    this.scaleDenominator = 20,
    this.printedTextMm = 2.5,
  });

  final FootingPlateInput input;
  final double scaleDenominator;
  final double printedTextMm;

  double get _l => input.lengthMm;
  double get _w => input.widthMm;
  double get _t => input.thicknessMm;
  double _model(double printedMm) => printedMm * scaleDenominator;

  List<PlateView> views() => <PlateView>[plan(), section()];

  // -------------------------------------------------------------------- plan

  PlateView plan() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final small = _model(2.0);
    final from = input.coverMm;

    ents.add(Poly(
      id: Ids.next('ftg'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(_l, 0), Pt(_l, _w), Pt(0, _w)],
      closed: true,
    ));

    // The column the footing carries, hidden under it.
    if (input.columnKnown) {
      final cx = (_l - input.columnLengthMm) / 2;
      final cy = (_w - input.columnWidthMm) / 2;
      ents.add(Poly(
        id: Ids.next('ftg'),
        layer: LayerCatalog.hidden,
        points: <Pt>[
          Pt(cx, cy),
          Pt(cx + input.columnLengthMm, cy),
          Pt(cx + input.columnLengthMm, cy + input.columnWidthMm),
          Pt(cx, cy + input.columnWidthMm),
        ],
        closed: true,
      ));
    }

    // The mesh, both ways, at the schedule's spacing, stopping a cover short.
    for (final b in input.bars) {
      final gap = b.spacingMm;
      if (gap <= 0) continue;
      final along = b.direction == 'x';
      final far = (along ? _l : _w) - from;
      final across = (along ? _w : _l) - from;
      for (var p = from; p <= across + 0.01; p += gap) {
        ents.add(Seg(
          id: Ids.next('ftg'),
          layer: LayerCatalog.mainSteel,
          a: along ? Pt(from, p) : Pt(p, from),
          b: along ? Pt(far, p) : Pt(p, far),
        ));
      }
    }

    // The marks and their spacings, in the margin above the footing.
    var k = 0;
    for (final b in input.bars) {
      final at = Pt(_l * (0.25 + 0.25 * k), _w + small * 8);
      ents.add(BarMarkE(
        id: Ids.next('mark'),
        layer: LayerCatalog.rebar,
        center: at,
        radiusMm: math.max(
          t * 0.9,
          TextMetrics.widthMm('\u00D8${b.diameterMm.toStringAsFixed(0)}',
                      t * 0.95) /
                  2 +
              t * 0.5,
        ),
        number: int.tryParse(b.mark.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1,
        diameterMm: b.diameterMm,
        barTag: b.mark,
        callOverride: b.mark,
      ));
      ents.add(Txt(
        id: Ids.next('ftg'),
        layer: LayerCatalog.text,
        text: '\u00D8${b.diameterMm.toStringAsFixed(0)}'
            '@${b.spacingMm.toStringAsFixed(0)}',
        at: Pt(at.x, at.y - t * 3),
        heightMm: t,
        align: HAlign.center,
      ));
      k++;
    }

    // The two sizes, outside.
    ents.add(DimE(
      id: Ids.next('ftg'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(_l, 0),
      offsetMm: -small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.35,
    ));
    ents.add(DimE(
      id: Ids.next('ftg'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(0, _w),
      offsetMm: small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.35,
    ));

    return PlateView(maxScaleDenominator: 100, 
      groupKey: input.mark,
      label: 'FOOTING ${input.mark} - PLAN',
      view: View(
        name: 'PLAN',
        title: 'PLAN',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: input.mark,
      notes: <String>[
        // Not "the model holds no column": the plate cannot see the model, and
        // the sentence was printed on every plan while the model held the
        // column all along. What the plate knows is what it was given.
        if (!input.columnKnown)
          'No column size reached this plate, so no stub is drawn.',
        if (input.columnKnown && input.columnMark.isNotEmpty)
          'Column ${input.columnMark} '
              '${input.columnLengthMm.toStringAsFixed(0)}x'
              '${input.columnWidthMm.toStringAsFixed(0)}, hidden under the '
              'footing.',
      ],
      layerSet: LayerCatalog.standard,
    );
  }

  // ----------------------------------------------------------------- section

  PlateView section() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final small = _model(2.0);
    final band = <Pt>[const Pt(0, 0), Pt(_l, 0), Pt(_l, _t), Pt(0, _t)];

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

    // The mesh in section: a dot per bar at its spacing, a cover up from the
    // bottom, drawn at a size a reader can see.
    final dot = _model(0.75);
    for (final b in input.bars.where((b) => b.direction == 'y')) {
      final y = input.coverMm + b.diameterMm / 2;
      for (var x = input.coverMm + b.diameterMm / 2;
          x <= _l - input.coverMm;
          x += b.spacingMm) {
        ents.add(CircleE(
          id: Ids.next('sec'),
          layer: LayerCatalog.mainSteel,
          center: Pt(x, y),
          radiusMm: math.max(b.diameterMm / 2, dot),
        ));
      }
    }

    // The thickness and the cover: the section is where both are read.
    ents.add(DimE(
      id: Ids.next('sec'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(0, _t),
      offsetMm: -small * 4,
      decimals: 0,
      arrowMm: _model(1.2),
      labelOutside: true,
      labelAtFraction: 0.5,
    ));
    ents.add(Txt(
      id: Ids.next('sec'),
      layer: LayerCatalog.text,
      text: 'COVER ${input.coverMm.toStringAsFixed(0)}',
      at: Pt(small * 1.5, -small * 4.2),
      heightMm: t,
    ));
    var callAt = _t + small * 3.5;
    for (final b in input.bars) {
      ents.add(Txt(
        id: Ids.next('sec'),
        layer: LayerCatalog.text,
        text: '${b.direction == 'x' ? "BOT X" : "BOT Y"} \u00D8'
            '${b.diameterMm.toStringAsFixed(0)} @ '
            '${b.spacingMm.toStringAsFixed(0)}',
        at: Pt(small * 1.5, callAt),
        heightMm: t,
      ));
      callAt += small * 3;
    }

    return PlateView(maxScaleDenominator: 20, 
      groupKey: input.mark,
      label: 'FOOTING ${input.mark} - SECTION',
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
