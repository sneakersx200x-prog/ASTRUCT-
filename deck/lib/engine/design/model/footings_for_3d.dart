// The pads the 3D draws, from the soil numbers the project holds.
//
// modelFor3D carries footings only when a caller hands it some, and nothing
// used to: the screen called it with the default empty list, the model held no
// FootingNode, and the Footings layer drew nothing while its chip said it was
// on. This is the producer that was missing. It reads the six numbers the
// footings screen asks for from the project - the same numbers that screen
// sizes on, because a second set of them here would be a second building - and
// it never stands in a default for one that is absent: the design refuses and
// says which input is missing.
import '../../input/project/geotech_project.dart';
import '../../input/project/seismic_inputs.dart' show SeismicInput;
import '../../input/project/seismic_project.dart';
import '../../input/project/soil_inputs.dart' show foundingDepthOf, soilDensityOf;
import '../../input/project/project.dart';
import '../../input/project/crack_section.dart';
import '../column/column_engine.dart';
import '../column/columns_config_of.dart';
import '../foundation/footing_engine.dart';
import '../../results/lateral_cases.dart';
import '../../results/footing_seismic.dart';
import 'building_model.dart';
import 'model_footings.dart';
import '../../input/project/footings_inputs.dart';
import '../../results/service_ratio_read.dart' show serviceRatioReadOf;

// The module's own name lives beside the keys of its numbers, in input, because
// the reader that computes the service ratio sits in results and would have had
// to import this design file for one string.
export '../../input/project/footings_inputs.dart' show kFootingsModule;

/// What the 3D has to say about the pads: the ones it can draw, the ones the
/// design made that stand nowhere, and why there are none when there are none.
class PadsFor3D {
  const PadsFor3D({
    required this.pads,
    required this.unplaced,
    this.skipped = const <String>[],
    this.refusal,
    this.refusalKey,
    this.refusalArgs = const <String>[],
    this.refusalCount = 0,
    this.notComputed,
  });

  /// The pads with a column to stand under, one per designed footing.
  final List<FootingNode> pads;

  /// Footings the design made whose code names no column in this model, each
  /// with its size and the reason. They are not drawn at a guess.
  final List<UnplacedFooting> unplaced;

  /// The columns the set has no footing under, each with the reason in the
  /// engine's own words. A set with a column here is not a complete set.
  final List<String> skipped;

  /// Why the design did not run: a soil or material input the project has not
  /// entered. Null when it ran.
  final String? refusal;

  /// [refusal] as the dictionary key it is, with the values it names.
  ///
  /// [refusal] is the sentence with the values already in it, and a page that
  /// prints it prints the engine's English on an Arabic screen. A page with a
  /// dictionary prints this key through trf instead; the filled sentence is
  /// for the places that have none, which are the tests and the diagnostics.
  final String? refusalKey;
  final List<String> refusalArgs;

  /// How many reasons the refusal joins. A page prints the first and counts the
  /// rest: six sentences under a picture is not a reason, it is a wall.
  final int refusalCount;

  /// Why there was nothing to design at all, when that is the case.
  final String? notComputed;

  /// True when there is a pad on the picture.
  bool get draws => pads.isNotEmpty;

  /// The sentence the screen shows when the layer has nothing to draw, in the
  /// engine's own words. Null when there is a pad.
  String? get whyNot => refusal ?? notComputed;

  /// The three numbers a report of this layer owes: the pads on the picture,
  /// the columns with no footing under them and why, and the inputs that
  /// stopped the design.
  String get summary {
    final List<String> parts = <String>[
      '${pads.length} pad${pads.length == 1 ? '' : 's'} on the picture',
      if (skipped.isNotEmpty)
        '${skipped.length} column(s) with no footing: ${skipped.first}',
      if (unplaced.isNotEmpty)
        '${unplaced.length} designed footing(s) with no column: '
            '${unplaced.first.reason}',
      if (refusal != null) 'not computed: $refusal',
      if (notComputed != null) notComputed!,
    ];
    return parts.join(' · ');
  }
}

