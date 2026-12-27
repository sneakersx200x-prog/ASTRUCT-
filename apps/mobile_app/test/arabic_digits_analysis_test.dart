// The last five places a number is typed, held where the analysis is.
//
// Three of them sit behind a screen that only draws its boxes once a building, a
// frame or a hole is in the project. A test that builds all of that is a test of
// the screen's setup, not of the number, so the work each box does was taken out
// of the widget and into a function: the box now calls the function, and this
// file calls the same one with ٢٥٠ in the box's place. A field that stops going
// through the function is a field number_boundaries_test.dart catches.
//
// Fields: Hole edge (load chain openings), Member length m (influence frame),
// Member angle deg (influence frame), Span dead load (influence),
// Span live load (influence).

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/influence/frame_model.dart';
import 'package:astruct/influence/frame_view.dart';
import 'package:astruct/influence/influence_screen.dart';
import 'package:astruct/load_chain.dart';
import 'package:astruct/load_chain_screen.dart';

void main() {
  group('a hole in a floor', () {
    const hole = SlabOpening(x0: 1, y0: 1, x1: 3, y1: 4, label: 'skylight');

    test('an edge typed as ٢٥٠ moves that edge to 250', () {
      final moved = openingAfterTypedEdge(hole, 0, '٢٥٠');
      expect(moved.x0, 250);
      expect(moved.y0, 1, reason: 'the other edges stay where they were');
      expect(moved.x1, 3);
      expect(moved.y1, 4);
      expect(moved.label, 'skylight', reason: 'the hole keeps its name');
    });

    test('the Arabic decimal separator reads as a decimal point', () {
      final moved = openingAfterTypedEdge(hole, 2, '٣٫٥');
      expect(moved.x1, 3.5);
    });

    test('a box that is not a number leaves the hole alone', () {
      final same = openingAfterTypedEdge(hole, 1, '');
      expect(same.y0, 1);
      expect(openingAfterTypedEdge(hole, 1, 'abc').y0, 1);
    });
  });

  group('a member of a frame', () {
    const a = FrameNode(0, 0);
    const b = FrameNode(6, 0);

    test('a length typed as ٤٫٥ moves the far end 4.5 m along the member', () {
      final node = frameNodeForTypedLength(a: a, b: b, typed: '٤٫٥');
      expect(node, isNotNull);
      expect(node!.x, closeTo(4.5, 1e-9));
      expect(node.y, closeTo(0, 1e-9));
    });

    test('an angle typed as ٩٠ turns the member upright', () {
      final node = frameNodeForTypedAngle(a: a, b: b, typed: '٩٠');
      expect(node, isNotNull);
      expect(node!.x, closeTo(0, 1e-9));
      expect(node.y, closeTo(6, 1e-9), reason: 'the length is kept');
    });

    test('a box that is not a number does not move the drawing', () {
      expect(frameNodeForTypedLength(a: a, b: b, typed: ''), isNull);
      expect(frameNodeForTypedLength(a: a, b: b, typed: 'abc'), isNull);
      expect(frameNodeForTypedAngle(a: a, b: b, typed: '—'), isNull);
    });
  });

  group('the per-span loads on the influence screen', () {
    test('a load typed as ٢٫٥ is two and a half kN/m on that span', () {
      final next = withSpanLoad(const [4, 4, 4, 4], 1, '٢٫٥');
      expect(next, [4, 2.5, 4, 4]);
    });

    test('a load above the ceiling is held at it, a negative one at zero', () {
      expect(withSpanLoad(const [4, 4, 4, 4], 0, '٧٠'), [60, 4, 4, 4]);
      expect(withSpanLoad(const [4, 4, 4, 4], 2, '-٥'), [4, 4, 0, 4]);
    });

    test('a box that is not a number leaves the span as it was', () {
      expect(withSpanLoad(const [4, 4, 4, 4], 3, ''), [4, 4, 4, 4]);
    });
  });
}
