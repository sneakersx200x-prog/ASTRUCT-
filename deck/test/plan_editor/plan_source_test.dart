// The rows are the building, and the drawing is what reads them.
//
// These are the two things that must not drift: a wall drawn on the canvas has
// to be the row the walls screen prints, and an opening that no longer fits the
// wall it cuts has to stay in the project while the drawing refuses to place it.
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plan_editor/plan_source.dart';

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
      p.setValue('walls', 'rows', <Map<String, dynamic>>[_wall('W1', 0, 0, 10, 0)]);

      final PlanSource after = planSourceOf(p);
      expect(after.openings, isEmpty);
      expect(after.hanging.single.kind, HangKind.outsideWall);
      // The row is still in the project. Removing it here would be the app
      // deleting what he typed because it could not draw it.
      expect(openingRows(p), hasLength(1));
    });
  });

  group('a piece of furniture standing on a wall', () {
    final PlanWall wall = PlanWall(
      id: 'W1',
      a: const Offset(0, 0),
      b: const Offset(6, 0),
      thicknessM: 0.25,
      heightM: 3,
      level: 0,
      designed: false,
    );

    PlanItem desk(Offset at, {double angle = 0}) => PlanItem(
      id: 'D1',
      kind: 'desk',
      at: at,
      angleDeg: angle,
      wM: 1.4,
      dM: 0.7,
    );

    test('a desk over the wall is reported', () {
      expect(itemOverlapsWall(desk(const Offset(3, 0)), wall), isTrue);
    });

    test('a desk beside the wall is not', () {
      expect(itemOverlapsWall(desk(const Offset(3, 1.5)), wall), isFalse);
    });

    test('a desk turned across the wall is reported', () {
      expect(itemOverlapsWall(desk(const Offset(3, 0.5), angle: 90), wall), isTrue);
    });

    test('a desk just short of the wall is not', () {
      // 0.35 half the short side + 0.125 half the wall: 0.5 m away clears it.
      expect(itemOverlapsWall(desk(const Offset(3, 0.52)), wall), isFalse);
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
