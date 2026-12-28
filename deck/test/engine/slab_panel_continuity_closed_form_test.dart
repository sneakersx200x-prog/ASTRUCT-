// Which of a panel's edges another panel shares, and what that gives each
// direction.
//
// The answer is a count of shared edges, 0, 1 or 2, in each direction, and the
// direction is the panel's own: on a 5 m by 6 m panel the short span is the 5 m
// one, so the edges that bound it are the two that run the 6 m way. A shared
// edge needs an overlap along the edge, not a corner: two panels that meet at a
// point share nothing that carries a moment.
//
// Closed form: a panel alone is (0, 0), a panel with a neighbour on each side is
// (2, 2), and a panel in a corner of a floor is (1, 1) or (0, 0) depending on
// which two edges it has.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_panel_continuity.dart';

/// A panel from its corners; the loads it carries are not what this function
/// reads.
PanelNode _p(String id, double x0, double y0, double x1, double y1) => PanelNode(
  id: id,
  i: 0,
  j: 0,
  x0: x0,
  y0: y0,
  x1: x1,
  y1: y1,
  areaM2: (x1 - x0) * (y1 - y0),
  loadAreaM2: (x1 - x0) * (y1 - y0),
  loadKN: 0,
);

void main() {
  test('a panel alone shares nothing', () {
    final PanelNode a = _p('S1', 0, 0, 5, 6);
    final ({int shortSide, int longSide}) c = panelContinuity(a, <PanelNode>[a]);
    expect(c.shortSide, 0);
    expect(c.longSide, 0);
  });

  test('a 5 x 6 panel counts its short span on the edges that run the 6 m way',
      () {
    // A is 5 m by 6 m: the short span is the 5 m one, so it runs between the
    // west and east edges - the ones that run the 6 m way. B shares A's east
    // edge and C shares A's north edge.
    final PanelNode a = _p('S1', 0, 0, 5, 6);
    final PanelNode b = _p('S2', 5, 0, 10, 6);
    final PanelNode c = _p('S3', 0, 6, 5, 12);
    final ({int shortSide, int longSide}) r = panelContinuity(a, <PanelNode>[
      a,
      b,
      c,
    ]);
    expect(r.shortSide, 1); // east only
    expect(r.longSide, 1); // north only
  });

  test('an interior panel of a floor shares both edges of both directions', () {
    // A 3 x 3 floor of 5 m by 6 m bays; the middle panel is S5.
    final List<PanelNode> floor = <PanelNode>[];
    for (int i = 0; i < 3; i++) {
      for (int j = 0; j < 3; j++) {
        floor.add(
          _p('S${i * 3 + j + 1}', i * 5, j * 6, i * 5 + 5, j * 6 + 6),
        );
      }
    }
    final PanelNode middle = floor[4];
    final ({int shortSide, int longSide}) r = panelContinuity(middle, floor);
    expect(r.shortSide, 2);
    expect(r.longSide, 2);
    // The corner panel of the same floor: two neighbours, one per direction.
    final ({int shortSide, int longSide}) corner = panelContinuity(
      floor[0],
      floor,
    );
    expect(corner.shortSide, 1);
    expect(corner.longSide, 1);
    // The panel on the west edge, middle row: one short edge (its east one)
    // and two long ones (south and north).
    final ({int shortSide, int longSide}) edge = panelContinuity(floor[1], floor);
    expect(edge.shortSide, 1);
    expect(edge.longSide, 2);
  });

  test('a panel wider than deep counts its short span the other way', () {
    // A is 6 m by 5 m, so the short span is the 5 m one and it runs between the
    // south and north edges. B shares A's east edge, C shares A's north edge.
    final PanelNode a = _p('S1', 0, 0, 6, 5);
    final PanelNode b = _p('S2', 6, 0, 12, 5);
    final PanelNode c = _p('S3', 0, 5, 6, 10);
    final ({int shortSide, int longSide}) r = panelContinuity(a, <PanelNode>[
      a,
      b,
      c,
    ]);
    expect(r.shortSide, 1); // north only
    expect(r.longSide, 1); // east only
  });

  test('a corner is not a shared edge', () {
    // B starts exactly where A ends in x and in y: the two touch at one point.
    final PanelNode a = _p('S1', 0, 0, 5, 6);
    final PanelNode b = _p('S2', 5, 6, 10, 12);
    final ({int shortSide, int longSide}) r = panelContinuity(a, <PanelNode>[
      a,
      b,
    ]);
    expect(r.shortSide, 0);
    expect(r.longSide, 0);
  });

  test('a neighbour that only touches the end of an edge shares nothing', () {
    // B stands beyond A's north edge and its x range starts where A's ends:
    // the two edges meet at a point, not along a length.
    final PanelNode a = _p('S1', 0, 0, 5, 6);
    final PanelNode b = _p('S2', 5, 6, 10, 12);
    final PanelNode c = _p('S3', 0, 6, 5, 12);
    // With C in place the north edge is shared; B adds nothing to it.
    final ({int shortSide, int longSide}) withC = panelContinuity(a, <PanelNode>[
      a,
      b,
      c,
    ]);
    final ({int shortSide, int longSide}) withoutC = panelContinuity(
      a,
      <PanelNode>[a, b],
    );
    expect(withoutC.longSide, 0);
    expect(withC.longSide, 1);
  });

  test('a square panel counts its x side as the short one', () {
    // 5 x 5: the engine takes the x span as short when the two are equal
    // (`lx <= ly`), so the west and east edges are the short span's.
    final PanelNode a = _p('S1', 0, 0, 5, 5);
    final PanelNode east = _p('S2', 5, 0, 10, 5);
    final PanelNode north = _p('S3', 0, 5, 5, 10);
    final ({int shortSide, int longSide}) r = panelContinuity(a, <PanelNode>[
      a,
      east,
      north,
    ]);
    expect(r.shortSide, 1);
    expect(r.longSide, 1);
  });
}
