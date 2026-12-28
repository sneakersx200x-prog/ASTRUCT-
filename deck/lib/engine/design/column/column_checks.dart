// A column group's checks, ported from the old app's verification tab.
//
// The six rows are ar6's own, in its order: axial capacity, the two biaxial
// moments, the minimum steel, the ceiling on the ratio, and slenderness. Each
// keeps the clause and page it was read from. Two citations are corrected
// against the printed page: the minimum and the ceiling are cl 6-4-7-أ and
// 6-4-7-ب on p.6-55. The page prints the section «٧-٤-٦» with the items «أ.»
// and «ب.» under it, and the print reverses the groups - it writes the deepest
// level first and the chapter last - so the printed form un-reverses to 6-4-7.
// An earlier version of this comment had it the other way round and kept the
// printed form as the address; that reads the rule backwards.
//
// A row's name is the spec's English name, which is the same string the old app
// used, so the spec, this file and the coverage file all name one row one way.
import '../../results/check.dart';
import '../../results/source_ref.dart';
import '../../../l10n/l10n.dart';
import 'column_engine.dart';

/// One row of a column group's checks, before it is given its id and its
/// Arabic name by the verification spec.
class ColumnCheck {
  const ColumnCheck({
    required this.id,
    required this.nameEn,
    required this.verdict,
    required this.source,
    this.value,
    this.limit,
    this.unit = '',
    this.noteKey = '',
    this.noteArgs = const <String>[],
    this.noteText = '',
    this.atMost = false,
  });

  /// The spec's id for this row: axial, bending_x, bending_y, steel_min,
  /// steel_pct, slenderness.
  final String id;

  final String nameEn;
  final double? value;
  final double? limit;
  final String unit;
  final CheckVerdict verdict;
  final SourceRef source;

  /// The sentence, as a dictionary key and its slots: a row is built for one
  /// language at a time, so the seam resolves it with trf() and the note is
  /// never one language inside another.
  final String noteKey;
  final List<String> noteArgs;

  /// A sentence the engine built itself, used when the row has no key to look
  /// up: the convergence line carries numbers the engine knows and the
  /// dictionary cannot slot.
  final String noteText;

  /// True where the clause puts a ceiling on the value rather than a floor.
  final bool atMost;

  String note() => noteText.isNotEmpty
      ? noteText
      : (noteArgs.isEmpty ? tr(noteKey) : trf(noteKey, noteArgs));
}

