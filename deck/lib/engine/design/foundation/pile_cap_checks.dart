// A cap row as a Check: the engine's numbers, the spec's identity.
//
// The cap engine has emitted its rows since the port - a demand, a capacity and
// the word they earn - but a row with no clause and no page is a number the
// engineer has to take on trust, and a row with no id is a row nothing can
// follow. The two halves are kept apart on purpose: the engine owns the
// arithmetic and the verdict it earns, the verification spec owns the id, the
// two names, the clause, the printed page and the line that says what would
// compute the row. This is the seam, so neither side has to know the other's
// shape.
import '../../results/check.dart';
import '../../results/source_ref.dart';
import 'pile_cap_engine.dart';

/// The state a cap row earns, in the seven words every screen reads.
///
/// The cap's own five are a subset: it has no silent and no not-checked,
/// because a row it does not compute it says so about. The mapping is
/// total, so a fifth state added to [CapVerdict] fails to compile here rather
/// than falling through to a pass.
CheckVerdict checkVerdictOfCap(CapVerdict verdict) => switch (verdict) {
  CapVerdict.withinLimit => CheckVerdict.pass,
  CapVerdict.overLimit => CheckVerdict.fail,
  CapVerdict.notComputed => CheckVerdict.notComputed,
  CapVerdict.notApplicable => CheckVerdict.notApplicable,
  // The printed edition says nothing about this case: the app is not the one
  // that is short here, and the seven-word vocabulary already has the word.
  CapVerdict.notCovered => CheckVerdict.silent,
  CapVerdict.review => CheckVerdict.review,
};

/// One cap row, with the identity and the citation the spec gives it.
///
/// [id] and [elementId] are keys and are not printed; [nameEn], [nameAr],
/// [source] and [fillInEn] are what the row shows and where a reader can find
/// the clause.
Check checkOfCapRow(
  CapCheck row, {
  required String id,
  required String elementId,
  required String nameKey,
  required SourceRef source,
  String fillInEn = '',
  String fillInAr = '',
}) => Check(
  id: id,
  elementId: elementId,
  nameKey: nameKey,
  verdict: checkVerdictOfCap(row.verdict),
  source: source,
  value: row.demand,
  limit: row.capacity,
  provided: row.capacity,
  requirement: row.demand,
  unit: row.unit,
  noteEn: row.note ?? '',
  evidence: CheckEvidence.calculation,
  fillInEn: fillInEn,
  fillInAr: fillInAr,
);
