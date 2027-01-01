import 'dart:math' as math;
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
import '../../input/tools/column_bars.dart';
import '../../results/source_ref.dart';
import '../../../l10n/l10n.dart';
import 'column_engine.dart';
import 'effective_length.dart';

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


/// The clause's own place for this column, for its ceiling on the steel.
ColumnPosition columnPositionOf(ColumnType t) => switch (t) {
  ColumnType.interior => ColumnPosition.interior,
  ColumnType.edge => ColumnPosition.edge,
  ColumnType.corner => ColumnPosition.corner,
  ColumnType.none => ColumnPosition.interior,
};

/// The six checks one column group carries.
List<ColumnCheck> columnChecks(
  ColumnGroupResult g, {
  required double lambdaLimit,
  /// The section the engine's own design settles on for this column, when the
  /// section being checked is the engineer's. A failing row then says what
  /// passes on the same load instead of only what failed: the number is the
  /// design's own answer, read from the same model and the same forces.
  (double, double)? engineSection,
}) {
  // The sentence a failing row carries when the design has a section of its
  // own. Empty when there is none, or when the engine's section is the one
  // already being checked.
  String advice = '';
  if (engineSection != null &&
      (engineSection.$1 != g.bMm || engineSection.$2 != g.hMm)) {
    advice = trf('The section the engine designs on this load is {0} by {1} mm',
        <String>[
          engineSection.$1.toStringAsFixed(0),
          engineSection.$2.toStringAsFixed(0),
        ]);
  }
  final bool slender = lambdaLimit > 0 && g.lambda > lambdaLimit;
  final double mu = slender ? (0.25 + 0.052 * g.lambda) : 0.80;
  // A hand-stated ke below the table's lowest cell is a review whatever the
  // ratio says, and it does not become a pass by arriving with a frame
  // analysis: the lower factor shortens the effective length, so the number is
  // a claim about the frame that the table never made. The row shows it and the
  // engineer signs it. Not computed stays not computed - a row with no limit
  // has nothing to review.
  final CheckVerdict byRatio = verdictAgainst(
    value: g.lambda,
    limit: lambdaLimit <= 0 ? null : lambdaLimit,
    overIsReview: true,
  );
  final CheckVerdict slenderVerdict =
      g.keMarkTemplate != null && byRatio != CheckVerdict.notComputed
          ? CheckVerdict.review
          : byRatio;

  return <ColumnCheck>[
    ColumnCheck(
      id: 'axial',
      nameEn: 'Axial capacity',
      // Demand in value, capacity in limit: the order every row prints in, and
      // the order the beam's rows already use. The two were the other way round
      // here, so a passing row printed "2561.991 / 988.422" - the capacity first
      // - under a green mark, which reads as a number larger than its limit that
      // passed anyway.
      // pd, not pu: the utilisation on the sheet divides the magnified axial -
      // Pu raised for slenderness and for the eccentricity the joint moments
      // give it - and this row divided the raw Pu. A column whose own ratio is
      // 0.99 printed a green axial row at 0.90, the same demand counted twice,
      // differently.
      value: g.pdKN,
      limit: g.pCapKN,
      unit: 'kN',
      verdict: verdictAgainst(
        value: g.pdKN,
        limit: g.pCapKN <= 0 ? null : g.pCapKN,
      ),
      atMost: true,
      source: const SourceRef.code('Eq 4-12-a', page: '4-11'),
      noteKey: 'P_u against the section capacity, at {0} % utilisation.',
      noteArgs: <String>[(g.axialUtil * 100).toStringAsFixed(0)],
    ),
    ColumnCheck(
      id: 'bending_x',
      nameEn: 'Moment in X after the biaxial factor',
      value: g.mEqXKNm,
      limit: g.mCapXKNm <= 0 ? null : g.mCapXKNm,
      unit: 'kNm',
      verdict: verdictAgainst(
        value: g.mEqXKNm,
        limit: g.mCapXKNm <= 0 ? null : g.mCapXKNm,
      ),
      atMost: true,
      source: const SourceRef.code(
        'Eq 6-44 on p.6-52, Table 6-12-a on p.6-51',
      ),
      noteKey: "The equivalent moment after beta against that direction's "
          'capacity.',
    ),
    ColumnCheck(
      id: 'bending_y',
      nameEn: 'Moment in Y after the biaxial factor',
      value: g.mEqYKNm,
      limit: g.mCapYKNm <= 0 ? null : g.mCapYKNm,
      unit: 'kNm',
      verdict: verdictAgainst(
        value: g.mEqYKNm,
        limit: g.mCapYKNm <= 0 ? null : g.mCapYKNm,
      ),
      atMost: true,
      source: const SourceRef.code(
        'Eq 6-44 on p.6-52, Table 6-12-a on p.6-51',
      ),
      noteKey: 'The same comparison in the other direction.',
    ),
    ColumnCheck(
      id: 'steel_min',
      // The name says which number is which. "Longitudinal steel, minimum"
      // read as "the minimum is 1608" while the row printed the steel provided
      // against a 1450 floor: the two numbers sit side by side and only the
      // name says which is which.
      nameEn: 'Longitudinal steel against the minimum',
      value: g.asProvidedMm2,
      limit: g.asMinMm2 <= 0 ? null : g.asMinMm2,
      unit: 'mm2',
      // A floor, not a ceiling: the provided steel must not fall under it.
      verdict: verdictAgainst(
        value: g.asProvidedMm2,
        limit: g.asMinMm2 <= 0 ? null : g.asMinMm2,
        atMost: false,
      ),
      source: const SourceRef.code('6-4-7-أ', page: '6-55'),
      // Each limb prints the area it is a percentage of, because the two limbs
      // are percentages of two different sections: the floor is 0.60 per cent
      // of the section built, the strength limb is mu per cent of the section
      // the load requires. A page that printed the minimum in mm2 and the
      // ratio in per cent left the reader comparing 0.79 against 0.80 on two
      // different areas - a row that reads as a violation and is not one.
      noteKey:
          'Provided {0} mm2 against a minimum of {1} mm2. The minimum is the '
          'greater of:\n'
          '• the floor on the actual section, {2} mm2 ({7} % of the {8} mm2 '
          'built)\n'
          '• the strength limb at mu = {3} % on P_d = {4} kN, {5} mm2 '
          '({9} % of the {10} mm2 required)\n'
          'Governing: {6}.',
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
        (g.bMm * g.hMm) <= 0
            ? ''
            : (g.asMinFloorMm2 / (g.bMm * g.hMm) * 100).toStringAsFixed(2),
        (g.bMm * g.hMm).toStringAsFixed(0),
        g.requiredAreaMm2 <= 0
            ? ''
            : (g.asMinStrengthMm2 / g.requiredAreaMm2 * 100).toStringAsFixed(2),
        g.requiredAreaMm2.toStringAsFixed(0),
      ],
    ),
    // The bars have to fit. A section can pass the ratio ceiling and still be
    // impossible to detail: 38 phi 16 round a 300 square is 22.9 mm centre to
    // centre and 6.9 mm clear, and the drawing showed the bars touching while
    // every row that ran said "steel ratio" and nothing said "they do not fit".
    //
    // The geometry is the painter's own - `ColumnSectionPainter.positionsFor`
    // spaces the bars evenly round the perimeter at cover + tie + half a bar
    // inside the face - so this row and the picture cannot disagree about where
    // the bars are.
    ColumnCheck(
      id: 'bar_spacing',
      nameEn: 'Clear spacing between the bars',
      value: g.clearBarSpacingMm,
      limit: g.barDiaMm,
      unit: 'mm',
      // A floor, not a ceiling: the clear gap must not fall under the limit.
      verdict: verdictAgainst(
        value: g.clearBarSpacingMm,
        limit: g.barDiaMm,
        atMost: false,
      ),
      // cl 7-3-3-1, printed p.7-6: the clear spacing between single bars is at
      // least the largest bar diameter, and at least one and a half times the
      // largest aggregate. Only the diameter limb is applied here: the column
      // config carries no aggregate size, and a default would be a number the
      // project never stated.
      source: const SourceRef.code('7-3-3-1', page: '7-6'),
      noteKey:
          'The bars sit {0} mm apart clear, round a perimeter of {1} mm with '
          '{2} bars, against the {3} mm the clause asks for at least. The '
          'aggregate limb of the same clause (one and a half times the nominal '
          'size) is not applied: the column carries no aggregate size.{4}',
      noteArgs: <String>[
        g.clearBarSpacingMm.toStringAsFixed(1),
        g.barPerimeterMm.toStringAsFixed(0),
        '${g.barCount}',
        g.barDiaMm.toStringAsFixed(0),
        // The fifth slot is always passed, empty when there is no advice: an
        // `if` inside a list literal without an else leaves four arguments, and
        // the note printed a bare «{4}» at the end of a sentence on the card.
        g.clearBarSpacingMm < g.barDiaMm - 1e-9 && advice.isNotEmpty
            ? ' $advice'
            : '',
      ],
    ),
    ColumnCheck(
      id: 'steel_pct',
      nameEn: 'Longitudinal steel ratio, ceiling',
      value: g.steelPct,
      limit: g.steelMaxPct,
      unit: '%',
      verdict: verdictAgainst(value: g.steelPct, limit: g.steelMaxPct),
      source: const SourceRef.code('6-4-7-ب', page: '6-55'),
      noteKey: "The ceiling by the column's position, with the ratio taken on "
          'the actual section. This is the ceiling; the row above is the floor, '
          'and they are not the same check.{0}',
      noteArgs: <String>[
        // The slot is always passed, empty when there is no advice. An `if` in
        // a list literal with no else leaves the list one short, and the note
        // printed a bare «{0}» at the end of the sentence on the card.
        g.steelPct > g.steelMaxPct + 1e-9 && advice.isNotEmpty ? ' $advice' : '',
      ],
      atMost: true,
    ),
    // The ceiling the bars can pass without the ratio passing. cl 6-4-7 item
    // ب holds the steel the 250 mm spacing forces to 4 % / 5 % / 6 % / 8 % by
    // the column's place in the frame, and a section whose spacing needs more
    // than that is over the clause while it is inside its own section ceiling.
    // The engine knew it and nothing printed it: `steelOverClauseCeiling` had
    // no reader, so a column the clause refuses read as a column that passes.
    ColumnCheck(
      id: 'steel_clause_ceiling',
      nameEn: 'Longitudinal steel against the spacing ceiling, 6-4-7 item ب',
      value: g.steelPct,
      limit: g.steelClauseCeilingPct,
      unit: '%',
      verdict:
          verdictAgainst(value: g.steelPct, limit: g.steelClauseCeilingPct),
      source: const SourceRef.code('6-4-7-ب', page: '6-55'),
      noteKey: 'The bars the 250 mm spacing forces put {0} % on the section, '
          'against the {1} % the clause allows at this column\'s place in the '
          'frame. This is a ceiling the bars can pass while the section\'s own '
          'ceiling still holds, and the answer is a bigger section, not fewer '
          'bars.{2}',
      noteArgs: <String>[
        g.steelPct.toStringAsFixed(2),
        g.steelClauseCeilingPct.toStringAsFixed(1),
        g.steelPct > g.steelClauseCeilingPct + 1e-9 && advice.isNotEmpty
            ? ' $advice'
            : '',
      ],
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
        noteKey: g.convergenceNoteKey ?? '',
        noteArgs: g.convergenceNoteArgs,
      ),
    // Eq [6-35] at the model's own joint: the row that says where the
    // effective length came from. A ratio measured at the joint and a ratio
    // read off the end-case table are two different claims, and a card that
    // printed the number without the source left the engineer to guess which
    // one he was signing.
    //
    // In a braced building any alpha of 4 or more reads H0/H = 1.000, because
    // 6-33 does not let the ratio pass the clear height: the row says the cap
    // governs rather than naming a joint number the length does not follow.
    if (g.alphaFromFrame && g.alphaTop != null)
      ColumnCheck(
        id: 'alpha_joint',
        nameEn: 'Effective length from the joint',
        value: g.alphaTop,
        // No limit, on purpose. alpha is not a ratio measured against a number:
        // 10 is the point past which the base is not designed for the joint's
        // moment, and the verdict comes from whether the cap governs, which is a
        // decision about the length, not a comparison of one number with
        // another. Carrying 10 as a limit made every card print a utilisation of
        // value over limit - 1.2346 against 10 read as 8.0995 - and the results
        // panel reported a highest utilisation beside "0 failures" for
        // twenty-four rows that are one row. A row with no limit is left out of
        // the utilisation, which is what a decision should be.
        verdict: g.alphaCapGoverns ? CheckVerdict.review : CheckVerdict.pass,
        // A reference is a citation, not a sentence: 'Eq 6-35 on p.6-44, then
        // 6-33 / 6-34' printed English words inside an Arabic source line on 24
        // rows. The clauses and the page are what a reader looks up; the note
        // beside the row already says what 6-35 and the cap do.
        source: const SourceRef.code('6-35, 6-33, 6-34', page: '6-44'),
        noteKey: 'The effective length is read at the joint: alpha {0} at the top and {1} at the bottom, from Eq [6-35] on the columns and the beams that meet it, and this group runs on H0/H = {2}. {3}{4}',
        noteArgs: <String>[
          g.alphaTop!.toStringAsFixed(2),
          (g.alphaBottom ?? g.alphaTop!).toStringAsFixed(2),
          (g.keUsed ?? 0).toStringAsFixed(3),
          g.alphaCapGoverns ? tr('The cap is what governs: 6-33 does not let the ratio pass 1.000, so a joint at alpha 4 or more reads the same length as one at 4.') : '',
          g.alphaBeamDepthProvisional
              ? ' ${tr('The beam depth is provisional: the model has not sized a beam yet, so the ratio is read on the depth the config carries.')}'
              : '',
        ],
      ),
    ColumnCheck(
      id: 'slenderness',
      nameEn: 'Slenderness',
      value: g.lambda,
      limit: lambdaLimit,
      // Past the table is a review, not a failure: the clause raises the
      // minimum steel by Eq 6-48 or 6-49 and the column takes an additional
      // moment, so the row asks the engineer rather than condemning the column.
      // A hand-stated ke below the table's lowest cell is a review whatever the
      // ratio is, and it does not become a pass by arriving with a frame
      // analysis: the lower factor shortens the effective length, so the number
      // is a claim about the frame that the table never made. The row shows it
      // and the engineer signs it.
      verdict: slenderVerdict,
      source: const SourceRef.code('Table 6-7, p.6-43'),
      noteKey: 'Past the table the code raises the minimum steel by Eq 6-48 or '
          '6-49, and the column then takes an additional moment, so the state '
          'is a review.',
      atMost: true,
    ),
    if (g.sectionTooSmall)
      ColumnCheck(
        id: 'small_section',
        nameEn: 'Section too small',
        // One sentence instead of four failures: the section cannot hold what
        // the design put in it, and no bar choice fixes a section that is too
        // small for the bars it already has.
        value: g.barCount.toDouble(),
        limit: g.barsThePerimeterHolds,
        unit: '',
        atMost: true,
        verdict: CheckVerdict.fail,
        source: const SourceRef.code('7-3-3-1', page: '7-6'),
        noteKey:
            'the section is too small: make the column bigger. {0} bars of {1} mm need {2} mm of perimeter at the clear spacing the clause asks for and this section gives {3} mm; the steel is {4} % against a {5} % ceiling',
        noteArgs: <String>[
          '${g.barCount}',
          g.barDiaMm.toStringAsFixed(0),
          (g.barCount * 2 * g.barDiaMm).toStringAsFixed(0),
          g.barPerimeterMm.toStringAsFixed(0),
          g.steelPct.toStringAsFixed(2),
          g.steelMaxPct.toStringAsFixed(2),
        ],
      ),
    if (!g.coverBarSettled)
      ColumnCheck(
        id: 'bar_cover',
        nameEn: 'Cover and bar',
        // The cover is read from the largest bar in the section (table 4-13),
        // and the bar is a design output. A design that settles on a bar larger
        // than the one the cover was read for has a cover that is short by the
        // difference, and this row is what stops that drawing going out as if
        // it were right.
        value: g.barDiaMm,
        limit: g.barDiaMm,
        unit: 'mm',
        atMost: true,
        verdict: CheckVerdict.fail,
        source: const SourceRef.method('the cover was read for another bar'),
        noteKey:
            'the cover was read for the bar the config carried and this section is built with {0} mm: the cover was not re-read for it',
        noteArgs: <String>[g.barDiaMm.toStringAsFixed(0)],
      ),
    if (g.nonFiniteEntered)
      ColumnCheck(
        id: 'max_dim_nan',
        nameEn: 'Section is not a number',
        // The card carried a value that is not a number. `b > 0` is false for a
        // NaN, so the entry was dropped and the engine's own size published:
        // the row is built at a size nobody typed, and nothing said so. The
        // number he typed is not changed - it is refused by name, and the size
        // the row is built at is printed with it.
        value: g.bMm,
        limit: g.limitDimMm,
        unit: 'mm',
        atMost: true,
        verdict: CheckVerdict.fail,
        source: const SourceRef.entered('the section entered on the card'),
        noteKey:
            'the section you entered is not a number: it was not used, and the row is built at {0} mm instead. Enter the section you want, or clear it',
        noteArgs: <String>[g.bMm.toStringAsFixed(0)],
      ),
    if (g.enteredOverMaxMm > 0)
      ColumnCheck(
        id: 'max_dim_entered',
        nameEn: 'Section above the limit',
        // The section he typed is above the limit the card carries. The engine
        // does not replace his number - the column is built at the size he set
        // and every check on the row is made at it - so the row has to say what
        // it is: a section above the architectural maximum, by his own entry.
        // Without this row a 1200 mm column passed a 1000 mm limit in silence.
        value: g.enteredOverMaxMm,
        limit: g.limitDimMm,
        unit: 'mm',
        atMost: true,
        // A review, not a failure: the number is the engineer's, the engine does
        // not replace it, and every check on the row is made at it. He decided,
        // so the row says what it is and the design goes on. The failure that
        // stops a building is the other row - the design that needs more than
        // the limit and cannot have it.
        verdict: CheckVerdict.review,
        source: const SourceRef.entered('the section entered on the card'),
        noteKey:
            'the section you entered is {0} mm and the limit you set is {1} mm: it is used as typed, every check is made on it, and it is above the architectural maximum',
        noteArgs: <String>[
          g.enteredOverMaxMm.toStringAsFixed(0),
          g.limitDimMm.toStringAsFixed(0),
        ],
      ),
    if (g.cappedByMaxDimMm)
      ColumnCheck(
        id: 'max_dim',
        nameEn: 'Section limit',
        // The design stopped at the limit the engineer entered. The row is a
        // failure by his own number, not the code's: the section the design
        // needs is larger than the one he allowed, and the design does not
        // grow past it in silence.
        // The size the design needs, against the limit that stopped it. The
        // row printed the size it stopped on (1000 mm) while its own sentence
        // said the design needs 6400: a number and a sentence disagreeing on
        // the same card. The engineer needs both - the limit says he set it,
        // the need says by how much he missed it - so the number is the need
        // and the limit is the limit, and the sentence names both.
        value: math.max(g.requiredBAtSizeMm, g.requiredHAtSizeMm),
        limit: g.limitDimMm,
        unit: 'mm',
        atMost: true,
        verdict: CheckVerdict.fail,
        source: const SourceRef.entered('the section limit entered on the card'),
        // Both numbers, not just the ceiling: "larger than the limit you
        // set" leaves the reader to work out how much larger, and the row
        // above it is a section, not a demand. The refusal names what the
        // design needs and what stopped it.
        noteKey:
            'the design needs {0} mm and the limit you set is {1} mm: the design stops here',
        noteArgs: <String>[
          math.max(g.requiredBAtSizeMm, g.requiredHAtSizeMm).toStringAsFixed(0),
          g.limitDimMm.toStringAsFixed(0),
        ],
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
