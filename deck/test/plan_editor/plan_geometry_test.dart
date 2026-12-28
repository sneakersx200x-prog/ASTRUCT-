// The snaps, asked as questions with numbers in them.
//
// A snap that "feels right" is not a snap: the drawing has to put the point
// somewhere exact, and it has to say what caught it. Every case below gives a
// finger position and asks for both the point and the kind, so a change that
// makes the drawing stick to something else has to change a test with it.
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/plan_editor/plan_geometry.dart';

/// 40 px to the metre is the drawing at a comfortable zoom on a phone; the
/// tolerance is 14 px, so 0.35 m either side of a point counts as on it.
const double kPxPerM = 40;

const SnapSettings kAll = SnapSettings();

SnapSettings noGrid() => kAll.copyWith(grid: false);

void main() {
  group('a finger on empty drawing', () {
    test('nothing armed: the point is where the finger is', () {
      const SnapSettings off = SnapSettings(
        grid: false,
        endpoint: false,
        midpoint: false,
        perpendicular: false,
        ortho: false,
        close: false,
        equalRun: false,
      );
      final SnapHit h = resolveSnap(
        raw: const Offset(1.13, 2.07),
        settings: off,
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(1.13, 2.07));
      expect(h.kind, SnapKind.free);
    });

    test('the grid takes the point to the nearest quarter metre', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(1.13, 2.07),
        settings: kAll,
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(1.25, 2.00));
      expect(h.kind, SnapKind.grid);
    });

    test('the grid is not a quarter metre when the settings say otherwise', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(1.13, 2.07),
        settings: kAll.copyWith(gridStepM: 0.10),
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(1.10, 2.10));
    });
  });

  group('an end that is already on the drawing', () {
    test('the end of a wall beats the grid it sits beside', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(5.06, 0.06),
        runs: const <PlanRunM>[PlanRunM('W1', Offset(0, 0), Offset(5, 0))],
        points: const <Offset>[Offset(5, 0)],
        settings: kAll,
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(5, 0));
      expect(h.kind, SnapKind.endpoint);
    });

    test('the middle of a wall', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(3.10, 0.10),
        runs: const <PlanRunM>[PlanRunM('W1', Offset(0, 0), Offset(6, 0))],
        settings: noGrid(),
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(3, 0));
      expect(h.kind, SnapKind.midpoint);
    });
  });

  group('a point that belongs on a wall', () {
    test('standing on a wall is exact, and says so', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(2.0, 0.20),
        runs: const <PlanRunM>[PlanRunM('W1', Offset(0, 0), Offset(6, 0))],
        settings: noGrid(),
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(2, 0));
      expect(h.kind, SnapKind.onWall);
    });

    test('a right angle onto the wall from the point being drawn from', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(2.10, 0.10),
        anchor: const Offset(2, 5),
        runs: const <PlanRunM>[PlanRunM('W1', Offset(0, 0), Offset(6, 0))],
        settings: noGrid(),
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(2, 0));
      expect(h.kind, SnapKind.perpendicular);
    });
  });

  group('the wall being drawn', () {
    test('square to the one it starts from', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(3.2, 0.4),
        anchor: Offset.zero,
        settings: SnapSettings(grid: false, equalRun: false),
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(3.2, 0));
      expect(h.kind, SnapKind.ortho);
    });

    test('square, and then on the grid along the one free coordinate', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(3.2, 0.4),
        anchor: Offset.zero,
        settings: kAll.copyWith(equalRun: false),
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(3.25, 0));
      // Both snaps were applied - the free coordinate rounded to 0.25 m and the
      // line held on the anchor's axis - and the one that is reported is the
      // square. It used to report `grid`, so the chip said "GRID" on a wall the
      // man had just made exactly horizontal: the fact he needs, that the wall
      // is at 0/90, was the one fact left unsaid.
      expect(h.kind, SnapKind.ortho);
    });
  });

  group('closing the shape', () {
    test('the first point of the run catches the end of it', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(0.10, 0.05),
        anchor: const Offset(5, 0),
        chainStart: Offset.zero,
        chainCanClose: true,
        settings: kAll,
        pxPerM: kPxPerM,
      );
      expect(h.point, Offset.zero);
      expect(h.kind, SnapKind.close);
    });

    test('a run of one point is not a shape and does not close', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(0.10, 0.05),
        anchor: Offset.zero,
        chainStart: Offset.zero,
        chainCanClose: false,
        settings: kAll,
        pxPerM: kPxPerM,
      );
      expect(h.kind, isNot(SnapKind.close));
    });

    test('closing beats an endpoint that is also within reach', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(0.10, 0),
        anchor: const Offset(5, 0),
        chainStart: Offset.zero,
        chainCanClose: true,
        points: const <Offset>[Offset(0.15, 0)],
        settings: kAll,
        pxPerM: kPxPerM,
      );
      expect(h.kind, SnapKind.close);
      expect(h.point, Offset.zero);
    });
  });

  group('the length of a wall already drawn', () {
    const List<PlanRunM> runs = <PlanRunM>[PlanRunM('W2', Offset(0, 5), Offset(5, 5))];

    test('the wall opposite comes out the same length, not nearly', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(4.92, 0.10),
        anchor: Offset.zero,
        runs: runs,
        settings: kAll,
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(5, 0));
      expect(h.kind, SnapKind.equalRun);
      expect(h.lengthM, 5);
      expect(h.targetId, 'W2');
    });

    test('a length nowhere near another wall is left to the grid', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(3.0, 0.05),
        anchor: Offset.zero,
        runs: runs,
        settings: kAll,
        pxPerM: kPxPerM,
      );
      expect(h.point, const Offset(3, 0));
      expect(h.kind, SnapKind.ortho);
    });

    test('a wall 0.10 m short of the one opposite is close, not equal', () {
      final NearRunMatch? near = nearEqualRun(
        anchor: Offset.zero,
        to: const Offset(4.9, 0),
        runs: runs,
      );
      expect(near, isNotNull);
      expect(near!.run.id, 'W2');
      expect(near.lengthM, 5);
      expect(near.gapM, closeTo(0.10, 1e-9));
    });

    test('a wall well short of it is not close and says nothing', () {
      expect(
        nearEqualRun(anchor: Offset.zero, to: const Offset(4.0, 0), runs: runs),
        isNull,
      );
    });

    test('a wall that matches exactly is the snap answer, not a warning', () {
      expect(
        nearEqualRun(anchor: Offset.zero, to: const Offset(5, 0), runs: runs),
        isNull,
      );
    });

    test('a wall running the other way is not compared to it', () {
      expect(
        nearEqualRun(anchor: Offset.zero, to: const Offset(0, 4.9), runs: runs),
        isNull,
      );
    });
  });

  group('the tolerance is pixels, not metres', () {
    test('zoomed in, the same finger is too far from the point to catch it', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(5.20, 0),
        points: const <Offset>[Offset(5, 0)],
        settings: kAll,
        pxPerM: 100,
      );
      expect(h.kind, SnapKind.grid);
      expect(h.point, const Offset(5.25, 0));
    });

    test('zoomed out, the same gap catches it', () {
      final SnapHit h = resolveSnap(
        raw: const Offset(5.20, 0),
        points: const <Offset>[Offset(5, 0)],
        settings: kAll,
        pxPerM: 20,
      );
      expect(h.kind, SnapKind.endpoint);
    });
  });

  group('what the drawing writes', () {
    test('a length always states two decimals', () {
      expect(lengthText(5), '5.00');
      expect(lengthText(5.125), '5.13');
    });

    test('an angle drops a trailing zero but keeps a real fraction', () {
      expect(angleText(90), '90');
      expect(angleText(90.5), '90.5');
      expect(segmentAngleDeg(Offset.zero, const Offset(0, 1)), 90);
      expect(segmentAngleDeg(Offset.zero, const Offset(-1, 0)), 180);
      expect(segmentAngleDeg(Offset.zero, const Offset(0, -1)), 270);
    });

    test('a chip with nothing being drawn has nothing to say', () {
      expect(pendingIsDrawn(null, const Offset(1, 0)), isFalse);
      expect(pendingIsDrawn(Offset.zero, null), isFalse);
      expect(pendingIsDrawn(Offset.zero, Offset.zero), isFalse);
      // A finger that has not left the point yet: a wall of 5 mm is not a wall.
      expect(pendingIsDrawn(Offset.zero, const Offset(0.005, 0)), isFalse);
      expect(pendingIsDrawn(Offset.zero, const Offset(0.02, 0)), isTrue);
    });

    test('an angle is square only when a plan would be square there', () {
      expect(squareAngle(0), isTrue);
      expect(squareAngle(90), isTrue);
      expect(squareAngle(180), isTrue);
      expect(squareAngle(270), isTrue);
      expect(squareAngle(359.9), isTrue);
      expect(squareAngle(37), isFalse);
      expect(squareAngle(90.5), isFalse);
    });

    test('every kind has a word', () {
      for (final SnapKind k in SnapKind.values) {
        expect(snapWord(k), isNotEmpty);
      }
    });
  });
}
