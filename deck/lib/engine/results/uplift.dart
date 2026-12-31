// The uplift state, in one place, for the two elements it can happen to.
//
// A pad lifts off when the column pulls up harder than the concrete in the pad
// and the soil on top of it weigh. A column in tension is a column whose
// section was designed for compression and is being asked the other way.
//
// Neither number is in this project yet: nothing computes the smallest axial a
// column puts on its base, so both rows come out NOT COMPUTED and say so in
// words. That is the point of the row. A footing printed as designed while
// nobody asked whether it lifts off reads as a footing that stays down, and a
// silence is not a pass.
//
// Null is "not verified", never "no uplift": a zero would compare as a number.
// The design does not read either row - the pad is still sized on its design
// axial - so a null here moves no size.
import '../../l10n/l10n.dart';
import 'check.dart';
import 'source_ref.dart';

/// What the footing row says when no minimum axial reached the footing.
const String kUpliftFootingNotVerified =
    'uplift is not verified: nothing computes the smallest axial the column '
    'puts on this footing';

/// What the column row says: the design assumes compression, and no
/// combination puts the column in tension to check it against.
const String kUpliftColumnNotVerified =
    'uplift is not verified: no combination puts the column in tension, and '
    'its design assumes it is in compression';

const String kUpliftNoLift =
    'the column pushes down {0} kN at its smallest, so the pad does not lift';
const String kUpliftInside =
    'the tension is {0} kN and what holds the pad down is {1} kN';
const String kUpliftOver =
    'the tension {0} kN is more than the {1} kN holding the pad down';

/// The clause this row would stand on, if there were one. There is not: the
/// code states no uplift rule that this engine has read off the print, so the
/// row says it is a method and names what it waits for.
const String kUpliftSource =
    'the smallest axial the column puts on its base: nothing in this project '
    'computes it';

/// A footing's uplift row.
///
/// [resistanceKN] is the pad's own concrete plus the soil on it - the number a
/// tension is held against. [puMinKN] is the column's smallest axial, positive
/// downwards, so a negative value is the column pulling up.
Check footingUpliftCheck({
  required String elementId,
  required double? puMinKN,
  required double resistanceKN,
}) {
  if (puMinKN == null) {
    return Check(
      id: 'uplift',
      elementId: elementId,
      nameKey: 'uplift',
      verdict: CheckVerdict.notComputed,
      source: const SourceRef.method(kUpliftSource),
      noteEn: enf(kUpliftFootingNotVerified, const <String>[]),
      noteAr: arf(kUpliftFootingNotVerified, const <String>[]),
    );
  }
  final double tension = puMinKN < 0 ? -puMinKN : 0.0;
  final bool lifts = tension > resistanceKN;
  final String key = puMinKN >= 0
      ? kUpliftNoLift
      : (lifts ? kUpliftOver : kUpliftInside);
  final List<String> args = puMinKN >= 0
      ? <String>[puMinKN.toStringAsFixed(1)]
      : <String>[tension.toStringAsFixed(1), resistanceKN.toStringAsFixed(1)];
  return Check(
    id: 'uplift',
    elementId: elementId,
    nameKey: 'uplift',
    verdict: lifts ? CheckVerdict.fail : CheckVerdict.pass,
    source: const SourceRef.method(kUpliftSource),
    value: tension,
    limit: resistanceKN,
    unit: 'kN',
    atMost: true,
    noteEn: enf(key, args),
    noteAr: arf(key, args),
  );
}

/// A column's uplift row: the same question one storey up, with no number
/// behind it, because the type holds no minimum axial to compare.
Check columnUpliftCheck({required String elementId}) => Check(
  id: 'uplift',
  elementId: elementId,
  nameKey: 'uplift',
  verdict: CheckVerdict.notComputed,
  source: const SourceRef.method(kUpliftSource),
  noteEn: enf(kUpliftColumnNotVerified, const <String>[]),
  noteAr: arf(kUpliftColumnNotVerified, const <String>[]),
);
