// The lateral cases a project can actually produce, and the ones it cannot.
//
// The space frame takes a LateralCase: a name, an axis and a force at every
// storey. The seismic module produces exactly that (SeismicValues.forces), and
// the wind module produces it per direction (windStoreyForcesKN). This file is
// the join, and it is pure: it takes the decoded input, not the screen, so a
// test can drive it without a widget.
//
// What it never does is invent a force. An input that is missing, or an engine
// that refused, comes back as a named gap - and a gap is what keeps the column
// design from being sized on gravity while the project says seismic.

import 'frame3_for_model.dart';
import 'seismic_engine.dart';
import 'wind_case.dart';
import 'wind_engine.dart';
import 'wind_project.dart';

/// The seismic cases for a project, or the reason there are none.
///
/// Seismic acts along either axis, so a building gets two cases from one set of
/// storey forces: a column that is checked in one direction only is a column
/// whose weak axis nobody looked at.
({List<LateralCase> cases, String? missing}) seismicLateralCases(
  SeismicInput? input,
) {
  if (input == null) {
    return (
      cases: const [],
      missing:
          'the seismic page has no input saved for this project, so the '
          'seismic case has not been computed',
    );
  }
  final report = SeismicActions.run(input);
  if (report.refused) {
    final why = [
      for (final g in report.gates)
        if (g.message.isNotEmpty) g.message,
    ].join(' ');
    return (
      cases: const [],
      missing: why.isEmpty
          ? 'the seismic case was refused by the module'
          : 'the seismic case was refused: $why',
    );
  }
  final storeys = report.values?.forces ?? const <SeismicStoreyForce>[];
  final forces = [for (final s in storeys) s.forceKN];
  if (forces.isEmpty) {
    return (
      cases: const [],
      missing: 'the seismic module computed no storey forces',
    );
  }
  return (
    cases: [
      LateralCase(name: 'seismic, along X', axis: 'x', storeyForcesKN: forces),
      LateralCase(name: 'seismic, along Y', axis: 'y', storeyForcesKN: forces),
    ],
    missing: null,
  );
}

/// The wind cases for a project, or the reason there are none.
///
/// Wind acts along either axis, so a building gets two cases from one wind
/// input, the same way seismic does. The bands come from the building's own
/// geometry ([storeyBandsFor]): the storey heights, and the plan's two
/// dimensions, which swap between the axes - a push along X sees the Y
/// dimension as its width.
///
/// The refusal is the module's own reason, never a new sentence: a wind page
/// that has not finished has no storey forces, and the reason it gave is the
/// reason the frame will print.
({List<LateralCase> cases, String? missing}) windLateralCases({
  required WindPage? page,
  required List<double> storeyHeightsM,
  required double widthAcrossWindM,
  required double depthAlongWindM,
}) {
  if (page == null) {
    return (
      cases: const [],
      missing:
          'the wind page has no input saved for this project, so the wind case '
          'has not been computed',
    );
  }
  final inputs = page.inputs;
  final exposure = inputs.exposure;
  if (exposure == null) {
    return (
      cases: const [],
      missing: 'the wind page has no exposure for this project, so the wind '
          'case has not been computed',
    );
  }
  final result = windFor(inputs);
  if (result.path == null) {
    final why = [
      for (final r in result.refusals) r.what,
    ].join(' ');
    return (
      cases: const [],
      missing: why.isEmpty
          ? 'the wind case was refused by the module'
          : 'the wind case was refused: $why',
    );
  }
  final out = <LateralCase>[];
  for (final axis in const ['x', 'y']) {
    final bands = storeyBandsFor(
      storeyHeightsM: storeyHeightsM,
      widthAcrossWindM: axis == 'x' ? widthAcrossWindM : depthAlongWindM,
      depthAlongWindM: axis == 'x' ? depthAlongWindM : widthAcrossWindM,
    );
    if (bands.isEmpty) continue;
    final f = windStoreyForcesKN(
      result: result,
      exposure: exposure,
      bands: bands,
      axis: axis,
    );
    if (f.refusal != null || f.forcesKN.isEmpty) {
      return (
        cases: const [],
        missing: f.refusal ?? 'the wind module computed no storey forces',
      );
    }
    out.add(
      LateralCase(name: 'wind, along ${axis.toUpperCase()}',
          axis: axis, storeyForcesKN: f.forcesKN),
    );
  }
  return (cases: out, missing: null);
}
