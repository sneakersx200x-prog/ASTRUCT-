// The project's seismic run, as the lateral cases a frame and a footing take.
//
// The seismic page computes each storey's share of the base shear (eq 8-18
// p.138), the overturning moment its force makes about the base, and its
// torsional moment from the accidental eccentricity (8-15 and 8-19). All of
// that is printed on the page and none of it reached a design: no code in the
// app built a LateralCase, so the columns were designed on gravity and the
// footings carried no horizontal load at all, in any path.
//
// This file converts - it does not calculate. A second V_b here would be a
// second answer to one question, and the page and the footing would print
// different buildings. Every number below is read off the run's own
// designForces, which already carry the P-Delta amplification of 8-8-2-2.
//
// Both horizontal directions are taken at the full base shear. The code asks
// the earthquake to be considered along any horizontal direction, so the
// building is designed for the whole V_b in x and the whole V_b in y; a
// half in each would be a design for an earthquake that only pushes
// diagonally.

import '../design/misc/frame3_for_model.dart';
import '../design/seismic/seismic_engine.dart';
import '../input/project/project.dart';
import 'seismic_base_shear.dart';

/// The lateral cases this project's run produces, or the reason it has none.
///
/// A reason is always present when there are no cases, and it is the run's own
/// words where the run refused. An empty list with no reason is the shape that
/// makes a check look like a pass.
class LateralCases {
  const LateralCases({
    required this.cases,
    this.reason,
    this.torsionReason,
    this.baseShearKN,
    this.baseOverturningKNm,
  });

  /// `seismic X` and `seismic Y`, each at the full base shear. Empty when the
  /// project has no usable run.
  final List<LateralCase> cases;

  /// Why there are no cases. Null when there are.
  final String? reason;

  /// Why the torsional moment is not in the cases, when it is not. Torsion is
  /// e_ai · F_i with e_ai = 0.05 L, so a building whose plan length was never
  /// entered has no torsional moment - and that is not zero torsion: zero is a
  /// symmetric building, and an unentered dimension is an unknown one.
  final String? torsionReason;

  bool get isEmpty => cases.isEmpty;

  /// The base shear the cases carry, kN: the sum of the storey forces, which is
  /// the run's own design base shear after the P-Delta amplification. Null when
  /// there are no cases.
  final double? baseShearKN;

  /// The overturning moment at the base, kNm: sum F_i · z_i, the same sum the
  /// seismic page prints. Null when there are no cases.
  final double? baseOverturningKNm;

  /// The number of storeys the cases describe.
  int? get storeyCount =>
      cases.isEmpty ? null : cases.first.storeyForcesKN.length;
}

/// The lateral cases for this project, from its own seismic run.
///
/// [project] is nullable because the callers hold a nullable project: a screen
/// with no project open is not an error, and it gets a reason like every other
/// empty case.
LateralCases lateralCasesOf(Project? project) {
  if (project == null) {
    return const LateralCases(
      cases: <LateralCase>[],
      reason: 'no project is open',
    );
  }
  final SeismicReport? report = seismicReportOf(project);
  if (report == null) {
    return const LateralCases(
      cases: <LateralCase>[],
      reason: 'the seismic page has no input for this project',
    );
  }
  final SeismicValues? values = report.values;
  if (values == null) {
    final String why = report.gates.isEmpty
        ? 'the seismic run produced no numbers'
        : 'the seismic run stopped: ${report.gates.first.message}';
    return LateralCases(cases: const <LateralCase>[], reason: why);
  }
  final List<SeismicStoreyForce> forces = values.designForces;
  if (forces.isEmpty) {
    return const LateralCases(
      cases: <LateralCase>[],
      reason: 'the seismic run has no storey forces',
    );
  }

  // The torsion each storey carries, when every storey has one. One storey
  // without it means the plan dimension is not entered, and a list padded with
  // zeros would read as a symmetric building.
  final bool torsionKnown = forces.every((SeismicStoreyForce f) => f.torsionKNm != null);
  final List<double> torsion = torsionKnown
      ? <double>[for (final SeismicStoreyForce f in forces) f.torsionKNm!]
      : const <double>[];

  // cl 8-7-3-2-4 puts the accidental eccentricity on both sides of the centre:
  // the push that turns the floor one way and the push that turns it the other.
  // A single sign designs every column on the same side of the twist, and the
  // columns the sign leaves out are the ones the other sign loads.
  LateralCase build(String axis, {bool mirrored = false}) => LateralCase(
    name: mirrored ? 'seismic $axis (e negative)' : 'seismic $axis',
    axis: axis,
    storeyForcesKN: <double>[
      for (final SeismicStoreyForce f in forces) f.forceKN,
    ],
    storeyTorsionKNm: mirrored
        ? <double>[for (final double t in torsion) -t]
        : torsion,
  );

  return LateralCases(
    cases: <LateralCase>[
      build('x'),
      if (torsion.isNotEmpty) build('x', mirrored: true),
      build('y'),
      if (torsion.isNotEmpty) build('y', mirrored: true),
    ],
    baseShearKN: forces.fold<double>(
      0,
      (double a, SeismicStoreyForce f) => a + f.forceKN,
    ),
    baseOverturningKNm: forces.fold<double>(
      0,
      (double a, SeismicStoreyForce f) => a + f.overturningKNm,
    ),
    torsionReason: torsionKnown
        ? null
        : 'the building plan length is not entered, so e_ai = 0.05 L and the '
              'torsional moment are not computed - not zero torsion',
  );
}
