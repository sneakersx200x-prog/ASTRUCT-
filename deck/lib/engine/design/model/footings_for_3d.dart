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
import '../../input/project/project.dart';
import '../column/effective_length.dart';
import '../foundation/footing_engine.dart';
import 'building_model.dart';
import 'model_footings.dart';

/// The project module the soil and the material numbers live in.
const String kFootingsModule = 'footings';

/// What the 3D has to say about the pads: the ones it can draw, the ones the
/// design made that stand nowhere, and why there are none when there are none.
class PadsFor3D {
  const PadsFor3D({
    required this.pads,
    required this.unplaced,
    this.skipped = const <String>[],
    this.refusal,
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

/// The pads for this model, or none with the reason.
PadsFor3D footingsFor3D(BuildingModel model, Project? p) {
  if (p == null) {
    return const PadsFor3D(
      pads: <FootingNode>[],
      unplaced: <UnplacedFooting>[],
      notComputed: 'no project is open',
    );
  }
  final FootingsConfig config = FootingsConfig(
    qAllow: p.maybeNumber(kFootingsModule, 'qAllow'),
    foundingDepth: p.maybeNumber(kFootingsModule, 'foundingDepth'),
    // The cover he types on the footings screen is the cover: it is taken over
    // the table there, and the same number is read here.
    coverOverrideMm: p.maybeNumber(kFootingsModule, 'cover'),
    correctedCover: true,
    fcu: p.maybeNumber(kFootingsModule, 'fcu'),
    fy: p.maybeNumber(kFootingsModule, 'fy'),
    serviceRatio: p.maybeNumber(kFootingsModule, 'serviceRatio'),
  );

  // The ends the column design reads, so the 3D stands on the same pads the
  // footings screen prints. Without them the design inside here has no base
  // numbers to take and every column comes back with no footing.
  final ColumnEndCase? endCase = columnEndCaseOf(p);
  final FootingsDesign design = footingsForModel(
    model,
    config: config,
    topEndCase: endCase,
    bottomEndCase: endCase,
  );
  final String? refusal = design.refusal;
  if (refusal != null) {
    return PadsFor3D(
      pads: const <FootingNode>[],
      unplaced: const <UnplacedFooting>[],
      refusal: refusal,
    );
  }

  final FootingsOnModel on = footingsOnModel(model, design);
  return PadsFor3D(
    pads: on.pads,
    unplaced: on.unplaced,
    skipped: <String>[for (final FootingSkipped s in design.skipped) s.reason],
    notComputed: on.pads.isEmpty
        ? (design.skipped.isEmpty
            ? 'the design made no pad'
            : 'no column design: ${design.skipped.first.reason}')
        : null,
  );
}
