// The load cases, against the spans they are cut on.
//
// `beamCases` is arithmetic on the span ends: dead alone, dead with the live
// everywhere, and dead with the live on one span at a time. The interesting
// part is the cut - a live load drawn over the whole beam is clipped to the
// span, with its intensity interpolated at the cut - and that is closed form.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/beam_model.dart';
import 'package:astruct/engine/design/frame/load_cases.dart';

BeamModel _twoSpans() => BeamModel(
  spans: const <double>[6, 6],
  supports: const <SupportKind?>[
    SupportKind.pin,
    SupportKind.roller,
    SupportKind.roller,
  ],
);

void main() {
  test('two spans give four cases: dead, dead+live, and one per span', () {
    final List<(String, List<BeamLoad>)> cases = beamCases(
      _twoSpans(),
      <BeamLoad>[const BeamLoad.uniform(0, 12, 10)],
      <BeamLoad>[const BeamLoad.uniform(0, 12, 8)],
    );
    expect(cases.map((c) => c.$1).toList(), <String>[
      'دائم فقط',
      'دائم + حيّ كامل',
      'دائم + حيّ على البحر 1',
      'دائم + حيّ على البحر 2',
    ]);
    expect(cases, hasLength(4));
  });

  test('the live load is cut at the span end and keeps its intensity', () {
    final List<(String, List<BeamLoad>)> cases = beamCases(
      _twoSpans(),
      <BeamLoad>[const BeamLoad.uniform(0, 12, 10)],
      <BeamLoad>[const BeamLoad.uniform(0, 12, 8)],
    );
    // Span 1 is 0 to 6 of a 0 to 12 live load: t1 = 0, t2 = 6/12, and with
    // w1 = w2 = 8 the cut piece is 8 kN/m over 0 to 6.
    final BeamLoad first = cases[2].$2.last;
    expect(first.x1, 0);
    expect(first.x2, 6);
    expect(first.w1, 8);
    expect(first.w2, 8);
    // Span 2 is 6 to 12: the same intensity over the other half.
    final BeamLoad second = cases[3].$2.last;
    expect(second.x1, 6);
    expect(second.x2, 12);
    expect(second.w1, 8);
    expect(second.w2, 8);
  });

  test('a triangular load keeps its slope across the cut', () {
    final List<(String, List<BeamLoad>)> cases = beamCases(
      _twoSpans(),
      <BeamLoad>[const BeamLoad.uniform(0, 12, 10)],
      <BeamLoad>[const BeamLoad.distributed(0, 12, 0, 12)],
    );
    // 0 to 12 kN/m over 12 m is 1 kN/m per metre. The first half is 0 to 6:
    // the cut intensities are 0 and 6.
    final BeamLoad first = cases[2].$2.last;
    expect(first.w1, closeTo(0, 1e-12));
    expect(first.w2, closeTo(6, 1e-12));
    final BeamLoad second = cases[3].$2.last;
    expect(second.w1, closeTo(6, 1e-12));
    expect(second.w2, closeTo(12, 1e-12));
  });

  test('a point load belongs to the span it stands on', () {
    final List<(String, List<BeamLoad>)> cases = beamCases(
      _twoSpans(),
      <BeamLoad>[const BeamLoad.uniform(0, 12, 10)],
      <BeamLoad>[const BeamLoad.point(3, 20)],
    );
    // The point is at x = 3, on the first span only, so the second span has no
    // live load and its case is not listed.
    expect(cases, hasLength(3));
    expect(cases[2].$2.last.p, 20);
    expect(cases[2].$2.last.x1, 3);
  });

  test('a single span has no alternate case: it is the full one', () {
    final List<(String, List<BeamLoad>)> cases = beamCases(
      BeamModel(
        spans: const <double>[6],
        supports: const <SupportKind?>[SupportKind.pin, SupportKind.roller],
      ),
      <BeamLoad>[const BeamLoad.uniform(0, 6, 10)],
      <BeamLoad>[const BeamLoad.uniform(0, 6, 8)],
    );
    expect(cases, hasLength(2));
  });

  test('the envelope of one span is the wL^2/8 the hand gives', () {
    final BeamModel m = BeamModel(
      spans: const <double>[6],
      supports: const <SupportKind?>[SupportKind.pin, SupportKind.roller],
    );
    final BeamEnvelope e = buildEnvelope(
      m,
      dead: <BeamLoad>[const BeamLoad.uniform(0, 6, 10)],
      live: const <BeamLoad>[],
    );
    // A simply supported 6 m span under 10 kN/m: M = wL^2/8 = 10 * 36 / 8 = 45
    // kN.m at mid span, and each support carries wL/2 = 30 kN.
    expect(e.xs[30], closeTo(3, 1e-12));
    expect(e.maxM[30], closeTo(45, 0.05));
    expect(e.globalMaxM, closeTo(45, 0.05));
    expect(e.xAtGlobalMaxM, 30);
    expect(e.reactionMax.first, closeTo(30, 0.05));
    expect(e.stable, isTrue);
  });
}
