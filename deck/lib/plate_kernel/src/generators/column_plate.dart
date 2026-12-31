/// A column plate: the section the bender ties the cage from, and the
/// elevation that gives the ties their spacing.
///
/// Nothing here decides a bar: the section, the cover, the bars and the ties
/// come from the column's own schedule row. The plate places them, and it says
/// on the paper what the model did not hold.
library;

import 'dart:math' as math;

import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import '../plate_view.dart';

/// One group of column bars: a count of one diameter.
class ColumnBarSet {
  const ColumnBarSet({
    required this.mark,
    required this.diameterMm,
    required this.count,
    this.role = 'main',
  });

  final String mark;
  final double diameterMm;
  final int count;
  final String role;

  String get call => '$count\u00D8${diameterMm.toStringAsFixed(0)}';
}

/// What the column plate needs, taken from the column's schedule row.
class ColumnPlateInput {
  const ColumnPlateInput({
    required this.mark,
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.bars,
    required this.tieDiameterMm,
    required this.tieSpacingMm,
    required this.tieLegs,
    this.storeyHeightMm = 0,
    this.fcu,
    this.fy,
  });

  final String mark;
  final double widthMm, depthMm, coverMm;
  final List<ColumnBarSet> bars;
  final double tieDiameterMm, tieSpacingMm;
  final int tieLegs;

  /// The height the elevation draws. Zero means the model does not hold it, and
  /// then the elevation is drawn to the tie count instead of a height.
  final double storeyHeightMm;

  final double? fcu, fy;

  bool get heightKnown => storeyHeightMm > 0;

  String get tieCall {
    final d = tieDiameterMm;
    final dia = d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(1);
    return '$tieLegs\u00D8$dia @ ${tieSpacingMm.toStringAsFixed(0)}';
  }
}

/// Builds the views of one column.
class ColumnPlate {
  const ColumnPlate({
    required this.input,
    this.scaleDenominator = 20,
    this.printedTextMm = 2.5,
  });

  final ColumnPlateInput input;
  final double scaleDenominator;
  final double printedTextMm;

  double get _b => input.widthMm;
  double get _d => input.depthMm;
  double _model(double printedMm) => printedMm * scaleDenominator;

  /// The height the elevation draws: the storey height when the model holds it,
  /// and otherwise the run of the ties the schedule gives.
  double get _h => input.heightKnown
      ? input.storeyHeightMm
      : math.max(input.tieSpacingMm * 6, _d * 4);

  List<PlateView> views() => <PlateView>[section(), elevation()];

  // ----------------------------------------------------------------- section

  PlateView section() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final small = _model(2.0);
    final cover = input.coverMm;
    final tr = input.tieDiameterMm / 2;

    ents.add(Poly(
      id: Ids.next('col'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(_b, 0), Pt(_b, _d), Pt(0, _d)],
      closed: true,
    ));
    ents.add(Poly(
      id: Ids.next('col'),
      layer: LayerCatalog.mainSteel,
      points: <Pt>[
        Pt(cover + tr, cover + tr),
        Pt(_b - cover - tr, cover + tr),
        Pt(_b - cover - tr, _d - cover - tr),
        Pt(cover + tr, _d - cover - tr),
      ],
      closed: true,
    ));

    // The bars round the cage: spread along the perimeter in the order a cage
    // is tied, so the count is readable as a ring and not as a row.
    final bars = input.bars.isEmpty
        ? const <ColumnBarSet>[]
        : input.bars;
    final dot = _model(0.75);
    var placed = 0;
    for (final b in bars) {
      final r = b.diameterMm / 2;
      final inset = cover + tr + r;
      final corners = <Pt>[
        Pt(inset, inset),
        Pt(_b - inset, inset),
        Pt(_b - inset, _d - inset),
        Pt(inset, _d - inset),
      ];
      // Four corner bars, then the rest spread along the long faces.
      final n = b.count;
      for (var i = 0; i < n; i++) {
        final Pt at;
        if (i < 4) {
          at = corners[i];
        } else {
          // The rest share the two long faces, evenly, so the count drawn is
          // the count in the call.
          final perFace = ((n - 4) / 2).ceil();
          final idx = i - 4;
          final side = idx % 2 == 0;
          final k = idx ~/ 2 + 1;
          final x = inset + (_b - 2 * inset) * k / (perFace + 1);
          at = Pt(x, side ? inset : _d - inset);
        }
        ents.add(CircleE(
          id: Ids.next('col'),
          layer: LayerCatalog.mainSteel,
          center: at,
          radiusMm: math.max(r, dot),
        ));
        placed++;
      }
    }

