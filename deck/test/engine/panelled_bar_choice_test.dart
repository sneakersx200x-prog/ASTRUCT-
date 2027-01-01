// One member, one set of bars.
//
// `panelled_beams.dart` answered "which bars" in three places: the diameter the
// depth loop settled on (`barDiameterFor`), the count the legs check printed
// (a `ceil(as/area)` of its own), and the sentence the sheet carried
// (`barsFor`). Three answers to one question drift, and the drift is silent -
// a page printing "4 phi 16" over a legs check counted for phi 22 reads as a
// design. These tests hold the three to the one choice.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/panelled_beams.dart';

const double _fcu = 30, _fy = 400, _cover = 30, _agg = 20, _slab = 140;

/// The five members the table was taken on: two directions of a 5 x 6 grid, the
/// 4.2 x 5.5 grid, and a 7 x 7 one.
const List<({String name, double span, double other, double spacing, double share, double bw, double h})>
_members = <({String name, double span, double other, double spacing, double share, double bw, double h})>[
  (name: 'M1', span: 5, other: 6, spacing: 5, share: 0.6, bw: 250, h: 600),
  (name: 'M2', span: 6, other: 5, spacing: 6, share: 0.4, bw: 250, h: 600),
  (name: 'M3', span: 4.2, other: 5.5, spacing: 4.2, share: 0.65, bw: 250, h: 500),
  (name: 'M4', span: 5.5, other: 4.2, spacing: 5.5, share: 0.35, bw: 250, h: 500),
  (name: 'M5', span: 7, other: 7, spacing: 7, share: 0.5, bw: 300, h: 700),
];

PanelledBeamDesign _design(
  ({String name, double span, double other, double spacing, double share, double bw, double h}) m,
) {
  final PanelledBeamDesign? d = panelledBeamFor(
    wAverageKnm2: 14,
    share: m.share,
    spacingM: m.spacing,
    spanM: m.span,
    otherSpacingM: m.other,
    slabThicknessMm: _slab,
    beamWidthMm: m.bw,
    beamDepthMm: m.h,
    coverMm: _cover,
    barMm: 22,
    fcu: _fcu,
    fy: _fy,
    nominalMaxAggMm: _agg,
  );
  expect(d, isNotNull, reason: '${m.name} designs');
  return d!;
}

void main() {
  test('the choice is what the design settled on, member by member', () {
    for (final m in _members) {
      final PanelledBeamDesign d = _design(m);
      final BarChoice? c = panelledBarChoice(
        d.asMm2,
        widthMm: m.bw,
        coverMm: _cover,
        nominalMaxAggMm: _agg,
      );
      expect(c, isNotNull, reason: m.name);
      expect(c!.barMm, d.barMm, reason: '${m.name}: the depth loop used this bar');
      expect(c.layers, d.layers, reason: '${m.name}: the layers are the choice\'s');
      expect(barCountFor(d.asMm2, c.barMm), c.count, reason: m.name);
    }
  });

  test('the sheet prints the choice and nothing of its own', () {
    for (final m in _members) {
      final PanelledBeamDesign d = _design(m);
      final BarChoice c = panelledBarChoice(
        d.asMm2,
        widthMm: m.bw,
        coverMm: _cover,
        nominalMaxAggMm: _agg,
      )!;
      final String expected = c.layers == 1
          ? '${c.count} phi ${c.barMm.toStringAsFixed(0)}'
          : '${c.count} phi ${c.barMm.toStringAsFixed(0)} in ${c.layers} layers';
      expect(d.bars, expected, reason: m.name);
    }
  });

  test('the diameter reader is the same choice', () {
    for (final m in _members) {
      final PanelledBeamDesign d = _design(m);
      expect(
        barDiameterFor(
          d.asMm2,
          widthMm: m.bw,
          coverMm: _cover,
          nominalMaxAggMm: _agg,
        ),
        d.barMm,
        reason: m.name,
      );
    }
  });

  test('the layer reader, given the chosen bar, is the same layers', () {
    for (final m in _members) {
      final PanelledBeamDesign d = _design(m);
      expect(
        barLayersFor(
          d.asMm2,
          widthMm: m.bw,
          coverMm: _cover,
          barMm: d.barMm,
          nominalMaxAggMm: _agg,
        ),
        d.layers,
        reason: m.name,
      );
    }
  });

  test('a steel that does not fit two layers up to phi 25 says so', () {
    // 200 mm wide, 30 cover, 20 aggregate: two phi 25 per layer, four in two
    // layers, and 2500 mm2 is more than four phi 25 carry.
    final BarChoice? c = panelledBarChoice(
      2500,
      widthMm: 200,
      coverMm: _cover,
      nominalMaxAggMm: _agg,
    );
    expect(c, isNotNull);
    expect(c!.fits, isFalse);
    expect(
      barsFor(2500, widthMm: 200, coverMm: _cover, nominalMaxAggMm: _agg),
      'does not fit two layers up to phi 25',
    );
  });
}
