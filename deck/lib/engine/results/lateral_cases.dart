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
import '../design/model/building_model.dart';
import '../design/wind/wind_engine.dart';
import '../design/seismic/seismic_engine.dart';
import '../../l10n/l10n.dart';
import '../input/project/project.dart';
import 'seismic_base_shear.dart';
import 'wind_base.dart';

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
    this.notes = const <String, String>{},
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

  /// Why a case the code asks for is not in [cases] - or, when it is in, what
  /// the reader has to know about the way it was taken - keyed by the case's
  /// name: `wind`, `seismic`.
  ///
  /// A case that is missing with nothing said is the shape that makes a check
  /// look like a pass: a building with no wind case and no sentence beside it
  /// reads as a building the wind does not reach, and the design goes ahead.
  final Map<String, String> notes;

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
LateralCases lateralCasesOf(Project? project, {BuildingModel? model}) {
  final List<LateralCase> cases = <LateralCase>[];
  String? reason;
  String? torsionReason;
  double? baseShearKN;
  double? baseOverturningKNm;

  if (project == null) {
    reason = tr('no project is open');
  } else {
    final SeismicReport? report = seismicReportOf(project);
    final SeismicValues? values = report?.values;
    if (report == null) {
      reason = tr('the seismic page has no input for this project');
    } else if (values == null) {
      // The run's own words: a gate carries the message the caller passed and
      // the line the clause prints, and a gate that stopped the run without a
      // caller message has only the second. Printing the first alone gave
      // 'the seismic run stopped: ' - a stop with nothing behind it, which is
      // the shape this reason exists to prevent.
      final SeismicGate? stop = report.gates.isEmpty ? null : report.gates.first;
      // The reason is read out on the dashboard, so it is a sentence the
      // engineer reads and not a field: it goes through the dictionary like
      // every other sentence. The composed one is a template with its slots,
      // because a reason built by string interpolation is a key nobody can
      // look up.
      reason = stop == null
          ? tr('the seismic run produced no numbers')
          : trf('the seismic run stopped at {0} {1}: {2}', <String>[
              stop.clause,
              stop.page,
              stop.message.isNotEmpty ? stop.message : stop.printed,
            ]);
    } else if (values.designForces.isEmpty) {
      reason = tr('the seismic run has no storey forces');
    } else {
      final List<SeismicStoreyForce> forces = values.designForces;
      // The torsion each storey carries, when every storey has one. One storey
      // without it means the plan dimension is not entered, and a list padded
      // with zeros would read as a symmetric building.
      // One torsion per direction: the eccentricity of a force in X is read
      // off the width and the one for Y off the length, 8-7-2 (8-15) p.135.
      final bool torsionXKnown =
          forces.every((SeismicStoreyForce f) => f.torsionXKNm != null);
      final bool torsionYKnown =
          forces.every((SeismicStoreyForce f) => f.torsionYKNm != null);
      final List<double> torsionX = torsionXKnown
          ? <double>[for (final SeismicStoreyForce f in forces) f.torsionXKNm!]
          : const <double>[];
      final List<double> torsionY = torsionYKnown
          ? <double>[for (final SeismicStoreyForce f in forces) f.torsionYKNm!]
          : const <double>[];
      LateralCase build(String axis) => LateralCase(
        name: 'seismic $axis',
        axis: axis,
        storeyForcesKN: <double>[
          for (final SeismicStoreyForce f in forces) f.forceKN,
        ],
        storeyTorsionKNm: axis == 'x' ? torsionX : torsionY,
      );
      cases.add(build('x'));
      cases.add(build('y'));
      baseShearKN = forces.fold<double>(
        0,
        (double a, SeismicStoreyForce f) => a + f.forceKN,
      );
      baseOverturningKNm = forces.fold<double>(
        0,
        (double a, SeismicStoreyForce f) => a + f.momentAboutBaseKNm,
      );
      torsionReason = torsionXKnown && torsionYKnown
          ? null
          : 'the building plan dimensions are not both entered, so e_ai = 0.05 '
                'L_i (8-7-2 eq 8-15 p.135) and the torsional moment are not '
                'computed - not zero torsion';
    }
  }

  // The wind, as its own case and never added to the earthquake's: 203
  // 3-2-1-1 item 4 keeps the two apart and the envelope takes the larger. A
  // page that summed them would design for a storm and an earthquake at once.
  final WindRun wind = windRunOf(project);
  final WindPath? windPath = wind.path;
  final String? windAxis = windAxisOf(model, wind.page?.inputs.direction);
  final Map<String, String> notes = <String, String>{};
  if (wind.page == null) {
    notes['wind'] = tr('the wind page has no input for this project, so no '
        'wind case is taken: the building is designed without one');
  } else if (wind.result.blocking.isNotEmpty) {
    final WindRefusal r = wind.result.blocking.first;
    notes['wind'] = trf('the wind run stopped at {0} {1}: {2}', <String>[
      r.clause.isEmpty ? r.what : r.clause,
      r.page,
      r.why,
    ]);
  } else if (windPath != null && windPath.storeyForcesKN.isNotEmpty && windAxis != null) {
    // The wind is applied to both directions, at the pressure computed once.
    // A case in one direction only is not a smaller load: it is the frames of
    // the other direction with no lateral load at all, designed and never
    // checked. The wind page states the face it strikes, and that face sets the
    // pressure; which frames the pressure then pushes on is the plan's
    // question, and the plan has two directions.
    for (final String axis in <String>['x', 'y']) {
      cases.add(
        LateralCase(
          name: 'wind $axis',
          axis: axis,
          storeyForcesKN: windPath.storeyForcesKN,
        ),
      );
    }
    // The seismic base shear stays the seismic base shear: it is what the
    // seismic page prints, and the wind is a second case beside it.
    if (_planIsSquare(model)) {
      notes['wind'] = tr('the plan is square: the two directions are the same '
          'face, so the same pressure is applied along both - the faces are '
          'equal, the frames are not');
    }
  } else {
    notes['wind'] = tr('the wind run produced no storey forces, so no wind '
        'case is taken');
  }

  return LateralCases(
    cases: cases,
    reason: cases.isEmpty ? reason : null,
    notes: notes,
    torsionReason: torsionReason,
    baseShearKN: baseShearKN,
    baseOverturningKNm: baseOverturningKNm,
  );
}

