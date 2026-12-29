// S-04's two numbers that a piling rig sets out from.
//
// The plan already carried the cap's size, its pile count and the pile diameter.
// What it did not carry is the distance from a pile's centre to the cap's face -
// the number a man measures with a tape on site - and any word at all about a
// cap whose section is over a limit. Both are held here on a plate built from
// the design's own fractions, so the numbers are measured on the drawing.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

/// A cap 740 wide with one pile in the middle, and a 2540 x 740 cap with two
/// piles at a quarter and three quarters of its length: the shapes the caps
/// engine made on the reference building.
PilePlanCap cap({
  String mark = 'C1',
  double lengthMm = 740,
  double widthMm = 740,
  List<(double, double)> fractions = const <(double, double)>[(0.5, 0.5)],
  bool overLimit = false,
}) => PilePlanCap(
      mark: mark,
      xMm: 5000,
      yMm: 6000,
      lengthMm: lengthMm,
      widthMm: widthMm,
      pileDiameterMm: 600,
      pileFractions: fractions,
      pileLengthM: 12,
      leastSpacingMm: 1800,
      overLimit: overLimit,
    );

PileLayoutPlate plate(List<PilePlanCap> caps) => PileLayoutPlate(
      xAtMm: const <double>[0, 5000, 10000],
      yAtMm: const <double>[0, 6000],
      caps: caps,
      pileCapacityKn: 746.9,
    );

void main() {
  group('the setout distance', () {
    test('is the pile centre to the nearest cap face, both directions', () {
      // A single pile in the middle of a 740 square: 370 to every face.
      expect(cap().edgeMm, closeTo(370, 1e-9));
      // Two piles at a quarter and three quarters of a 2540 cap: 635 along the
      // length, and 370 across it - the smaller one governs the setout.
      final PilePlanCap two = cap(
        mark: 'C2',
        lengthMm: 2540,
        fractions: const <(double, double)>[(0.25, 0.5), (0.75, 0.5)],
      );
      expect(two.edgeMm, closeTo(370, 1e-9));
    });

    test('is a column of the pile schedule, beside the count', () {
      final PlateView schedule = plate(<PilePlanCap>[cap()]).schedule(50);
      final List<String> words = schedule.view.entities
          .whereType<Txt>()
          .map((Txt t) => t.text)
          .toList();
      expect(words, contains('EDGE mm'));
      expect(words, contains('370'), reason: words.join(' | '));
      // The plan still carries the two numbers a piling rig orders from.
      final PlateView plan = plate(<PilePlanCap>[cap()]).plan(50);
      final List<String> planWords = plan.view.entities
          .whereType<Txt>()
          .map((Txt t) => t.text)
          .toList();
      expect(planWords.any((String w) => w.contains('\u00d7 \u03c6600')), isTrue);
    });
  });

  group('the over-limit mark', () {
    test('a cap that closes carries no mark', () {
      final PlateView plan = plate(<PilePlanCap>[cap()]).plan(50);
      final String words = plan.view.entities
          .whereType<Txt>()
          .map((Txt t) => t.text)
          .join(' | ');
      expect(words.contains('OVER LIMIT'), isFalse);
      expect(plan.notes.join(' ').contains('over its limit'), isFalse);
    });

    test('a cap over a limit is marked in words, and the notes name it', () {
      final PlateView plan = plate(<PilePlanCap>[
        cap(mark: 'C9', lengthMm: 2540, overLimit: true,
            fractions: const <(double, double)>[(0.25, 0.5), (0.75, 0.5)]),
      ]).plan(50);
      final List<String> words = plan.view.entities
          .whereType<Txt>()
          .map((Txt t) => t.text)
          .toList();
      final String mark =
          words.firstWhere((String w) => w.contains('OVER LIMIT'));
      // The mark is two words on the plan, because a sentence there runs across
      // the next grid line; the sheet that names the row is named in the notes,
      // which is where a reader has room for it.
      expect(mark.trim(), 'OVER LIMIT');
      final String notes = plan.notes.join(' ');
      expect(notes, contains('C9'));
      expect(notes, contains('S-03b'));
    });

    test('the mark is off the cap and off its own count line', () {
      final PlateView plan = plate(<PilePlanCap>[cap(overLimit: true)]).plan(50);
      final List<Txt> texts = plan.view.entities.whereType<Txt>().toList();
      final Txt over =
          texts.firstWhere((Txt t) => t.text.contains('OVER LIMIT'));
      for (final Txt other in texts) {
        if (identical(other, over)) continue;
        final bool apart = (other.at.y - over.at.y).abs() >= over.heightMm ||
            (other.at.x - over.at.x).abs() >=
                TextMetrics.widthMm(other.text, other.heightMm);
        expect(apart, isTrue,
            reason: '"${over.text}" sits on "${other.text}"');
      }
    });
  });
}
