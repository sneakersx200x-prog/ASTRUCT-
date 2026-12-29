// The fourth deflection limit: the instantaneous part, and the two ways the
// page can be read.
//
// The engine had three limits - L/250 total, L/450 cantilever, L/360 on the
// instantaneous live part - and the fourth number the code prints is the same
// L/360 read differently: the instantaneous deflection at **dead plus half the
// live load**, less the dead alone, rather than at dead plus the whole live
// load.
//
// The two are not the same number and the difference is not small: the
// deflection is linear in the load, so at half the live load the part under the
// limit is half as large. A section that fails the first can pass the second.
//
//   delta_(D + L) - delta_D   = k L        (the whole live load)
//   delta_(D + 0.5L) - delta_D = k x 0.5L  (half of it)
//
// which is why the test below holds the ratio at exactly one half, and why both
// numbers are reported instead of one being chosen: the page that settles which
// reading the clause means is p.4-64, and it has not been read against this
// line.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_deflection.dart';

/// Pins one number and, when it moves, prints where it came from, what it was,
/// what the engine now returns and by how much.
void _pin(
  String what,
  String source,
  double expected,
  double actual, {
  double tolerance = 1e-9,
}) {
  final delta = actual - expected;
  final pct = expected == 0 ? double.infinity : delta / expected * 100;
  expect(
    actual,
    closeTo(expected, tolerance),
    reason:
        '$what\n'
        '  source    : $source\n'
        '  old value : $expected\n'
        '  new value : $actual\n'
        '  difference: $delta (${pct.toStringAsFixed(3)}%)',
  );
}

SlabPanelDeflectionInput _panel() => const SlabPanelDeflectionInput(
  shortSpanMm: 6000,
  thicknessMm: 200,
  effectiveDepthMm: 165,
  fcu: 30,
  fy: 400,
  asProvidedMm2: 800,
  momentServiceKnm: 40,
  wDeadKnm2: 8,
  wLiveKnm2: 4,
  zeta: 2.0,
  muDash: 0,
  elasticFactor: 5 / 384,
  elasticFactorBasis: 'simply supported, structural analysis',
);

void main() {
  test('the half-live reading is exactly half of the full one', () {
    final d = slabPanelDeflection(_panel());
    expect(d, isNotNull);
    // Linear in the load, so the live part at half the live load is half the
    // live part at the whole of it. This is the arithmetic, not a tolerance.
    _pin(
      'delta_(D+0.5L) - delta_D',
      'half of the full instantaneous part, because the deflection is linear '
          'in the load',
      d!.deltaLiveInstantMm / 2,
      d.deltaLiveInstantHalfMm,
      tolerance: 1e-9,
    );
    expect(
      d.deltaLiveInstantHalfMm,
      lessThan(d.deltaLiveInstantMm),
      reason: 'half the live load is a smaller deflection than all of it',
    );
  });

  test('both readings are judged against the same L/360', () {
    final d = slabPanelDeflection(_panel())!;
    _pin(
      'the L/360 limit on a 6 m span',
      'Eq 4-76, p.4-64: L/360',
      6000 / 360,
      d.limitLiveInstantMm,
      tolerance: 1e-9,
    );
    // Each reading is compared with the same limit; neither comparison is the
    // other's.
    expect(d.liveOk, d.deltaLiveInstantMm <= d.limitLiveInstantMm);
    expect(d.liveHalfOk, d.deltaLiveInstantHalfMm <= d.limitLiveInstantMm);
  });

  test('the notes say there are two readings and why', () {
    final d = slabPanelDeflection(_panel())!;
    expect(
      d.notes.any((n) => n.contains('L/360') && n.contains('twice')),
      isTrue,
      reason: 'a reader has to be told the limit is printed on two numbers, '
          'or the second one looks like a mistake: ${d.notes}',
    );
  });

  test('the function itself is the subtraction, and nothing else', () {
    _pin(
      'a hand case',
      'delta_(D+0.5L) = 9.0 mm, delta_D = 4.0 mm',
      5.0,
      liveInstantHalfDeflectionMm(deadPlusHalfLiveMm: 9.0, deadMm: 4.0),
    );
    _pin(
      'the whole-live case beside it',
      'Eq 4-77: delta_(D+L) = 11.0 mm, delta_D = 4.0 mm',
      7.0,
      instantLiveDeflectionMm(deadPlusLiveMm: 11.0, deadMm: 4.0),
    );
  });
}
