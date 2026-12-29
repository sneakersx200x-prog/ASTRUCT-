// The project's own load combinations, from the clause and from the chain.
//
// `combination_engine.dart` is the clause: the equations, the factors, the
// envelope and the gates, written to take any producer's cases. This file is
// the one producer the loads page has - the areal chain - and it is here rather
// than in the screen because a screen that combined loads would be a second
// place the same equation is applied.
//
// The two cases are the chain's own numbers: D is the floor's dead load and L
// its live load, both kN/m2. Everything else the clause can combine - wind,
// earthquake, soil, temperature, dynamic - has no case in this project, and a
// combination that names a case nobody produced is not a zero: it is named with
// the type it is missing and printed as not produced.
//
// Pure Dart: no Flutter import, so it runs and is tested on its own.
import '../../input/project/seismic_inputs.dart';
import '../seismic/seismic_engine.dart' show SeismicActions;
import 'combination_engine.dart';
import 'loads_engine.dart';

/// One equation of the clause, as this project stands against it.
class LoadsCombinationRow {
  const LoadsCombinationRow({
    required this.id,
    required this.equation,
    required this.ultimate,
    this.value,
    this.missing = const <LoadCaseType>[],
    this.conditionNotMet = false,
    this.floorGoverns = false,
    this.isFloor = false,
  });

  /// The equation's number as the print gives it: 3-1, 3-13-a.
  final String id;

  /// The equation with its factors, built from the engine's own numbers -
  /// `U = 1.40 D + 1.60 L`. A formula, not a sentence: the screen prints it
  /// through `trKey`, never through `tr`.
  final String equation;

  final bool ultimate;

  /// The value in kN/m2, or null when the combination was not produced.
  final double? value;

  /// The case types this project has no case for. Non-empty means the
  /// combination cannot be produced, and the names are printed.
  final List<LoadCaseType> missing;

  /// True for (3-2), whose own condition - live at most three quarters of dead
  /// - this project does not meet.
  final bool conditionNotMet;

  /// True when the (3-1) floor raised this combination's own value.
  final bool floorGoverns;

  /// True for (3-11), which is a floor on (3-10) and not a combination.
  final bool isFloor;

  bool get produced => value != null;
}

/// What the clause gives this project, in the order the clause prints it.
class LoadsCombinationReport {
  const LoadsCombinationReport({
    required this.rows,
    required this.clause,
    required this.page,
    this.governingValue,
    this.governingCombination,
    this.smallestValue,
    this.smallestCombination,
    this.alpha,
    this.liveAboveThreeQuartersOfDead = false,
  });

  final List<LoadsCombinationRow> rows;

  /// The clause the equations come from, and the pages it is printed on.
  final String clause;
  final String page;

  /// The largest ultimate value and the equation that produced it.
  final double? governingValue;
  final String? governingCombination;

  /// The smallest ultimate value and its equation - uplift and the 0.90 D
  /// alternatives live at this end, and a design on the maximum alone misses
  /// them.
  final double? smallestValue;
  final String? smallestCombination;

  /// α, the live-load factor of (3-5), when the project states its building
  /// use. Null means the seismic equations are not listed.
  final double? alpha;

  final bool liveAboveThreeQuartersOfDead;
}

/// The effect key the areal chain produces, kN/m2.
///
/// Declared here rather than in the core vocabulary because it is not a member
/// effect: it is the load on a square metre of floor, and the footing and slab
/// engines read the same number.
const String kArealLoadEffect = 'loads.q';

/// The equation with its factors, from the engine's own map.
String _equationOf(DesignCombination c) {
  final List<String> terms = <String>[];
  c.factors.forEach((LoadCaseType type, double factor) {
    terms.add('${factor.toStringAsFixed(2)} ${type.symbol}');
  });
  return '${c.ultimate ? 'U' : 'W'} = ${terms.join(' + ')}';
}

/// Run the clause on this project's two cases.
LoadsCombinationReport loadsCombinationsOf({
  required LoadsResult chain,
  BuildingUse? use,
}) {
  final double dead = chain.deadFloor;
  final double live = chain.liveFloor;
  final List<LoadCase> cases = <LoadCase>[
    LoadCase(
      name: 'D',
      type: LoadCaseType.dead,
      effects: <String, double>{kArealLoadEffect: dead},
    ),
    LoadCase(
      name: 'L',
      type: LoadCaseType.live,
      effects: <String, double>{kArealLoadEffect: live},
    ),
  ];
  final CombinationReport run = runCombinations(
    cases: cases,
    use: use,
    // The two totals the (3-2) condition is tested on. The condition is a
    // ratio, so the areal loads carry it as well as a storey total would.
    deadTotalKN: dead,
    liveTotalKN: live,
  );

  final double? alpha = use == null ? null : SeismicActions.alphaFactor(use);
  final List<DesignCombination> rules = <DesignCombination>[
    ...LoadCombinations.ultimate(alpha: alpha),
    ...LoadCombinations.service(alpha: alpha),
  ];
  final Set<LoadCaseType> have = <LoadCaseType>{
    LoadCaseType.dead,
    LoadCaseType.live,
  };
  final bool liveAbove = dead > 0 && live > 0.75 * dead;

  final List<LoadsCombinationRow> rows = <LoadsCombinationRow>[];
  for (final DesignCombination rule in rules) {
    final List<LoadCaseType> missing = rule.types.difference(have).toList();
    CombinationResult? produced;
    for (final CombinationResult r in run.results) {
      if (r.combination.id == rule.id) {
        produced = r;
        break;
      }
    }
    rows.add(
      LoadsCombinationRow(
        id: rule.id,
        equation: _equationOf(rule),
        ultimate: rule.ultimate,
        value: produced?.values[kArealLoadEffect],
        missing: missing,
        // (3-2) is the one rule with a condition of its own: it is listed, it
        // was not produced, and the reason is not a missing case.
        conditionNotMet: rule.needsLiveBelowThreeQuartersOfDead &&
            missing.isEmpty &&
            liveAbove,
        floorGoverns: produced?.floorGoverns ?? false,
        isFloor: rule.isFloor,
      ),
    );
  }

  final CombinationValue? top = run.envelopeMax[kArealLoadEffect];
  final CombinationValue? bottom = run.envelopeMin[kArealLoadEffect];
  return LoadsCombinationReport(
    rows: rows,
    clause: LoadCombinations.clause,
    page: LoadCombinations.page,
    governingValue: top?.value,
    governingCombination: top?.combinationId,
    smallestValue: bottom?.value,
    smallestCombination: bottom?.combinationId,
    alpha: alpha,
    liveAboveThreeQuartersOfDead: liveAbove,
  );
}
