// The seismic detailing of a column, held to the frame's ductility grade.
//
// Two clauses, and the grade decides which one the rows are held to:
//
//   limited ductility  - cl 6-8-2-2-3, printed p.6-84 (PDF 275)
//   adequate ductility - cl 6-8-2-3-2, printed p.6-87 (PDF 280)
//
// The engine had the limited clause's s0 and never received the flag that
// turns it on, and the screen said in words that the detailing was not
// implemented - which was true of the screen and false of the engine. Neither
// of them read the grade. A frame the seismic screen calls adequate takes
// R = 7.0, and its columns were detailed on the limited numbers or on nothing:
// a rule applied under the wrong grade is a claim nobody checked, and the
// number it protects is the frame's R.
//
// Every row carries the clause and the printed page it is read from. A
// requirement whose page has not been read here, or whose number this app does
// not compute, says so - it is not a pass, and the word on the block is the
// worst of the rows.
//
// Pure Dart, no Flutter: the screen prints what this returns, and a test holds
// it to numbers written by hand.

import 'dart:math' as math;

import './column_engine.dart';
import '../seismic/seismic_engine.dart' show DuctilityLevel;

/// How one requirement of the seismic clause stands on this column.
enum ColumnSeismicVerdict {
  /// The row meets it, and the number is on the screen.
  pass,

  /// The row does not meet it.
  fail,

  /// The clause prefers it (يفضل) rather than requires it: reported, and it
  /// does not fail the design.
  advisory,

  /// The requirement is read, and what it takes to check it is not computed
  /// here. Not a pass.
  notRead,

  /// It does not apply to this column: no seismic frame, a grade below
  /// limited, or a condition the clause states that this column does not meet.
  notApplicable,

  /// Nobody has said what the row needs - the grade, or a bar diameter.
  notStated,
}

/// One requirement, the number on this column, and the page it comes from.
class ColumnSeismicRow {
  const ColumnSeismicRow({
    required this.requirementKey,
    required this.measuredValue,
    this.measuredStateKey,
    required this.source,
    required this.verdict,
    this.note = '',
  });

  /// The clause's requirement, as a key the page translates.
  ///
  /// The engine does not hold the sentence: a sentence in the engine is a
  /// string that has to match a dictionary entry letter for letter, and a
  /// wrapped literal that gains a space loses its translation silently - the
  /// screen keeps working and reads in English. A key cannot drift.
  final String requirementKey;

  /// The number on this column, and nothing else: digits, units and the code's
  /// own symbols. A number and a unit are a value, not text - the unit table
  /// already carries the words - so this is never translated.
  final String measuredValue;

  /// The state, when the state is words rather than a number: not stated, not
  /// computed, not applicable, not triggered. A key, because 'not computed' left
  /// in English on an Arabic page is the defect this file exists to stop.
  final String? measuredStateKey;

  /// The clause and the printed page, e.g. 'cl 6-8-2-2-3 (أ), p.6-84'.
  final String source;

  final ColumnSeismicVerdict verdict;

  /// A qualification the number needs. Empty when it needs none.
  final String note;
}

/// The whole detailing of one column group, one row per requirement.
class ColumnSeismicDetail {
  const ColumnSeismicDetail({
    required this.grade,
    required this.headingKey,
    required this.noteKey,
    required this.rows,
    this.general = const [],
    this.standsAs,
  });

  /// The frame's grade, as the seismic screen holds it. Null is nobody having
  /// said, and it is not 'limited'.
  final DuctilityLevel? grade;

  /// What this block is, and the clause it is being held to, as a key.
  final String headingKey;

  /// The sentence under the rows, as a key: what the block does not claim.
  final String noteKey;

  final List<ColumnSeismicRow> rows;

  /// The requirements that hold every element of a seismic system, not only
  /// the column: cl 6-8-1-3, no page read yet. Kept apart from [rows] because
  /// they are not the column clause's, and printed as their own block so a
  /// reader does not take them for the ductility grade's requirements.
  final List<ColumnSeismicRow> general;

  /// The word for a block with no rows at all: there is nothing to pass, and a
  /// block of nothing that read PASS would be the lie this file exists to stop.
  final String? standsAs;

  Iterable<ColumnSeismicRow> get _all => [...rows, ...general];

  int get failedCount =>
      _all.where((r) => r.verdict == ColumnSeismicVerdict.fail).length;