/// The footings config the project states, by name.
///
/// One reader for the screen, the 3D and the plates: every one of them sizes a
/// pad on these eight numbers, and a second copy of this mapping is how two of
/// them come to disagree about the same pad. A number the project does not hold
/// is null, and the design refuses by name rather than sizing on a stand-in -
/// no typical value is filled in here, least of all a zero.
FootingsConfig footingsConfigOf(Project p) => FootingsConfig(
      // The ground's own number: the lowest q_all among the layers at the
      // founding level when the project holds layers, and the one typed
      // pressure when it does not. Two places held this number before, and a
      // footing sized on one while the soil page showed the other is a pad for
      // a site nobody entered.
      qAllow: bearingKpaOf(p).kpa > 0 ? bearingKpaOf(p).kpa : null,
      foundingDepth: foundingDepthOf(p).value,
      // The cover he types on the footings screen is the cover: it is taken
      // over the table there, and the same number is read here.
      coverOverrideMm: p.maybeNumber(kFootingsModule, 'cover'),
      correctedCover: true,
      // جدول (٤-١٣) is read for the project's section, the one field every
      // element reads. Absent, the typed cover stands and the card says the
      // section is not chosen.
      exposureSection: projectExposureSection(p),
      fcu: p.maybeNumber(kFootingsModule, 'fcu'),
      fy: p.maybeNumber(kFootingsModule, 'fy'),
      serviceRatio: serviceRatioReadOf(p).ratio,
      // The two densities are project inputs: no typical value is filled in for
      // them, and a project that has not entered them gets no design rather
      // than a pad weighed on someone else's concrete.
      soilDensity: soilDensityOf(p).value,
      concreteDensity: p.maybeNumber(kFootingsModule, 'concreteDensity'),
      // The equilibrium check's three inputs. Read from the footings module,
      // where a footing input belongs, and from the seismic page only as the
      // fallback a project saved before the move still holds.
      frictionCoefficient: p.maybeNumber(kFootingsModule, 'frictionCoefficient') ??
          _seismicNumber(p, 'friction'),
      requiredSlidingFactor:
          p.maybeNumber(kFootingsModule, 'requiredSlidingFactor') ??
              _seismicNumber(p, 'requiredSlidingFactor'),
      requiredOverturningFactor:
          p.maybeNumber(kFootingsModule, 'requiredOverturningFactor') ??
              _seismicNumber(p, 'requiredOverturningFactor'),
    );

/// A number from the seismic page's own blob, for the fallback above.
double? _seismicNumber(Project p, String key) {
  final SeismicInput? input = decodeSeismicInput(
    p.value<String>(kSeismicModule, kSeismicInputKey),
  );
  if (input == null) return null;
  return switch (key) {
    'friction' => input.frictionCoefficient,
    'requiredSlidingFactor' => input.requiredSlidingFactor,
    'requiredOverturningFactor' => input.requiredOverturningFactor,
    _ => null,
  };
}

/// The pads for this model, or none with the reason.
PadsFor3D footingsFor3D(BuildingModel model, Project? p) {
  if (p == null) {
    return const PadsFor3D(
      pads: <FootingNode>[],
      unplaced: <UnplacedFooting>[],
      notComputed: 'no project is open',
    );
  }
  final FootingsConfig config = footingsConfigOf(p);

  // The config the columns screen designs with, handed over whole: the ends,
  // the cover, the storey heights and the deepest beam all reach the column's
  // size, and a pad drawn on a config without them stands under a column
  // nobody designed. Without the ends at all the design inside has no base
  // numbers to take and every column comes back with no footing.
  // The building's grades, and the footings module's own when the building
  // states none: the footings page asks for f_cu and f_y itself, and a pad
  // designed on a grade the page shows as entered is a pad on that grade.
  final ({double? fcu, double? fy}) grades = gradesOf(model: model, project: p);
  final ColumnsConfig columnsConfig = footingsColumnsConfigOf(
    model: model,
    project: p,
    fcu: grades.fcu ?? config.fcu,
    fy: grades.fy ?? config.fy,
  );
  // The project's own seismic run goes with it, the same one the footings
  // screen and the concrete board pass. Without it a pad drawn in the 3D was
  // sized on gravity while the pad on the sheet beside it took 0.90 D -/+ E,
  // and the engineer saw two pads for one column with nothing to say which was
  // designed.
  final FootingsDesign design = footingsForModel(
    model,
    config: config,
    columnsConfig: columnsConfig,
    seismic: footingSeismicOf(p),
    lateralCases: lateralCasesOf(p, model: model).cases,
  );
  // Filled, not the bare key: this string is printed under the picture, where
  // there is no dictionary to fill its slots.
  final String? refusal = design.refusalSaid;
  if (refusal != null) {
    return PadsFor3D(
      pads: const <FootingNode>[],
      unplaced: const <UnplacedFooting>[],
      refusal: refusal,
      refusalKey: design.refusalKeys.isEmpty ? null : design.refusalKeys.first,
      refusalArgs: design.refusalArgs,
      refusalCount: design.refusalKeys.length,
    );
  }

  final FootingsOnModel on = footingsOnModel(model, design);
  return PadsFor3D(
    pads: on.pads,
    unplaced: on.unplaced,
    skipped: <String>[
      for (final FootingSkipped s in design.skipped)
        s.reasons.map((FootingReason r) => r.en).join('; '),
    ],
    // The refusal before the skip, always: a skip says what did not happen,
    // the refusal says why, and the reader needs why. The skip is the fallback
    // for a design that refused nothing and still made no pad.
    refusalKey: design.refusalKeys.isEmpty ? null : design.refusalKeys.first,
    refusalArgs: design.refusalArgs,
    refusalCount: design.refusalKeys.length,
    notComputed: on.pads.isEmpty
        ? (design.refusalSaid ??
            (design.skipped.isEmpty
                ? 'the design made no pad'
                : 'no column design: '
                    '${design.skipped.first.reasons.map((FootingReason r) => r.en).join('; ')}'))
        : null,
  );
}
