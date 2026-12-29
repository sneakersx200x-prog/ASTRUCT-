import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/sheet_grid.dart';

import 'dxf_guard.dart';

// Every plan in the set stands on one grid, and the grid is numbered once. A
// tag that says 'C3' is a place; a place nobody can find on the sheet is a tag a
// man guesses at.
void main() {
  test('the axes are one per grid line, numbered without a gap', () {
    // Three bays one way and two the other: four axes and three.
    const xs = [0.0, 5000.0, 10000.0, 12320.0];
    const ys = [0.0, 6000.0, 12000.0];
    final doc = DxfDocument();
    const grid = SheetGrid(xs: xs, ys: ys);
    grid.draw(doc,
        around: (minX: 0, maxX: 15000, minY: 0, maxY: 12000));
    final read = readDxf(doc.toDxf());

    final numbers = [for (var i = 0; i < xs.length; i++) SheetGrid.numberAt(i)];
    final letters = [for (var i = 0; i < ys.length; i++) SheetGrid.letterAt(i)];
    expect(numbers, ['1', '2', '3', '4']);
    expect(letters, ['A', 'B', 'C']);

    // Past twenty-six lines the letters carry: AA, AB, .. AZ, BA, .. ZZ, AAA.
    // The rule that appended the round to the letter printed 'A1' for the
    // twenty-seventh axis, which reads as a grid tag or a plate number.
    expect([for (var i = 0; i < 3; i++) SheetGrid.letterAt(i)], ['A', 'B', 'C']);
    expect(SheetGrid.letterAt(25), 'Z');
    expect(SheetGrid.letterAt(26), 'AA');
    expect(SheetGrid.letterAt(27), 'AB');
    expect(SheetGrid.letterAt(51), 'AZ');
    expect(SheetGrid.letterAt(52), 'BA');
    expect(SheetGrid.letterAt(701), 'ZZ');
    expect(SheetGrid.letterAt(702), 'AAA');

    for (final n in numbers) {
      expect(read.texts.where((t) => t.text.trim() == n), isNotEmpty,
          reason: 'axis $n is not on the drawing');
    }
    for (final l in letters) {
      expect(read.texts.where((t) => t.text.trim() == l), isNotEmpty,
          reason: 'axis $l is not on the drawing');
    }

    // One line per axis in each direction, and every line runs to the edge the
    // caller gave: an axis that stops short of the plan is an axis a reader
    // cannot follow to the tag that names it.
    final vertical = read.lines
        .where((l) => (l.x1 - l.x2).abs() < 0.5 && (l.y1 - l.y2).abs() > 1)
        .toList();
    final horizontal = read.lines
        .where((l) => (l.y1 - l.y2).abs() < 0.5 && (l.x1 - l.x2).abs() > 1)
        .toList();
    expect(vertical.length, xs.length);
    expect(horizontal.length, ys.length);
    // Every axis is a centre line in the file: an axis drawn continuous is an
    // axis a reader can take for an edge of concrete, and a file that says
    // CENTER while the page prints solid is the page a man believes.
    final pairs = dxfPairs(doc.toDxf());
    var lineCount = 0;
    for (var i = 0; i < pairs.length; i++) {
      if (pairs[i].$1 != 0 || pairs[i].$2.trim() != 'LINE') continue;
      lineCount++;
      final body = <int, String>{};
      for (var j = i + 1; j < pairs.length && pairs[j].$1 != 0; j++) {
        body.putIfAbsent(pairs[j].$1, () => pairs[j].$2.trim());
      }
      expect(body[6], 'CENTER',
          reason: 'an axis line is not a centre line in the file');
    }
    expect(lineCount, xs.length + ys.length);

    // A fixed room past the plan, not the sheet's edge: the bubble's centre is
    // 320 units past the last axis, and the line stops at the bubble's edge.
    //
    // The line used to run the whole 320, through the bubble and through the
    // number set inside it: the guard read that as a dimension line crossing a
    // label, and on paper it looks like one. The bubble is the last thing on an
    // axis, so the axis ends where the bubble begins - 300 units in, the
    // bubble's own radius.
    for (final l in vertical) {
      final low = l.y1 < l.y2 ? l.y1 : l.y2;
      final high = l.y1 < l.y2 ? l.y2 : l.y1;
      expect(low, closeTo(-20, 0.5), reason: 'the foot of an axis');
      expect(high, closeTo(12020, 0.5), reason: 'the head of an axis');
    }
    for (final l in horizontal) {
      final low = l.x1 < l.x2 ? l.x1 : l.x2;
      final high = l.x1 < l.x2 ? l.x2 : l.x1;
      expect(low, closeTo(-20, 0.5), reason: 'the left of an axis');
      expect(high, closeTo(15020, 0.5), reason: 'the right of an axis');
    }
  });

  test('the bubbles sit on all four edges', () {
    final doc = DxfDocument();
    const grid = SheetGrid(xs: [0.0, 5000.0], ys: [0.0, 6000.0]);
    grid.draw(doc,
        around: (minX: 0, maxX: 15000, minY: 0, maxY: 12000));
    final read = readDxf(doc.toDxf());
    final bubbles = doc.entities.whereType<DxfCircle>().toList();
    // Four edges, both ends of every axis: eight for two axes each way.
    expect(bubbles.length, 8,
        reason: 'a bubble at each end of every axis, on all four edges');
    for (final b in bubbles) {
      bool near(double a, double b) => (a - b).abs() < 0.5;
      final onEdge = near(b.centre.y, -320) ||
          near(b.centre.y, 12320) ||
          near(b.centre.x, -320) ||
          near(b.centre.x, 15320);
      expect(onEdge, isTrue, reason: 'a bubble is not on an edge');
    }
    // Each of the four edges carries its own count: two numbers at the foot and
    // two at the head, two letters on the left and two on the right.
    for (final edge in [
      (0.0, -320.0, 'foot'),
      (0.0, 12320.0, 'head'),
      (-320.0, 0.0, 'left'),
      (15320.0, 0.0, 'right'),
    ]) {
      final onEdge = edge.$3 == 'foot' || edge.$3 == 'head'
          ? bubbles.where((b) => (b.centre.y - edge.$2).abs() < 0.5)
          : bubbles.where((b) => (b.centre.x - edge.$1).abs() < 0.5);
      expect(onEdge.length, 2, reason: 'the ${edge.$3} edge carries two');
    }
  });

  // The grid is the file every plan in the set turns on: a name that repeats, or
  // a name with a digit in it, is a mistake that lands on every plate at once.
  test('no two axes share a name, and no axis name carries a digit', () {
    final names = [for (var i = 0; i < 1000; i++) SheetGrid.letterAt(i)];
    expect(names.toSet().length, names.length,
        reason: 'two axes answer to one name');
    for (final n in names) {
      expect(RegExp(r'[0-9]').hasMatch(n), isFalse,
          reason: 'axis $n carries a digit: it reads as a grid tag or a plate '
              'number, and a man cannot tell which');
    }
    // And the numbers run without a gap, from one.
    final numbers = [for (var i = 0; i < 300; i++) SheetGrid.numberAt(i)];
    expect(numbers.first, '1');
    expect(numbers.toSet().length, numbers.length);
  });
}
