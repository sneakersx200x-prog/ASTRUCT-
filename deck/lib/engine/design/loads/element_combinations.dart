// One element's governing combination, over the full ultimate set.
//
// The gravity-only design load answers "what is the worst the floors do". It
// does not answer "what is the worst the building does", because a wind case is
// not a floor load and never enters a gravity combination. The clause prints
// them together on p.3-4, items ١ and ٢ of 3-2-1-1, and the design combination
// that governs a member is the largest of the whole ultimate set, wind included
// wherever the project has a wind case.
//
// This file does not evaluate any equation. It hands the element's own effects
// to `runCombinations`, which is the one place the clause's equations live, and
// returns the combination that produced the largest value with its equation
// number, so a row can print the number and the equation together.
//
// The effects are the member's, at 1.00 per case: a design combination applies
// its own factors, and applying them twice is how a service number gets
// designed as if it were ultimate.
import 'combination_engine.dart';
import '../seismic/seismic_engine.dart' show BuildingUse;
import '../../input/project/case_contract.dart';

/// One effect key: the member's bending moment, kN.m.
const String kElementMomentEffect = 'M';

/// The largest value over the ultimate set, with the equation that gave it.
class GoverningCombination {
  const GoverningCombination({
    required this.value,
    required this.combinationId,
    required this.equation,
    required this.caseNames,
    required this.lateralIncluded,
  });

  /// The design value, in the effect's own unit.
  final double value;

  /// The equation that produced it: 3-1, 3-4, 3-8.
  final String combinationId;

  /// The equation as the print gives it, so a row can show both.
  final String equation;

  /// Which case of each type this combination used.
  final Map<LoadCaseType, String> caseNames;

  /// Whether a lateral case entered the combination that governed. A design
  /// that was decided by wind has to say so.
  final bool lateralIncluded;
}

/// The governing design combination for one element, or null when the element
/// carries no dead or no live effect - a combination of a case that is missing
/// is a design on half an element.
///
/// [wind] is null when the project has no wind case, which is not the same as
/// zero wind: zero would say the wind was computed and came to nothing.
GoverningCombination? governingElementCombination({
  required double? dead,
  required double? live,
  double? wind,
  BuildingUse? use,
}) {
  if (dead == null || live == null) return null;
  final List<LoadCase> cases = <LoadCase>[
    LoadCase(
      name: 'D',
      type: LoadCaseType.dead,
      effects: <String, double>{kElementMomentEffect: dead},
    ),
    LoadCase(
      name: 'L',
      type: LoadCaseType.live,
      effects: <String, double>{kElementMomentEffect: live},
    ),
    if (wind != null)
      LoadCase(
        name: 'W',
        type: LoadCaseType.wind,
        effects: <String, double>{kElementMomentEffect: wind},
      ),
  ];
  final CombinationReport run = runCombinations(
    cases: cases,
    use: use,
    // The (3-2) condition is a ratio of the dead to the live, and this element's
    // two effects carry it as well as a storey total would.
    deadTotalKN: dead,
    liveTotalKN: live,
    // The service combinations are not a design: a design value is the largest
    // of the ultimate set, and a service row that governed would be a service
    // moment designed as ultimate.
    includeServiceability: false,
  );
  double? best;
  CombinationResult? bestAt;
  for (final CombinationResult r in run.results) {
    // An equation that is printed and out of force is not a design equation:
    // (3-2) 1.50 (D + L) is on the page and the team has not taken it, and a
    // design that silently moved onto it would be a design decision nobody
    // made. It stays in the list; it does not govern this number.
    if (!r.combination.inForce) continue;
    final double? v = r.values[kElementMomentEffect];
    if (v == null) continue;
    if (best == null || v.abs() > best.abs()) {
      best = v;
      bestAt = r;
    }
  }
  if (best == null || bestAt == null) return null;
  final DesignCombination c = bestAt.combination;
  return GoverningCombination(
    value: best,
    combinationId: c.id,
    equation: c.equation ?? c.label,
    caseNames: bestAt.cases,
    // Read off the equation itself: whether it names a lateral case. The
    // result's case map lists every case the run was given, so a combination
    // that does not name the wind still carried it in that map.
    lateralIncluded:
        c.types.contains(LoadCaseType.wind) ||
        c.types.contains(LoadCaseType.seismic),
  );
}
