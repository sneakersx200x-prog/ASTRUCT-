import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/beam_model.dart';
import 'package:astruct/engine/design/frame/influence_line.dart';

/// The numbers on the influence sheets, against the laws they have to obey.
///
/// A drawing that looks right is not a drawing that is right. Each of these is a
/// property of influence lines that no layout can fake: the shear line steps by
/// exactly one at the section, the reactions of a unit load sum to one wherever
/// the load stands, and a symmetric beam has symmetric lines.
void main() {
  BeamModel simple() => BeamModel(
    spans: const [6.0],
    supports: const [SupportKind.pin, SupportKind.roller],
    label: 'B1',
  );

  BeamModel continuous() => BeamModel(
    spans: const [6.0, 7.0, 6.0],
    supports: const [
      SupportKind.pin,
      SupportKind.roller,
      SupportKind.roller,
      SupportKind.roller,
    ],
    label: 'B1',
  );

  for (final (name, beam) in [
    ('a simple beam', simple()),
    ('a continuous beam', continuous()),
  ]) {
    final sections = beam.spans.length == 1
        ? const [3.0]
        : const [3.0, 9.5, 16.0];
    final set = influenceLines(beam, sections: sections, steps: 80);

    test('$name: the shear steps by one at every section', () {
      expect(set.shears, hasLength(sections.length));
      for (final q in set.shears) {
        // The two values at the section are the two sides of it, and the step
        // between them is the unit load itself: 1.000, not a number near it.
        expect(q.maxValue - q.minValue, closeTo(1.0, 1e-9),
            reason: 'the step at ${q.label}');
      }
    });

    test('$name: the reactions of a unit load sum to one', () {
      // Wherever the unit load stands, the supports carry it between them.
      final xs = set.reactions.first.positions;
      for (var i = 0; i < xs.length; i++) {
        var sum = 0.0;
        for (final r in set.reactions) {
          sum += r.values[i];
        }
        expect(sum, closeTo(1.0, 1e-9),
            reason: 'the reactions at x = ${xs[i].toStringAsFixed(2)}');
      }
    });

    test('$name: the moment at the section is zero at both ends of the beam',
        () {
      for (final m in set.moments) {
        expect(m.at(0), closeTo(0, 1e-9), reason: '${m.label} at the left end');
        expect(m.at(beam.length), closeTo(0, 1e-9),
            reason: '${m.label} at the right end');
      }
    });
  }

  test('the continuous beam is symmetric, and so are its lines', () {
    final beam = continuous();
    final set = influenceLines(beam, sections: const [3.0, 9.5, 16.0], steps: 80);
    // RA and RD, RB and RC: a symmetric beam has the mirror image of each line.
    for (final (left, right) in [
      (set.reactions[0], set.reactions[3]),
      (set.reactions[1], set.reactions[2]),
    ]) {
      expect(left.maxValue, closeTo(right.maxValue, 1e-9));
      expect(left.minValue, closeTo(right.minValue, 1e-9));
    }
    // A section in the first span mirrors the one in the last.
    expect(set.moments[0].maxValue, closeTo(set.moments[2].maxValue, 1e-9));
  });
}