/// The axis the wind pushes along, from the plan the model holds.
///
/// The wind page states which face the wind strikes, and a face is long or
/// short: wind on the long face pushes along the short plan dimension. The
/// model is the only place the plan's orientation is known, so a project whose
/// model has no spans gets no axis and no wind case - a force pushed along a
/// guessed axis is a column designed for the wrong direction. A square plan has
/// no long face, and the question has no answer either.
/// Whether the plan's two dimensions are the same, which is what makes the two
/// wind directions one face.
bool _planIsSquare(BuildingModel? model) {
  if (model == null || model.xSpans.isEmpty || model.ySpans.isEmpty) return false;
  final double x = model.xSpans.fold<double>(0, (double a, double b) => a + b);
  final double y = model.ySpans.fold<double>(0, (double a, double b) => a + b);
  return x > 0 && y > 0 && (x - y).abs() < 1e-9;
}

String? windAxisOf(BuildingModel? model, WindDirection? direction) {
  if (model == null || direction == null) return null;
  if (model.xSpans.isEmpty || model.ySpans.isEmpty) return null;
  final double x = model.xSpans.fold<double>(0, (double a, double b) => a + b);
  final double y = model.ySpans.fold<double>(0, (double a, double b) => a + b);
  if (x <= 0 || y <= 0) return null;
  // A square plan has the same face in both directions, so one case stands for
  // both: the wind still pushes on a square building, and the equality means
  // one direction is enough to describe it - not that there is no load. This
  // returned null, and a square building was designed with no wind at all.
  if ((x - y).abs() < 1e-9) return 'x';
  final bool xIsLong = x > y;
  return direction == WindDirection.onLongFace
      ? (xIsLong ? 'y' : 'x')
      : (xIsLong ? 'x' : 'y');
}
