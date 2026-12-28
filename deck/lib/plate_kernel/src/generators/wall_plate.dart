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
  });

  final String mark;
  final double lengthMm, heightMm, thicknessMm, coverMm;
  final List<WallMesh> meshes;
  final double? fcu, fy;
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

    // The marks, in the margin above the wall.
    var k = 0;
    for (final m in input.meshes) {
      final at = Pt(_l * (0.3 + 0.25 * k), _h + small * 8);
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
        at: Pt(at.x, at.y - t * 3),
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
      p1: const Pt(0, 0),
      p2: Pt(_l, 0),
      offsetMm: -small * 4,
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
      offsetMm: small * 4,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.35,
    ));

    return PlateView(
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
    var face = 0;
    for (final m in vertical) {
      final x = face == 0 ? cover + m.diameterMm / 2 : _t - cover - m.diameterMm / 2;
      for (var y = cover + m.diameterMm / 2; y <= _h - cover; y += m.spacingMm) {
        ents.add(CircleE(
          id: Ids.next('sec'),
          layer: LayerCatalog.mainSteel,
          center: Pt(x, y),
          radiusMm: math.max(m.diameterMm / 2, dot),
        ));
      }
      if (m.face == 'each') face++;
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
    ents.add(Txt(
      id: Ids.next('sec'),
      layer: LayerCatalog.text,
      text: 'COVER ${cover.toStringAsFixed(0)}',
      at: Pt(_t + small * 4, _h * 0.5),
      heightMm: t,
    ));

    return PlateView(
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