    // The two dimensions the section is, outside it.
    ents.add(DimE(
      id: Ids.next('col'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(_b, 0),
      offsetMm: -small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.5,
    ));
    ents.add(DimE(
      id: Ids.next('col'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(0, _d),
      offsetMm: -small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.62,
    ));

    // The cage named beside the section, and the cover on it.
    var k = 0;
    for (final b in bars) {
      ents.addAll(_mark(b, Pt(_b + small * (4 + 7.0 * k), _d * 0.6), t));
      k++;
    }
    ents.add(Txt(
      id: Ids.next('col'),
      layer: LayerCatalog.text,
      text: 'COVER ${cover.toStringAsFixed(0)}',
      at: Pt(_b + small * 4, _d * 0.25),
      heightMm: t,
    ));

    return PlateView(maxScaleDenominator: 20, 
      label: 'COLUMN ${input.mark} - SECTION',
      view: View(
        name: 'SECTION',
        title: 'SECTION',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: input.mark,
      notes: <String>[
        '${input.tieCall} ties, ${placed} main bars.',
      ],
      layerSet: LayerCatalog.standard,
    );
  }

  // --------------------------------------------------------------- elevation

  PlateView elevation() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final small = _model(2.0);
    final cover = input.coverMm;
    final tr = input.tieDiameterMm / 2;
    final h = _h;

    ents.add(Poly(
      id: Ids.next('col'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(_b, 0), Pt(_b, h), Pt(0, h)],
      closed: true,
    ));

    // The ties, at their spacing, one at each end of the drawn height.
    var count = 0;
    var lastDrawn = double.negativeInfinity;
    for (var y = cover + tr; y <= h - cover - tr + 0.01;
        y += input.tieSpacingMm) {
      ents.add(Seg(
        id: Ids.next('col'),
        layer: LayerCatalog.mesh,
        a: Pt(cover + tr, y),
        b: Pt(_b - cover - tr, y),
      ));
      lastDrawn = y;
      count++;
    }
    if (h - cover - tr - lastDrawn > 1) {
      ents.add(Seg(
        id: Ids.next('col'),
        layer: LayerCatalog.mesh,
        a: Pt(cover + tr, h - cover - tr),
        b: Pt(_b - cover - tr, h - cover - tr),
      ));
      count++;
    }

    // The bars down each face: continuous and heavy, so the elevation says
    // where the steel runs. The ties are drawn light against them.
    final barR = input.bars.isEmpty ? 0.0 : input.bars.first.diameterMm / 2;
    for (final x in <double>[
      cover + tr + barR,
      _b - cover - tr - barR,
    ]) {
      ents.add(Seg(
        id: Ids.next('col'),
        layer: LayerCatalog.mainSteel,
        a: Pt(x, cover),
        b: Pt(x, h - cover),
      ));
    }

    // The height, beside the column, and the tie call above it.
    ents.add(DimE(
      id: Ids.next('col'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(0, h),
      // Clear of the column, not against it: at -small*4 the number sat on the
      // tie lines the moment the elevation was placed at its own scale, and
      // the sheet's own check refused it. A dimension that has to be read at
      // 1:10 needs its own band.
      offsetMm: small * 7,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      // Off the middle: the ties run across the middle of the elevation.
      labelAtFraction: 0.28,
    ));
    final tieAt = Pt(_b * 0.5, h + small * 4);
    ents.add(BarMarkE(
      id: Ids.next('mark'),
      layer: LayerCatalog.rebar,
      center: tieAt,
      radiusMm: math.max(
        t * 0.9,
        TextMetrics.widthMm(input.tieCall, t * 0.95) / 2 + t * 0.5,
      ),
      number: 0,
      diameterMm: input.tieDiameterMm,
      barTag: 'T',
      callOverride: input.tieCall,
    ));
    ents.add(Txt(
      id: Ids.next('col'),
      layer: LayerCatalog.text,
      text: 'TIES',
      at: Pt(tieAt.x, tieAt.y + t * 3.2),
      heightMm: t,
      align: HAlign.center,
    ));
    // The main bars are named on the elevation too: the section gives the
    // count, the elevation gives where they run.
    for (final b in input.bars) {
      ents.addAll(_mark(b, Pt(_b * 0.5, -small * 6), t));
    }

    return PlateView(maxScaleDenominator: 50, 
      label: 'COLUMN ${input.mark} - ELEVATION ($count ties)',
      view: View(
        name: 'ELEVATION',
        title: 'ELEVATION',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: input.mark,
      notes: <String>[
        if (!input.heightKnown)
          'Storey height is not in the model: the elevation shows the ties, '
              'not a storey.',
      ],
      layerSet: LayerCatalog.standard,
    );
  }

  List<Ent> _mark(ColumnBarSet b, Pt at, double textMm) {
    final radius = math.max(
      textMm * 0.9,
      TextMetrics.widthMm(b.call, textMm * 0.95) / 2 + textMm * 0.5,
    );
    return <Ent>[
      BarMarkE(
        id: Ids.next('mark'),
        layer: LayerCatalog.rebar,
        center: at,
        radiusMm: radius,
        number: int.tryParse(b.mark.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1,
        diameterMm: b.diameterMm,
        barTag: b.mark,
        callOverride: b.call,
      ),
    ];
  }
}
