// The cases one line is designed on, split out of the load it carries today.
//
// The app designs on one number: `model.designLoadKnm2` = 1.4 D + 1.6 L, which
// is equation (3-1) of cl 3-2-1-1 and nothing else. The wind and the earthquake
// are computed and drawn, and they never reach a design, because a design that
// takes one number has nowhere to put a second case.
//
// This file is the first step and it changes no number. It takes the factored
// load a line carries and splits it back into the two cases the clause names -
// dead alone and live alone, unfactored - so the combination engine can put
// them together again. The split is exact by construction:
//
//   1.40 * dead + 1.60 * live == the factored load the line carried
//
// and a test asserts that to 1e-9, which is what makes the next step safe: the
// day the design reads its cases from here, (3-1) reproduces today's number and
// the other equations are the only thing that changes.
//
// Pure Dart: no Flutter import, so the split runs and is checked on its own.

import '../../input/loads/load_model.dart';
import '../frame/beam_model.dart';
import 'combination_engine.dart';

/// The share of the factored load that is live: 1.60 L / (1.40 D + 1.60 L).
///
/// The same fraction `beam_loads.dart` takes as its live side when it patterns
/// the live load across the spans, so the split here and the patterning there
/// are one number and not two.
double liveFractionOf(LoadModel loads) {
  final double? wu = loads.factoredKnm2;
  final double? live = loads.liveKnm2;
  if (wu == null || live == null || wu <= 0) return 0;
  return (loads.liveFactor * live / wu).clamp(0.0, 1.0);
}

/// A load set multiplied by [s]: the intensity, the point and the couple all
/// scale, because the set is a load and not a sum of effects.
List<BeamLoad> scaleLineLoads(List<BeamLoad> loads, double s) => <BeamLoad>[
  for (final BeamLoad l in loads)
    switch (l.kind) {
      LoadKind.point => BeamLoad.point(l.x1, l.p * s),
      LoadKind.moment => BeamLoad.couple(l.x1, l.m * s),
      LoadKind.distributed => BeamLoad.distributed(
        l.x1,
        l.x2,
        l.w1 * s,
        l.w2 * s,
      ),
    },
];

/// The dead case and the live case of a line, unfactored, from the factored
/// load it carries today.
///
/// The dead part is (1 - lambda) * w / 1.40 and the live part is
/// lambda * w / 1.60, so the two put back together with the clause's own
/// factors are the w the line carried: nothing is added and nothing is lost.
({List<BeamLoad> dead, List<BeamLoad> live}) splitLineLoads(
  List<BeamLoad> factored,
  LoadModel loads,
) {
  final double lambda = liveFractionOf(loads);
  final double deadShare = (1 - lambda) / loads.deadFactor;
  final double liveShare = lambda / loads.liveFactor;
  return (
    dead: scaleLineLoads(factored, deadShare),
    live: scaleLineLoads(factored, liveShare),
  );
}

/// One solved case, as the combination engine takes it.
///
/// Every station is its own effect key - `M@0.00`, `Q@6.00` - because the
/// envelope is per station and a combination that governs one station need not
/// govern the next. The values are the unfactored case's, which is what the
/// clause's factors are then applied to.
LoadCase caseOfSolution({
  required String name,
  required LoadCaseType type,
  required List<double> xs,
  required double Function(double x) momentAt,
  required double Function(double x) shearAt,
  Map<String, double> extra = const <String, double>{},
}) => LoadCase(
  name: name,
  type: type,
  effects: <String, double>{
    for (final double x in xs) 'M@${x.toStringAsFixed(2)}': momentAt(x),
    for (final double x in xs) 'Q@${x.toStringAsFixed(2)}': shearAt(x),
    ...extra,
  },
);
