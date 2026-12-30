// The rows are the building, and the drawing is what reads them.
//
// These are the two things that must not drift: a wall drawn on the canvas has
// to be the row the walls screen prints, and an opening that no longer fits the
// wall it cuts has to stay in the project while the drawing refuses to place it.
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _p({
  List<Map<String, dynamic>>? walls,
  List<Map<String, dynamic>>? openings,
}) => Project(
  name: 'plan',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.1, 3.1],
    },
    'walls': <String, dynamic>{
      if (walls != null) 'rows': walls,
      if (openings != null) 'openings': openings,
    },
  },
);

Map<String, dynamic> _wall(String id, double x0, double y0, double x1, double y1) =>
    <String, dynamic>{
      'id': id,
      'x0': x0,
      'y0': y0,
      'x1': x1,
      'y1': y1,
      't': 250,
      'h': 3000,
      'level': 0,
    };

Map<String, dynamic> _opening(String id, String wallId, double from, double w) =>
    <String, dynamic>{
      'id': id,
      'wallId': wallId,
      'from': from,
      'width': w,
      'height': 1.2,
      'sill': 0.9,
    };

void main() {
  group('reading the project', () {
    test('a project with nothing drawn reads as nothing, not as a default plan', () {
      final PlanSource s = planSourceOf(_p());
      expect(s.walls, isEmpty);
      expect(s.openings, isEmpty);
      expect(s.hanging, isEmpty);
      expect(planSourceOf(null).isEmpty, isTrue);
    });

    test('a wall row becomes a wall in metres', () {
      final PlanSource s = planSourceOf(_p(walls: <Map<String, dynamic>>[_wall('W1', 0, 0, 15, 0)]));
      expect(s.walls, hasLength(1));
      final PlanWall w = s.walls.single;
      expect(w.id, 'W1');
      expect(w.a, const Offset(0, 0));
      expect(w.b, const Offset(15, 0));
      expect(w.lengthM, 15);
      expect(w.thicknessM, 0.25);
      expect(w.heightM, 3.0);
      expect(w.horizontal, isTrue);
      // A drawn wall carries no design, and the drawing says so instead of
      // pretending it is a designed member.
      expect(w.designed, isFalse);
    });

    test('a row that is not a number, and a row with no length, are named not drawn', () {
      final PlanSource s = planSourceOf(
        _p(
          walls: <Map<String, dynamic>>[
            <String, dynamic>{'id': 'W1', 'x0': 'abc', 'y0': 0, 'x1': 5, 'y1': 0},
            _wall('W2', 3, 3, 3, 3),
          ],
        ),
      );
      expect(s.walls, isEmpty);
      expect(s.hanging.map((PlanHanging h) => h.kind), <HangKind>[HangKind.notNumber, HangKind.noLength]);
    });

    test('an opening inside its wall is drawn, and one past the end is not', () {
      final PlanSource s = planSourceOf(
        _p(
          walls: <Map<String, dynamic>>[_wall('W1', 0, 0, 15, 0)],
          openings: <Map<String, dynamic>>[
            _opening('O1', 'W1', 2, 1.8),
            _opening('O2', 'W1', 14.5, 1.0),
          ],
        ),
      );
      expect(s.openings.map((PlanOpening o) => o.id), <String>['O1']);
      final PlanHanging h = s.hanging.single;
      expect(h.kind, HangKind.outsideWall);
      expect(h.detail, '15.00');
    });

    test('an opening whose wall is gone names the wall that went', () {
      final PlanSource s = planSourceOf(
        _p(
          walls: <Map<String, dynamic>>[_wall('W1', 0, 0, 15, 0)],
          openings: <Map<String, dynamic>>[_opening('O1', 'W9', 2, 1.0)],
        ),
      );
      expect(s.openings, isEmpty);
      expect(s.hanging.single.kind, HangKind.wallGone);
      expect(s.hanging.single.detail, 'W9');
    });
  });

  group('the wall is shortened on the drawing', () {
    test('its opening is not deleted: it stops being drawn and says why', () {
      final List<Map<String, dynamic>> openings = <Map<String, dynamic>>[_opening('O1', 'W1', 10, 4)];
      final Project p = _p(
        walls: <Map<String, dynamic>>[_wall('W1', 0, 0, 15, 0)],
        openings: openings,
      );
      expect(planSourceOf(p).openings, hasLength(1));

      // The same row, with the wall dragged back to 10 m: the opening now runs
      // from 10 to 14 on a 10 m wall.
      p.put(StorageKey.wallsRows, <Map<String, dynamic>>[_wall('W1', 0, 0, 10, 0)]);

      final PlanSource after = planSourceOf(p);
      expect(after.openings, isEmpty);
      expect(after.hanging.single.kind, HangKind.outsideWall);
      // The row is still in the project. Removing it here would be the app
      // deleting what he typed because it could not draw it.
      expect(openingRows(p), hasLength(1));
    });
  });

  group('a piece of furniture against a wall, and one inside it', () {
    final PlanWall wall = PlanWall(
      id: 'W1',
      a: const Offset(0, 0),
      b: const Offset(6, 0),
      thicknessM: 0.25,
      heightM: 3,
      level: 0,
      designed: false,
    );

    PlanItem piece(Offset at, {double angle = 0, double w = 1.4, double d = 0.7}) =>
        PlanItem(id: 'D1', kind: 'desk', at: at, angleDeg: angle, wM: w, dM: d);

    test('a piece pushed up to the wall is against it, not in it', () {
      // Half the wall is 0.125; the piece's own half side is 0.35.
      final PlanItem it = piece(const Offset(3, 0.475));
      expect(itemWallPenetration(it, wall), 0);
      expect(itemInsideWall(it, wall), isFalse);
      expect(itemAgainstWall(it, wall), isTrue);
    });

    test('a piece whose side is inside the wall is in it', () {
      final PlanItem it = piece(const Offset(3, 0.35));
      expect(itemWallPenetration(it, wall), greaterThan(0.02));
      expect(itemInsideWall(it, wall), isTrue);
      expect(itemAgainstWall(it, wall), isFalse);
    });

    test('a piece turned across the wall and through it is in it', () {
      final PlanItem it = piece(const Offset(3, 0.6), angle: 90);
      expect(itemInsideWall(it, wall), isTrue);
    });

    test('a piece a metre away is neither', () {
      final PlanItem it = piece(const Offset(3, 1.4));
      expect(itemWallPenetration(it, wall), 0);
      expect(itemInsideWall(it, wall), isFalse);
      expect(itemAgainstWall(it, wall), isFalse);
    });
  });

  group('a door that would open into a piece of furniture', () {
    final PlanWall wall = PlanWall(
      id: 'W1',
      a: const Offset(0, 0),
      b: const Offset(6, 0),
      thicknessM: 0.25,
      heightM: 3,
      level: 0,
      designed: false,
    );
    const PlanOpening door = PlanOpening(
      id: 'O1',
      wallId: 'W1',
      fromM: 2,
      widthM: 0.9,
      heightM: 2.1,
      sillM: 0,
      kind: 'door',
    );
    const PlanOpening window = PlanOpening(
      id: 'O2',
      wallId: 'W1',
      fromM: 2,
      widthM: 0.9,
      heightM: 1.2,
      sillM: 0.9,
      kind: 'window',
    );

    test('a piece in the swing is reported', () {
      const PlanItem it = PlanItem(id: 'B1', kind: 'bed', at: Offset(2.5, 0.6), angleDeg: 0, wM: 1.6, dM: 2.0);
      expect(itemInDoorSwing(it, wall, door), isTrue);
    });

    test('a piece clear of the swing is not', () {
      const PlanItem it = PlanItem(id: 'B1', kind: 'bed', at: Offset(5.0, 1.6), angleDeg: 0, wM: 1.6, dM: 2.0);
      expect(itemInDoorSwing(it, wall, door), isFalse);
    });

    test('a window has no swing to stand in', () {
      const PlanItem it = PlanItem(id: 'B1', kind: 'bed', at: Offset(2.5, 0.6), angleDeg: 0, wM: 1.6, dM: 2.0);
      expect(itemInDoorSwing(it, wall, window), isFalse);
    });
  });

  group('the dimension chain of a wall', () {
    const PlanWall w = PlanWall(
      id: 'W1',
      a: Offset(0, 0),
      b: Offset(8, 0),
      thicknessM: 0.25,
      heightM: 3,
      level: 0,
      designed: false,
    );

    PlanOpening opening(double from, double width, {String id = 'O1'}) =>
        PlanOpening(id: id, wallId: 'W1', fromM: from, widthM: width, heightM: 1.2, sillM: 0);

    test('a wall with nothing in it is one span, the wall', () {
      final List<DimSpan> chain = dimensionChain(w, const <PlanOpening>[]);
      expect(chain, hasLength(1));
      expect(chain.single.fromM, 0);
      expect(chain.single.toM, 8);
    });

    test('a door breaks the chain at its two jambs, and the spans add up', () {
      final List<DimSpan> chain = dimensionChain(w, <PlanOpening>[opening(3.4, 0.9)]);
      expect(chain.map((DimSpan s) => double.parse(s.lengthM.toStringAsFixed(6))), <double>[3.4, 0.9, 3.7]);
      final double sum = chain.fold<double>(0, (double a, DimSpan s) => a + s.lengthM);
      expect(sum, closeTo(w.lengthM, 1e-9));
    });

    test('two openings are two breaks, in order', () {
      final List<DimSpan> chain = dimensionChain(w, <PlanOpening>[
        opening(5.0, 1.2, id: 'O2'),
        opening(1.0, 0.9),
      ]);
      expect(
        chain.map((DimSpan s) => double.parse(s.lengthM.toStringAsFixed(6))),
        <double>[1.0, 0.9, 3.1, 1.2, 1.8],
      );
      expect(chain.fold<double>(0, (double a, DimSpan s) => a + s.lengthM), closeTo(8.0, 1e-9));
    });

    test('an opening at the wall end does not make a span of nothing', () {
      final List<DimSpan> chain = dimensionChain(w, <PlanOpening>[opening(0, 0.9)]);
      expect(chain.map((DimSpan s) => double.parse(s.lengthM.toStringAsFixed(6))), <double>[0.9, 7.1]);
    });

    test('an opening that runs past the end stops at the wall', () {
      final List<DimSpan> chain = dimensionChain(w, <PlanOpening>[opening(7.5, 1.0)]);
      expect(chain.last.toM, 8.0);
      expect(chain.fold<double>(0, (double a, DimSpan s) => a + s.lengthM), closeTo(8.0, 1e-9));
    });

    test('a piece under 5 mm is not a piece: the chain divides somewhere else', () {
      // A door typed 3 mm short of the wall end leaves a 3 mm sliver. Nothing in
      // a building is 3 mm long: the sliver joins the piece beside it.
      final List<DimSpan> chain = dimensionChain(w, <PlanOpening>[opening(6.497, 1.5)]);
      expect(chain, hasLength(2));
      expect(chain.map((DimSpan s) => double.parse(s.lengthM.toStringAsFixed(3))), <double>[6.497, 1.503]);
      expect(chain.last.toM, closeTo(8.0, 1e-9));
      expect(chain.fold<double>(0, (double a, DimSpan s) => a + s.lengthM), closeTo(8.0, 1e-9));
    });

    test('a piece of exactly 5 mm is a piece, and it is measured', () {
      final List<DimSpan> chain = dimensionChain(w, <PlanOpening>[opening(6.495, 1.5)]);
      expect(chain, hasLength(3));
      expect(chain.last.lengthM, closeTo(0.005, 1e-9));
    });
  });

  group('writing a wall back', () {
    test('the next name is the first one the project is not using', () {
      expect(nextWallId(<Map<String, dynamic>>[]), 'W1');
      expect(
        nextWallId(<Map<String, dynamic>>[_wall('W1', 0, 0, 1, 0), _wall('W3', 0, 0, 1, 0)]),
        'W2',
      );
    });

    test('a drawn run is a row with metres on the plan and millimetres on the row', () {
      final Map<String, dynamic> row = wallRow(
        id: 'W1',
        a: const Offset(1, 2),
        b: const Offset(7, 2),
        heightMm: 3100,
      );
      expect(row['x0'], 1);
      expect(row['y0'], 2);
      expect(row['x1'], 7);
      expect(row['t'], 250);
      expect(row['h'], 3100);
      expect(row['level'], 0);
    });

    test('a wall that moves keeps its name, so its openings still find it', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[_wall('W1', 0, 0, 5, 0)];
      final List<Map<String, dynamic>> next = withWallRow(
        rows,
        wallRow(id: 'W1', a: const Offset(0, 0), b: const Offset(9, 0)),
      );
      expect(next, hasLength(1));
      expect(next.single['x1'], 9);
      expect(next.single['id'], 'W1');
    });

    group('extend: a wall grown until it reaches another', () {
      test('the tapped end grows to the boundary and the length grows with it', () {
        final ({Offset a, Offset b})? r = extendRunToBoundary(
          a: const Offset(0, 0),
          b: const Offset(2, 0),
          ca: const Offset(4, -2),
          cb: const Offset(4, 2),
          tap: const Offset(1.8, 0),
        );
        expect(r, isNotNull);
        expect(r!.a.dx, 0);
        expect(r.b.dx, closeTo(4, 1e-9));
        // 2.00 m became 4.00 m: the row states the length the drawing shows.
        expect((r.b - r.a).distance, closeTo(4, 1e-9));
      });

      test('the other end grows when that is the one he tapped', () {
        final ({Offset a, Offset b})? r = extendRunToBoundary(
          a: const Offset(2, 0),
          b: const Offset(5, 0),
          ca: const Offset(0, -2),
          cb: const Offset(0, 2),
          tap: const Offset(2.2, 0),
        );
        expect(r, isNotNull);
        expect(r!.a.dx, closeTo(0, 1e-9));
        expect(r.b.dx, 5);
      });

      test('parallel walls never meet, so nothing grows', () {
        expect(
          extendRunToBoundary(
            a: const Offset(0, 0),
            b: const Offset(2, 0),
            ca: const Offset(0, 1),
            cb: const Offset(4, 1),
            tap: const Offset(1.8, 0),
          ),
          isNull,
        );
      });

      test('a wall that already reaches the boundary is left alone', () {
        expect(
          extendRunToBoundary(
            a: const Offset(0, 0),
            b: const Offset(4, 0),
            ca: const Offset(4, -2),
            cb: const Offset(4, 2),
            tap: const Offset(3.8, 0),
          ),
          isNull,
        );
      });

      test('it will not grow past the end of the wall it grows to', () {
        expect(
          extendRunToBoundary(
            a: const Offset(0, 0),
            b: const Offset(2, 0),
            ca: const Offset(4, 1),
            cb: const Offset(4, 3),
            tap: const Offset(1.8, 0),
          ),
          isNull,
        );
      });
    });

    group('trim: a wall cut back to the wall it meets', () {
      test('a tap on the first piece moves the wall start to the crossing', () {
        final ({Offset a, Offset b})? r = trimRunToBoundary(
          a: const Offset(0, 0),
          b: const Offset(8, 0),
          ca: const Offset(4, -2),
          cb: const Offset(4, 2),
          tap: const Offset(1, 0),
        );
        expect(r, isNotNull);
        expect(r!.a.dx, closeTo(4, 1e-9));
        expect(r.a.dy, closeTo(0, 1e-9));
        expect(r.b.dx, closeTo(8, 1e-9));
        // What is left is 4.00 m of the 8.00: the cut is in the data, so the
        // quantities and the DXF get 4.00 too.
        expect((r.b - r.a).distance, closeTo(4, 1e-9));
      });

      test('a tap on the second piece moves the wall end to the crossing', () {
        final ({Offset a, Offset b})? r = trimRunToBoundary(
          a: const Offset(0, 0),
          b: const Offset(8, 0),
          ca: const Offset(4, -2),
          cb: const Offset(4, 2),
          tap: const Offset(7, 0),
        );
        expect(r, isNotNull);
        expect(r!.a.dx, 0);
        expect(r.b.dx, closeTo(4, 1e-9));
        expect((r.b - r.a).distance, closeTo(4, 1e-9));
      });

      test('two walls that only would meet if extended have nothing to cut', () {
        final ({Offset a, Offset b})? r = trimRunToBoundary(
          a: const Offset(0, 0),
          b: const Offset(2, 0),
          ca: const Offset(4, -2),
          cb: const Offset(4, 2),
          tap: const Offset(1, 0),
        );
        expect(r, isNull);
      });

      test('parallel walls never cross, so nothing is cut', () {
        expect(
          trimRunToBoundary(
            a: const Offset(0, 0),
            b: const Offset(8, 0),
            ca: const Offset(0, 1),
            cb: const Offset(8, 1),
            tap: const Offset(2, 0),
          ),
          isNull,
        );
      });

      test('a wall already cut at that crossing is left alone', () {
        expect(
          trimRunToBoundary(
            a: const Offset(4, 0),
            b: const Offset(8, 0),
            ca: const Offset(4, -2),
            cb: const Offset(4, 2),
            tap: const Offset(5, 0),
          ),
          isNull,
        );
      });
    });

    group('offset: a wall drawn beside a wall', () {
      test('it is the same length, the same direction, and the distance asked for', () {
        final (Offset a, Offset b) = offsetRun(
          const Offset(1, 1),
          const Offset(5, 1),
          0.3,
        );
        expect((b - a).distance, closeTo(4.0, 1e-9));
        // Parallel: the run is the same vector.
        expect(b - a, const Offset(4, 0));
        // And every point is 0.30 m from the line it came from, measured
        // perpendicular - the distance a man with a tape reads, not the
        // distance between the two first ends.
        final Offset n = Offset(-(b - a).dy, (b - a).dx) / (b - a).distance;
        final double gap = (a - const Offset(1, 1)).dx * n.dx + (a - const Offset(1, 1)).dy * n.dy;
        expect(gap.abs(), closeTo(0.3, 1e-9));
      });

      test('the two sides are the two sides, and they are 2 x the distance apart', () {
        final (Offset al, Offset bl) = offsetRun(const Offset(0, 0), const Offset(4, 0), 0.25, left: true);
        final (Offset ar, Offset br) = offsetRun(const Offset(0, 0), const Offset(4, 0), 0.25, left: false);
        // The plan's y runs up the page, so left of a wall going right is +y.
        expect(al.dy, closeTo(0.25, 1e-9));
        expect(ar.dy, closeTo(-0.25, 1e-9));
        expect((al - ar).distance, closeTo(0.5, 1e-9));
        expect(bl.dy, closeTo(0.25, 1e-9));
        expect(br.dy, closeTo(-0.25, 1e-9));
      });

      test('a wall that runs up the page offsets across the page, not along it', () {
        final (Offset a, Offset b) = offsetRun(const Offset(2, 0), const Offset(2, 5), 0.4);
        // Left of a wall running up the page is to the left of the page.
        expect(a.dx, closeTo(1.6, 1e-9));
        expect(b.dx, closeTo(1.6, 1e-9));
        expect(a.dy, 0);
        expect(b.dy, 5);
      });

      test('a wall with no length has no side, and it comes back untouched', () {
        final (Offset a, Offset b) = offsetRun(const Offset(3, 3), const Offset(3, 3), 0.3);
        expect(a, const Offset(3, 3));
        expect(b, const Offset(3, 3));
      });

      test('an offset wall is a new row: the old one keeps its name and its openings', () {
        final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[_wall('W1', 0, 0, 4, 0)];
        final (Offset a, Offset b) = offsetRun(const Offset(0, 0), const Offset(4, 0), 0.3);
        final List<Map<String, dynamic>> next = withWallRow(
          rows,
          wallRow(id: nextWallId(rows), a: a, b: b),
        );
        expect(next, hasLength(2));
        expect(next.first['id'], 'W1');
        expect(next.first['y0'], 0);
        expect(next.last['id'], 'W2');
        // Left of a wall running right is up the page, so the copy is at y +0.3.
        expect(next.last['y0'], closeTo(0.3, 1e-9));
        // The openings key is untouched by an offset: the door was cut in W1.
        expect(next.where((Map<String, dynamic> r) => r.containsKey('wallId')), isEmpty);
      });
    });

    test('a new wall is added, and a deleted one takes nothing with it', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        _wall('W1', 0, 0, 5, 0),
        _wall('W2', 0, 3, 5, 3),
      ];
      final List<Map<String, dynamic>> added = withWallRow(
        rows,
        wallRow(id: 'W3', a: const Offset(0, 6), b: const Offset(5, 6)),
      );
      expect(added.map((Map<String, dynamic> r) => r['id']), <String>['W1', 'W2', 'W3']);
      expect(withoutWallRow(added, 'W2').map((Map<String, dynamic> r) => r['id']), <String>['W1', 'W3']);
    });
  });
}
