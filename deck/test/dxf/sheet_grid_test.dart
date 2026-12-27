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
    const xs = [0.0, 5000.0, 10000.0, 15000.0];
    const ys = [0.0, 6000.0, 12000.0];
    final doc = DxfDocument();
    const grid = SheetGrid(xs: xs, ys: ys);
    grid.draw(doc, leftTo: -3000, bottomTo: -3000);
    final read = readDxf(doc.toDxf());

    final numbers = [for (var i = 0; i < xs.length; i++) SheetGrid.numberAt(i)];
    final letters = [for (var i = 0; i < ys.length; i++) SheetGrid.letterAt(i)];
    expect(numbers, ['1', '2', '3', '4']);
    expect(letters, ['A', 'B', 'C']);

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
    for (final l in vertical) {
      expect(l.y1 == -3000 || l.y2 == -3000, isTrue,
          reason: 'an axis does not reach the drawing edge');
    }
    for (final l in horizontal) {
      expect(l.x1 == -3000 || l.x2 == -3000, isTrue,
          reason: 'an axis does not reach the drawing edge');
    }
  });

  test('the bubbles sit at the two edges a reader starts from', () {
    final doc = DxfDocument();
    const grid = SheetGrid(xs: [0.0, 5000.0], ys: [0.0, 6000.0]);
    grid.draw(doc, leftTo: -3000, bottomTo: -3000);
    final read = readDxf(doc.toDxf());
    final bubbles = doc.entities.whereType<DxfCircle>().toList();
    expect(bubbles.length, 4, reason: 'two numbers and two letters');
    for (final b in bubbles) {
      expect(
        b.centre.y == -3000 || b.centre.x == -3000,
        isTrue,
        reason: 'a bubble is not on the edge it belongs to',
      );
    }
  });
}