  int get unreadCount => _all
      .where(
        (r) =>
            r.verdict == ColumnSeismicVerdict.notRead ||
            r.verdict == ColumnSeismicVerdict.notStated,
      )
      .length;

  /// The word beside the block: the worst of the rows, never the best.
  String get verdictWord {
    // A block with no rows of its own is whatever its state is - 'not stated',
    // 'not applicable' - even when the general block is there to print.
    if (rows.isEmpty && standsAs != null) return standsAs!;
    if (_all.isEmpty) return 'NOT READ';
    if (failedCount > 0) return 'FAIL';
    if (unreadCount > 0) return 'NOT READ';
    return 'PASS';
  }
}

/// A hair of slack on the comparisons, so a number the design printed at the
/// clause's own value is not failed by floating point.
const double _epsilon = 1e-9;

String _mm(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String _kN(double v) => v.toStringAsFixed(0);

/// The term that set s0, as a key.
///
/// The governor is not decoration: it is the reason the spacing is what it is,
/// and a reader who is told only the number cannot check the rule. It is a key
/// because the words are the page's - the clause's own terms are symbols and
/// stay as they are, but the sentence around them is translated.
String _governorKey(String governedBy) => switch (governedBy) {
  '8 d_b' => 'column_seismic.gov_8db',
  '6 d_b' => 'column_seismic.gov_6db',
  '24 d_s' => 'column_seismic.gov_24ds',
  'نصف أصغر بعد' => 'column_seismic.gov_half_side',
  '150 مم' => 'column_seismic.gov_150',
  _ => 'column_seismic.gov_other',
};

/// The requirements that hold every element of a seismic system: cl 6-8-1-3,
/// printed p.6-80. They are not the column clause's, and they are not asked of
/// a column that is not in a seismic frame.
List<ColumnSeismicRow> _generalRows(double fcuMpa) => <ColumnSeismicRow>[
  ColumnSeismicRow(
    requirementKey: 'column_seismic.fcu_min',
    measuredValue: 'f_cu = ${_mm(fcuMpa)} N/mm2',
    // p.6-80 was read and does not carry the heading of 6-8-1-3: it opens mid-item
    // of 6-8-1-2 and runs that clause's items و, ز, ح and ط. A page that does not
    // print the clause is not the clause's page, so no page is written here.
    source: 'cl 6-8-1-3 (unverified: no page read carries its heading)',
    verdict: fcuMpa + _epsilon >= 25
        ? ColumnSeismicVerdict.pass
        : ColumnSeismicVerdict.fail,
  ),
  const ColumnSeismicRow(
    requirementKey: 'column_seismic.no_plain_bars',
    measuredStateKey: 'column_seismic.m_not_stated_ribbed',
        measuredValue: '',
    // p.6-80 was read and does not carry the heading of 6-8-1-3: it opens mid-item
    // of 6-8-1-2 and runs that clause's items و, ز, ح and ط. A page that does not
    // print the clause is not the clause's page, so no page is written here.
    source: 'cl 6-8-1-3 (unverified: no page read carries its heading)',
    verdict: ColumnSeismicVerdict.notStated,
  ),
  const ColumnSeismicRow(
    requirementKey: 'column_seismic.effective_stiffness',
    measuredStateKey: 'column_seismic.m_not_applicable_gross',
    measuredValue: '',
    // One row, one clause. This row is 6-1-7 and nothing else: p.6-80 names it in a
    // sentence, and a page that names a clause is not a page that prints it.
    source: 'cl 6-1-7 (unverified: no page read carries its heading)',
    verdict: ColumnSeismicVerdict.notApplicable,
  ),
];

/// The seismic detailing of one column group.
///
/// [tieEndMm] and [tieMidMm] are the spacings the row actually carries, and
/// [confineLengthMm] the length of its critical region, so each row compares
/// what is drawn with what the clause asks for rather than printing the rule
/// twice. [beamBarDiaMm] is the largest beam bar extending through the joint,
/// which only the adequate grade's item (ب) needs.
ColumnSeismicDetail columnSeismicDetail({
  required bool? seismic,
  required DuctilityLevel? grade,
  required double bMm,
  required double hMm,
  required double clearHeightMm,
  required double barDiaMm,
  required double stirrupDiaMm,
  required double fyMpa,
  required double fcuMpa,
  required double puKN,
  required int barsOnFaceB,
  required int barsOnFaceH,
  required double tieEndMm,
  required double tieMidMm,
  required double confineLengthMm,
  double? beamBarDiaMm,
  double? sumColumnMomentKNm,
  double? sumBeamMomentKNm,
}) {
  if (seismic == null) {
    return const ColumnSeismicDetail(
      grade: null,
      headingKey: 'column_seismic.h_not_stated',
      standsAs: 'NOT STATED',
      noteKey: 'column_seismic.n_not_stated',
      rows: [],
    );
  }
  if (!seismic) {
    return ColumnSeismicDetail(
      grade: grade,
      headingKey: 'column_seismic.h_not_seismic',
      standsAs: 'NOT APPLICABLE',
      noteKey: 'column_seismic.n_not_seismic',
      rows: const [],
    );
  }
  if (grade == null) {
    return ColumnSeismicDetail(
      grade: null,
      headingKey: 'column_seismic.h_grade_not_stated',
      standsAs: 'NOT STATED',
      general: _generalRows(fcuMpa),
      noteKey: 'column_seismic.n_grade_not_stated',
      rows: [],
    );
  }
  if (grade == DuctilityLevel.belowLimited) {
    return ColumnSeismicDetail(
      grade: DuctilityLevel.belowLimited,
      headingKey: 'column_seismic.h_below_limited',
      standsAs: 'NOT APPLICABLE',
      general: _generalRows(fcuMpa),
      noteKey: 'column_seismic.n_below_limited',
      rows: [],
    );
  }

  final limited = grade == DuctilityLevel.limited;
  final s0 = seismicConfinementSpacing(
    smallestBarMm: barDiaMm,
    stirrupDiaMm: stirrupDiaMm,
    leastSideMm: math.min(bMm, hMm),
    fy: fyMpa,
  );
  final elsewhere = confinementSpacingElsewhere(s0.s0Mm);
  final region = confinementRegionMm(
    clearHeightMm: clearHeightMm,
    bMm: bMm,
    hMm: hMm,
  );

  final rows = <ColumnSeismicRow>[];

  if (limited) {
    rows.add(
      ColumnSeismicRow(
        requirementKey: 'column_seismic.tie_spacing_s0',
        measuredValue: 's0 = ${_mm(s0.s0Mm)} mm, '
            '${_mm(tieEndMm)} mm on the row',
        measuredStateKey: _governorKey(s0.governedBy),
        source: 'cl 6-8-2-2-3 (أ), p.6-84',
        verdict: tieEndMm <= s0.s0Mm + 0.5
            ? ColumnSeismicVerdict.pass
            : ColumnSeismicVerdict.fail,
        // The note is a sentence about the number, so it is a key like any
        // other state; the grade itself is on the row above it.
        noteKey: fyMpa >= 500 ? 'column_seismic.n_fy_500_6db' : '',
      ),
    );
    rows.add(
      const ColumnSeismicRow(
        requirementKey: 'column_seismic.first_tie',
        measuredStateKey: 'column_seismic.m_not_computed_first_tie',
        measuredValue: '',
        source: 'cl 6-8-2-2-3 (أ), p.6-84',
        verdict: ColumnSeismicVerdict.notRead,
      ),
    );
    rows.add(
      ColumnSeismicRow(
        requirementKey: 'column_seismic.tie_spacing_outside',
        measuredValue: '2 × ${_mm(s0.s0Mm)} = ${_mm(2 * s0.s0Mm)} mm, so '
            '${_mm(elsewhere)} mm; the row carries ${_mm(tieMidMm)} mm',
        source: 'cl 6-8-2-2-3, p.6-84',
        verdict: tieMidMm <= elsewhere + 0.5
            ? ColumnSeismicVerdict.pass
            : ColumnSeismicVerdict.fail,
      ),
    );
    rows.add(
      ColumnSeismicRow(
        requirementKey: 'column_seismic.critical_region',
        measuredValue: 'max(${_mm(clearHeightMm)}/6 = ${_mm(clearHeightMm / 6)}, '
            '${_mm(math.max(bMm, hMm))}, 500) = ${_mm(region)} mm; the row '
            'confines ${_mm(confineLengthMm)} mm',
        // p.6-80 was read and does not carry the heading of 6-8-1-3: it opens mid-item
    // of 6-8-1-2 and runs that clause's items و, ز, ح and ط. A page that does not
    // print the clause is not the clause's page, so no page is written here.
    source: 'cl 6-8-1-3 (unverified: no page read carries its heading)',
        verdict: confineLengthMm + 0.5 >= region
            ? ColumnSeismicVerdict.pass
            : ColumnSeismicVerdict.fail,
      ),
    );
    final leastBars = math.min(barsOnFaceB, barsOnFaceH);
    rows.add(
      ColumnSeismicRow(
        requirementKey: 'column_seismic.three_bars_face',
        measuredValue: '$leastBars on the leanest face (${barsOnFaceB} and '
            '${barsOnFaceH} on the two)',
        source: 'cl 6-8-2-2-3, p.6-84',
        verdict: leastBars >= 3
            ? ColumnSeismicVerdict.pass
            : ColumnSeismicVerdict.fail,
      ),
    );
    rows.add(
      const ColumnSeismicRow(
        requirementKey: 'column_seismic.column_shear_signs',
        measuredStateKey: 'column_seismic.m_not_computed_reversed_shear',
        measuredValue: '',
        source: 'cl 6-8-2-2-3, p.6-84',
        verdict: ColumnSeismicVerdict.notRead,
      ),
    );
  } else {
    final leastSide = math.min(bMm, hMm);
    final ratio = leastSide / math.max(bMm, hMm);
    rows.add(
      ColumnSeismicRow(
        requirementKey: 'column_seismic.min_dimension_300',
        measuredValue: '${_mm(leastSide)} mm',
        source: 'cl 6-8-2-3-2 (أ), p.6-87',
        verdict: leastSide + 0.5 >= 300
            ? ColumnSeismicVerdict.pass
            : ColumnSeismicVerdict.fail,
      ),
    );
    rows.add(
      ColumnSeismicRow(
        requirementKey: 'column_seismic.dimension_ratio_040',
        measuredValue: '${_mm(leastSide)} / ${_mm(math.max(bMm, hMm))} = '
            '${ratio.toStringAsFixed(2)}',
        source: 'cl 6-8-2-3-2 (أ), p.6-87',
        verdict: ratio + _epsilon >= 0.40
            ? ColumnSeismicVerdict.pass
            : ColumnSeismicVerdict.advisory,
        note: ratio + _epsilon >= 0.40
            ? ''
            : 'the clause says «يفضل» (preferred), so this is reported and '
                  'does not fail the design',
      ),
    );
    final throughBar = beamBarDiaMm;
    if (throughBar == null || throughBar <= 0) {
      rows.add(
        const ColumnSeismicRow(
          requirementKey: 'column_seismic.beam_direction_dimension',
          measuredStateKey: 'column_seismic.m_not_stated_beam_bar',
        measuredValue: '',
          source: 'cl 6-8-2-3-2 (ب), p.6-87',
          verdict: ColumnSeismicVerdict.notStated,
        ),
      );
    } else {
      final need = 20 * throughBar;
      rows.add(
        ColumnSeismicRow(
          requirementKey: 'column_seismic.beam_direction_dimension',
          measuredValue:
              '20 × ${_mm(throughBar)} = ${_mm(need)} mm against '
              '${_mm(leastSide)} mm',
          source: 'cl 6-8-2-3-2 (ب), p.6-87',
          verdict: leastSide + 0.5 >= need
              ? ColumnSeismicVerdict.pass
              : ColumnSeismicVerdict.fail,
        ),
      );
    }
    final trigger = 0.04 * bMm * hMm * fcuMpa / 1000;
    final strongColumn = ColumnSeismicRow(
      requirementKey: 'column_seismic.strong_column_ratio',
      measuredStateKey: 'column_seismic.m_not_computed_joint_moments',
      measuredValue: '',
      source: 'cl 6-8-2-3-2 (ج), p.6-87, Eq [6-62]',
      verdict: ColumnSeismicVerdict.notRead,
    );
    if (puKN <= trigger + _epsilon) {
      rows.add(
        ColumnSeismicRow(
          requirementKey: 'column_seismic.strong_column_ratio',
          measuredStateKey: 'column_seismic.m_not_triggered',
        measuredValue: 'P_u = ${_kN(puKN)} kN against 0.04 A_g f_cu = ${_kN(trigger)} kN',
          source: 'cl 6-8-2-3-2 (ج), p.6-87, Eq [6-62]',
          verdict: ColumnSeismicVerdict.notApplicable,
        ),
      );
    } else if (sumColumnMomentKNm == null || sumBeamMomentKNm == null) {
      rows.add(
        ColumnSeismicRow(
          requirementKey: strongColumn.requirementKey,
          measuredStateKey: 'column_seismic.m_not_computed_joint_moments',
          measuredValue: '',
          source: strongColumn.source,
          verdict: ColumnSeismicVerdict.notRead,
        ),
      );
    } else {
      final need = 1.2 * sumBeamMomentKNm;
      rows.add(
        ColumnSeismicRow(
          requirementKey: strongColumn.requirementKey,
          measuredValue: 'Σ M_c = ${sumColumnMomentKNm.toStringAsFixed(0)} kN·m against '
              '1.2 Σ M_g = ${need.toStringAsFixed(0)} kN·m',
          source: strongColumn.source,
          verdict: sumColumnMomentKNm + 1e-6 >= need
              ? ColumnSeismicVerdict.pass
              : ColumnSeismicVerdict.fail,
        ),
      );
    }
    rows.add(
      ColumnSeismicRow(
        requirementKey: 'column_seismic.adequate_tie_spacing',
        measuredValue: 's0 = ${_mm(s0.s0Mm)} mm, '
            '${_mm(tieEndMm)} mm on the row',
        measuredStateKey: _governorKey(s0.governedBy),
        source:
            'cl 6-8-2-2-3 (أ), p.6-84, reached from cl 6-8-2-3-2 (و), p.6-87',
        verdict: tieEndMm <= s0.s0Mm + 0.5
            ? ColumnSeismicVerdict.pass
            : ColumnSeismicVerdict.fail,
        noteKey: 'column_seismic.n_adequate_scope',
      ),
    );
  }

  return ColumnSeismicDetail(
    grade: grade,
    heading: limited
        ? 'Limited ductility - cl 6-8-2-2-3, p.6-84'
        : 'Adequate ductility - cl 6-8-2-3-2, p.6-87',
    note: limited
        ? 'One row per requirement cl 6-8-2-2-3 sets on a column, with the '
              'number this column carries. A row that says NOT READ is a '
              'requirement the app does not compute yet: it is not a pass, '
              'and the block is not green while it stands.'
        : 'One row per requirement cl 6-8-2-3-2 sets on a column of an '
              'adequate-ductility frame. The grade is the one the seismic '
              'screen carries, and R = 7.0 is what this detailing is for.',
    rows: rows,
    general: _generalRows(fcuMpa),
  );
}

/// The seismic detailing of one column group, from the group the design
/// produced and the metres the model holds.
///
/// [columnSeismicDetail] works in millimetres and in the names the clause uses;
/// a screen that multiplied metres by 1000 itself would be a conversion written
/// into a page, and the group's own names for the tie spacing are not the
/// clause's. Both belong here, once, beside the formula they feed. Nothing in
/// this function is a new constant: every value is the group's or the project's.
ColumnSeismicDetail columnSeismicDetailFromGroup({
  required ColumnGroupResult group,
  required bool? seismic,
  required DuctilityLevel? grade,
  required double fcuMpa,
  required double fyMpa,
  double? beamBarDiaMm,
  double? sumColumnMomentKNm,
  double? sumBeamMomentKNm,
}) => columnSeismicDetail(
  seismic: seismic,
  grade: grade,
  bMm: group.bMm,
  hMm: group.hMm,
  clearHeightMm: group.clearHeightM * 1000,
  barDiaMm: group.barDiaMm,
  stirrupDiaMm: group.stirrupDiaMm,
  fyMpa: fyMpa,
  fcuMpa: fcuMpa,
  puKN: group.puKN,
  barsOnFaceB: group.barsPerFaceB,
  barsOnFaceH: group.barsPerFaceH,
  tieEndMm: group.stirrupEndMm,
  tieMidMm: group.stirrupMidMm,
  confineLengthMm: group.confineLengthMm,
  beamBarDiaMm: beamBarDiaMm,
  sumColumnMomentKNm: sumColumnMomentKNm,
  sumBeamMomentKNm: sumBeamMomentKNm,
);