/// The six checks one column group carries.
List<ColumnCheck> columnChecks(
  ColumnGroupResult g, {
  required double lambdaLimit,
}) {
  final bool slender = lambdaLimit > 0 && g.lambda > lambdaLimit;
  final double mu = slender ? (0.25 + 0.052 * g.lambda) : 0.80;
  return <ColumnCheck>[
    ColumnCheck(
      id: 'axial',
      nameEn: 'Axial capacity',
      value: g.pCapKN,
      limit: g.puKN,
      unit: 'kN',
      verdict: g.pCapKN <= 0
          ? CheckVerdict.notComputed
          : (g.axialUtil <= 1.0 ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('Eq 4-12-a', page: '4-11'),
      noteKey: 'P_u against the section capacity, at {0} % utilisation.',
      noteArgs: <String>[(g.axialUtil * 100).toStringAsFixed(0)],
    ),
    ColumnCheck(
      id: 'bending_x',
      nameEn: 'Moment in X after the biaxial factor',
      value: g.mCapXKNm,
      limit: g.mEqXKNm,
      unit: 'kNm',
      verdict: g.mCapXKNm <= 0
          ? CheckVerdict.notComputed
          : (g.mEqXKNm <= g.mCapXKNm ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code(
        'Eq 6-44 on p.6-52, Table 6-12-a on p.6-51',
      ),
      noteKey: "The equivalent moment after beta against that direction's "
          'capacity.',
    ),
    ColumnCheck(
      id: 'bending_y',
      nameEn: 'Moment in Y after the biaxial factor',
      value: g.mCapYKNm,
      limit: g.mEqYKNm,
      unit: 'kNm',
      verdict: g.mCapYKNm <= 0
          ? CheckVerdict.notComputed
          : (g.mEqYKNm <= g.mCapYKNm ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code(
        'Eq 6-44 on p.6-52, Table 6-12-a on p.6-51',
      ),
      noteKey: 'The same comparison in the other direction.',
    ),
    ColumnCheck(
      id: 'steel_min',
      nameEn: 'Longitudinal steel, minimum',
      value: g.asProvidedMm2,
      limit: g.asMinMm2,
      unit: 'mm2',
      verdict: g.asMinMm2 <= 0
          ? CheckVerdict.notComputed
          : (g.asProvidedMm2 >= g.asMinMm2 - 1e-9
                ? CheckVerdict.pass
                : CheckVerdict.fail),
      source: const SourceRef.code('6-4-7-أ', page: '6-55'),
      noteKey:
          'Provided {0} mm2 against a minimum of {1} mm2, which is the greater '
          'of the floor on the actual section, {2} mm2, and the strength limb '
          'at mu = {3} % on P_d = {4} kN, {5} mm2. Governing: {6}.',
      noteArgs: <String>[
        g.asProvidedMm2.toStringAsFixed(0),
        g.asMinMm2.toStringAsFixed(0),
        g.asMinFloorMm2.toStringAsFixed(0),
        mu.toStringAsFixed(2),
        g.pdKN.toStringAsFixed(0),
        g.asMinStrengthMm2.toStringAsFixed(0),
        // Translated, not built: the sentence is Arabic on an Arabic page, and
        // an English limb inside it comes out mangled by the direction.
        g.asMinFloorMm2 >= g.asMinStrengthMm2
            ? tr('the 0.60 % floor on the actual section')
            : tr('the strength limb'),
      ],
    ),
    ColumnCheck(
      id: 'steel_pct',
      nameEn: 'Longitudinal steel ratio, ceiling',
      value: g.steelPct,
      limit: g.steelMaxPct,
      unit: '%',
      verdict: g.steelPct > g.steelMaxPct + 1e-9
          ? CheckVerdict.fail
          : CheckVerdict.pass,
      source: const SourceRef.code('6-4-7-ب', page: '6-55'),
      noteKey: "The ceiling by the column's position, with the ratio taken on "
          'the actual section. This is the ceiling; the row above is the floor, '
          'and they are not the same check.',
      atMost: true,
    ),
    if (!g.settled || !g.sizeSettled)
      ColumnCheck(
        id: 'convergence',
        nameEn: 'The section met its own demand',
        value: g.sizeShortfallMm,
        limit: 0,
        unit: 'mm',
        atMost: true,
        verdict: CheckVerdict.review,
        source: const SourceRef.method('the sizing loop\'s own exit'),
        noteText: g.convergenceCheck,
      ),
    ColumnCheck(
      id: 'slenderness',
      nameEn: 'Slenderness',
      value: g.lambda,
      limit: lambdaLimit,
      verdict: lambdaLimit <= 0
          ? CheckVerdict.notComputed
          : (g.lambda <= lambdaLimit ? CheckVerdict.pass : CheckVerdict.review),
      source: const SourceRef.code('Table 6-7, p.6-43'),
      noteKey: 'Past the table the code raises the minimum steel by Eq 6-48 or '
          '6-49, and the column then takes an additional moment, so the state '
          'is a review.',
      atMost: true,
    ),
  ];
}

/// One column row as a Check: the engine's numbers, the spec's identity.
Check checkOfColumnRow(
  ColumnCheck row, {
  required String elementId,
  String fillInEn = '',
  String fillInAr = '',
}) => Check(
  id: row.id,
  elementId: elementId,
  nameKey: row.nameEn,
  verdict: row.verdict,
  source: row.source,
  value: row.value,
  limit: row.limit,
  unit: row.unit,
  noteEn: row.note(),
  noteAr: row.note(),
  atMost: row.atMost,
  evidence: CheckEvidence.calculation,
  fillInEn: fillInEn,
  fillInAr: fillInAr,
);
