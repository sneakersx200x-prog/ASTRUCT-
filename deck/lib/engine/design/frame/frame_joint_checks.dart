// 6-8-2-3-2, printed p.6-87: the column of a frame of adequate ductility, as
// comparisons, each carrying the number it computed and the number it has to
// clear. A verdict with one number beside it is a statement; a check is two
// numbers side by side.
//
// The clause is the adequate grade's. 6-8-2-2-3 (printed 6-84) governs the
// columns of a limited frame and asks different things - stirrup spacing, not
// these four numbers - so a frame that has not declared the adequate grade is
// not asked them at all, and the row says which clause governs it instead. A
// real number on the wrong subject is worse than a number that is not there.
//
// Every input is nullable on purpose. A missing one does not become zero and
// does not become a pass: the check is `notComputed`, and its note names the
// number that is missing. The one thing this file never does is print a tick
// over a number nobody computed.

import '../seismic/seismic_engine.dart';
import 'seismic_frame_geometry.dart';
import '../../../l10n/l10n.dart';

/// What became of one comparison.
enum FrameJointCheckState {
  /// Both numbers are there and the value clears the limit.
  passed,

  /// Both numbers are there and it does not.
  failed,

  /// The clause prefers it (يفضل) rather than requires it. The number is
  /// printed and reported, and it does not fail the design: a verdict of
  /// «فشل» on a recommendation tells an engineer his design is wrong when it
  /// is not, which is worse than leaving the recommendation unmet.
  advisory,

  /// The clause does not ask this of this member - a limited frame, or a
  /// compression below 0.04 A_g f_cu. Not asked is not a pass.
  notAsked,

  /// An input the comparison needs is missing, and the note names it.
  notComputed,
}

/// One comparison of 6-8-2-3-2.
class FrameJointCheck {
  const FrameJointCheck({
    required this.key,
    required this.item,
    required this.text,
    required this.state,
    required this.note,
    this.textEn,
    this.noteEn,
    this.noteArgs = const <String>[],
    this.value,
    this.limit,
    this.unit = '',
    this.decimals = 0,
    this.clause = '6-8-2-3-2',
    this.page = 'p.6-87',
    required this.atMost,
  });

  /// The clause's sentence and its explanation, in the language the screen is
  /// being read in. The English is a twin written beside the Arabic, not a
  /// translation done when the row is drawn.
  final String? textEn;
  final String? noteEn;

  /// The numbers a note's template fills, in order. A note that is one sentence
  /// with no number in it leaves this empty; a note that says "540 against 600"
  /// carries the two numbers here and the sentence in the dictionary, so the
  /// engine holds no Arabic and the page reads the sentence in its language.
  final List<String> noteArgs;

  /// The sentence in the page's language.
  ///
  /// [text] is the dictionary's English key, not an Arabic sentence: the
  /// Arabic lives in lib/l10n.dart with every other word the page shows, so the
  /// engine carries none and the page reads the language it is drawn in. The
  /// class kept its two fields - [textEn] is still here for a caller that has
  /// its own English - but the Arabic is no longer stored in this file.
  String textIn({required bool arabic}) =>
      arabic ? tr(text) : (textEn ?? text);

  String noteIn({required bool arabic}) => arabic
      ? trf(note, noteArgs)
      : fillSlots(noteEn ?? note, noteArgs);

  /// Stable key, so a test and a screen can name the same row.
  final String key;

  /// The clause's own letter: 'أ', 'ب' or 'ج'.
  final String item;

  /// The requirement in one line.
  final String text;

  final FrameJointCheckState state;

  /// Why the state is what it is: the two numbers, or the input that is
  /// missing, or the clause that governs instead.
  final String note;

  final double? value;
  final double? limit;
  final String unit;
  final int decimals;

  /// The clause and the printed page this row comes from. The adequate grade's
  /// columns are 6-8-2-3-2 on 6-87; the limited grade's are 6-8-2-2-3 on 6-84,
  /// and a row carries its own so two clauses can never be printed under one
  /// number.
  final String clause;
  final String page;

  /// True where the clause puts a ceiling on the value rather than a floor.
  /// A stirrup spacing is a ceiling: the smaller the number the better, and a
  /// row that printed "120 ≥ 128" for a passing spacing would read backwards.
  ///
  /// It is required, not defaulted, because a default is how the two rows of
  /// 6-8-2-1 printed "250 ≥ 600" in green: both clauses read "ألا يزيد ... على",
  /// both rows were built without the field, and the default floor printed a
  /// ceiling as a floor. Every row now says which way its own clause reads.
  final bool atMost;

  bool get pass => state == FrameJointCheckState.passed;

  /// True only where both numbers are there. One number is a statement.
  bool get hasBothNumbers => value != null && limit != null;

  /// The row as the page prints it: the computed number, the relation, the
  /// limit. Empty where a number is missing, because there is nothing to
  /// compare and a relation with one side blank is a claim.
  String get valueLine {
    if (!hasBothNumbers) return '';
    // A row the clause did not ask has two numbers that are not a comparison:
    // printing them with a relation would read as a verdict nobody gave.
    if (state != FrameJointCheckState.passed &&
        state != FrameJointCheckState.failed &&
        state != FrameJointCheckState.advisory) {
      return '';
    }
    final u = unit.isEmpty ? '' : ' $unit';
    final v = value!.toStringAsFixed(decimals);
    final l = limit!.toStringAsFixed(decimals);
    // The relation is the clause's own, and it does not move with the verdict.
    // A row that printed "120 < 75" for a failed limit and "250 ≥ 600" for a
    // passing one was saying two false things: 120 is not less than 75, and 250
    // is not more than 600. The operator is what the clause asks (≤ or ≥), the
    // number on the left is the computed one, and the colour carries the
    // verdict. Flipping the operator to show a result makes every row in the
    // app read as arithmetic that does not work.
    // The operator is the clause's, and it stays the clause's: a ceiling row
    // asks for ≤, a floor row for ≥. What the row must not do is print the two
    // numbers as one sentence with that operator between them - '120 ≤ 75' is
    // false arithmetic whatever colour it carries. So the requirement and the
    // value are two cells: the clause's demand, and what the section actually
    // has. The verdict word beside them says whether the value meets it.
    final relation = atMost ? '≤' : '≥';
    return '$v$u · ${tr('required')} $relation $l$u';
  }

  /// The same line wrapped in an isolate, for a paragraph that runs right to
  /// left: without it the relation is mirrored, and "2 < 3" is printed "2 > 3".
  String get displayLine => '\u2066$valueLine\u2069';
}

/// The four rows of 6-8-2-3-2: (أ) twice, (ب), and (ج).
List<FrameJointCheck> frameJointChecks({
  required DuctilityLevel? grade,
  required double columnLeastMm,
  required double columnLargestMm,
  required double columnDepthAlongBeamMm,
  required double? largestBeamBarThroughJointMm,
  required List<double>? beamCapacitiesKNm,
  required double? columnCapacityBelowKNm,
  required double? columnCapacityAboveKNm,
  required double? axialKN,
  required double? grossAreaMm2,
  required double? fcu,
}) {
  if (grade != DuctilityLevel.adequate) {
    final why = grade == DuctilityLevel.limited
        ? 'الإطار معلن محدود المطاولة، والحاكم على أعمدة ده البند ٦-٨-٢-٢-٣ '
              '(ص.٦-٨٤)، وهو بيسأل عن مسافات الكانات مش عن الأرقام دي. '
              'مفيش رقم من طبقة تانية بيتكتب على العمود هنا.'
        : 'مستوى المطاولة مش معلن، فالبند مش موجّه للعمود ده: '
              'من غير إعلان المطاولة الكافية مفيش حكم، ومفيش تمرير بالصمت.';
    final whyEn = grade == DuctilityLevel.limited
        ? 'The frame is declared of limited ductility, and what governs its '
              'columns is clause 6-8-2-2-3 (p.6-84), which asks about stirrup '
              'spacing and not about these numbers. No number from another '
              'clause is written on the column here.'
        : 'The ductility level is not declared, so the clause does not apply to '
              'this column: without adequate ductility declared there is no '
              'verdict, and no passing by silence.';
    return [
      for (final row in _rows)
        FrameJointCheck(
          key: row.$1,
          item: row.$2,
          text: row.$3,
          atMost: row.$4,
          state: FrameJointCheckState.notAsked,
          note: why,
        ),
    ];
  }

  final out = <FrameJointCheck>[];

  // (أ), first number: the smallest side of the section.
  const leastLimitMm = 300.0;
  out.add(
    FrameJointCheck(
      key: 'a1',
      item: 'أ',
      text: 'أصغر بعد في قطاع العمود لا يقل عن ٣٠٠ مم',
      textEn: 'The least side of the column section is not less than 300 mm',
      value: columnLeastMm,
      limit: leastLimitMm,
      unit: 'mm',
      atMost: false,
      state: columnLeastMm >= leastLimitMm
          ? FrameJointCheckState.passed
          : FrameJointCheckState.failed,
      note: columnLeastMm >= leastLimitMm
          ? 'أصغر بعد ${columnLeastMm.toStringAsFixed(0)} مم يقابل الحد '
                '${leastLimitMm.toStringAsFixed(0)} مم.'
          : 'أصغر بعد ${columnLeastMm.toStringAsFixed(0)} مم أقل من '
                '${leastLimitMm.toStringAsFixed(0)} مم؛ القطاع نفسه هو الغلط، '
                'والحديد مش بيصلحه.',
      noteEn: columnLeastMm >= leastLimitMm
          ? 'The least side is ${columnLeastMm.toStringAsFixed(0)} mm against '
                'the ${leastLimitMm.toStringAsFixed(0)} mm limit.'
          : 'The least side is ${columnLeastMm.toStringAsFixed(0)} mm, under '
                'the ${leastLimitMm.toStringAsFixed(0)} mm limit: the section '
                'itself is wrong, and steel does not fix it.',
    ),
  );

  // (أ), second number: the shape of the section, not its size.
  const ratioLimit = 0.40;
  final ratio = columnLargestMm <= 0 ? null : columnLeastMm / columnLargestMm;
  out.add(
    FrameJointCheck(
      key: 'a2',
      item: 'أ',
      text: 'يفضل ألا تقل نسبة أصغر بعد إلى أكبر بعد عن ٠٫٤٠',
      textEn:
          'The ratio of the least side to the greatest is preferably not '
          'under 0.40',
      value: ratio,
      limit: ratioLimit,
      atMost: false,
      decimals: 2,
      state: ratio == null
          ? FrameJointCheckState.notComputed
          : (ratio >= ratioLimit
                ? FrameJointCheckState.passed
                : FrameJointCheckState.advisory),
      note: ratio == null
          ? 'أكبر بعد في القطاع مش مدخل، فالنسبة مش محسوبة.'
          : ratio >= ratioLimit
          ? 'النسبة ${ratio.toStringAsFixed(2)} على قطاع '
                '${columnLeastMm.toStringAsFixed(0)} × '
                '${columnLargestMm.toStringAsFixed(0)} مم مقابل '
                '${ratioLimit.toStringAsFixed(2)}؛ البند بيسأل عن النسبة مش عن '
                'المساحة، فمقطع كبير ورفيع يخالف التوصية.'
          : 'توصية: يفضل ألا تقل النسبة عن ${ratioLimit.toStringAsFixed(2)}. '
                'النسبة ${ratio.toStringAsFixed(2)} على قطاع '
                '${columnLeastMm.toStringAsFixed(0)} × '
                '${columnLargestMm.toStringAsFixed(0)} مم. البند بيقول «يفضل» '
                'مش «يجب»، فالسطر ملاحظة مش فشل.',
      noteEn: ratio == null
          ? 'The greatest side of the section is not entered, so the ratio is '
                'not computed.'
          : ratio >= ratioLimit
          ? 'The ratio is ${ratio.toStringAsFixed(2)} on a '
                '${columnLeastMm.toStringAsFixed(0)} × '
                '${columnLargestMm.toStringAsFixed(0)} mm section against '
                '${ratioLimit.toStringAsFixed(2)}. The clause asks about the '
                'ratio, not the area, so a large thin section falls short of '
                'the recommendation.'
          : 'Recommendation: the ratio is preferably not under '
                '${ratioLimit.toStringAsFixed(2)}. It is '
                '${ratio.toStringAsFixed(2)} on a '
                '${columnLeastMm.toStringAsFixed(0)} × '
                '${columnLargestMm.toStringAsFixed(0)} mm section. The clause '
                'says preferably, not shall, so this line is a note and not a '
                'failure.',
    ),
  );

  // (ب): the depth along the beam, against twenty bar diameters.
  final phi = largestBeamBarThroughJointMm;
  out.add(
    FrameJointCheck(
      key: 'b',
      item: 'ب',
      text:
          'بعد العمود في اتجاه الكمرة لا يقل عن ٢٠ مثل قطر أكبر سيخ ممتد '
          'عبر الوصلة',
      textEn:
          'The column depth along the beam is not less than twenty times the '
          'largest bar passing through the joint',
      value: columnDepthAlongBeamMm,
      limit: phi == null ? null : 20 * phi,
      atMost: false,
      unit: 'mm',
      state: phi == null
          ? FrameJointCheckState.notComputed
          : (columnDepthAlongBeamMm >= 20 * phi
                ? FrameJointCheckState.passed
                : FrameJointCheckState.failed),
      note: phi == null
          ? 'قطر أكبر سيخ ممتد عبر الوصلة مش مدخل، فالعشرين ضعف مش محسوبة.'
          : 'بعد العمود ${columnDepthAlongBeamMm.toStringAsFixed(0)} مم مقابل '
                '٢٠ × ${phi.toStringAsFixed(0)} = '
                '${(20 * phi).toStringAsFixed(0)} مم.',
      noteEn: phi == null
          ? 'The diameter of the largest bar passing through the joint is not '
                'entered, so the twenty diameters are not computed.'
          : 'The column depth is '
                '${columnDepthAlongBeamMm.toStringAsFixed(0)} mm against 20 × '
                '${phi.toStringAsFixed(0)} = '
                '${(20 * phi).toStringAsFixed(0)} mm.',
    ),
  );

  // (ج): the strong column, weak beam sum, and the compression that decides
  // whether the clause asks for it at all.
  final below = columnCapacityBelowKNm;
  final above = columnCapacityAboveKNm;
  double? sumColumn;
  String? missing;
  // A roof joint is a beam-to-column T: there is no column above it, and the
  // capacity at the joint is the column below. Zero above is that fact, not a
  // missing number - the sum is then one number, which is the whole of it.
  final roofJoint = above != null && above == 0;
  if (below == null) {
    missing = 'مقاومة العمود اللي تحت الوصلة مش محسوبة.';
  } else if (above == null) {
    missing =
        'العمود اللي فوق الوصلة مش في الموديل، فمجموع مقاومة الأعمدة عند '
        'الوصلة مش محسوب: البند بيجمع الاتنين، ورقم واحد مش مجموع.';
  } else {
    sumColumn = below + above;
  }

  JointCapacity? j;
  if (sumColumn != null) {
    j = SeismicActions.jointCapacity(
      beamCapacitiesKNm: beamCapacitiesKNm,
      sumColumnCapacitiesKNm: sumColumn,
      axialKN: axialKN,
      grossAreaMm2: grossAreaMm2,
      fcu: fcu,
    );
  }

  FrameJointCheckState state;
  String note;
  List<String> noteArgs = const <String>[];
  if (j == null) {
    state = FrameJointCheckState.notComputed;
    note = missing ??
        'The beam capacities, the axial load, the gross area or f_cu is '
            'missing, and equation [6-62] needs all four.';
  } else if (!j.required) {
    state = FrameJointCheckState.notAsked;
    note =
        'الضغط المحوري ${j.compressionRatio.toStringAsFixed(3)} من '
        'A_g f_cu، أي أقل من ٠٫٠٤: البند مش بيطلب الشرط ده هنا. '
        'ومش طلب مش تمرير.';
  } else {
    state = j.pass! ? FrameJointCheckState.passed : FrameJointCheckState.failed;
    // The roof joint's prefix is a second key, not an empty slot: an empty
    // argument leaves the Arabic sentence with a stray space and a dash, and a
    // reader cannot tell whether the sentence lost a clause or the frame has
    // no column above it.
    note = roofJoint
        ? 'Roof joint: one column below the joint, so ΣM_c = the column '
              'capacity = {0} kN·m. The axial compression {1} of A_g f_cu is '
              'above 0.04, so the condition is required: ΣM_c = {2} kN·m '
              'against 1.2 × ΣM_g = {3} kN·m.'
        : 'The axial compression {1} of A_g f_cu is above 0.04, so the '
              'condition is required: ΣM_c = {2} kN·m against '
              '1.2 × ΣM_g = {3} kN·m.';
    // The slots the sentence uses are {1}, {2} and {3} - and {0} only on a roof
    // joint - so the ratio sits at index 1 and a joint with a column above it
    // passes an empty first slot rather than shifting every number by one.
    noteArgs = <String>[
      roofJoint ? below!.toStringAsFixed(1) : '',
      j.compressionRatio.toStringAsFixed(3),
      j.sumColumnKNm.toStringAsFixed(1),
      j.requiredColumnKNm.toStringAsFixed(1),
    ];
  }
  out.add(
    FrameJointCheck(
      key: 'c',
      item: 'ج',
      text: 'ΣM_c is not less than 1.2 ΣM_g where the axial compression '
          'exceeds 0.04 A_g f_cu',
      value: j?.sumColumnKNm ?? sumColumn,
      limit: j?.requiredColumnKNm,
      atMost: false,
      unit: 'kN.m',
      decimals: 1,
      state: state,
      note: note,
      noteArgs: noteArgs,
      noteEn: j == null
          ? (below == null
                ? 'The capacity of the column below the joint is not computed.'
                : above == null
                ? 'The column above the joint is not in the model, so the sum '
                      'of the column capacities at the joint is not computed: '
                      'the clause adds the two, and one number is not a sum.'
                : 'The beam capacities, the axial load, the gross area or f_cu '
                      'is missing, and equation [6-62] needs all four.')
          : !j.required
          ? 'The axial compression is '
                '${j.compressionRatio.toStringAsFixed(3)} of A_g f_cu, under '
                '0.04: the clause does not ask for this check here. Not asked '
                'is not a pass.'
          : '${roofJoint ? "Roof joint: one column below the joint, so ΣM_c is that column's capacity. " : ""}'
                'The axial compression is '
                '${j.compressionRatio.toStringAsFixed(3)} of A_g f_cu, over '
                '0.04, so the check applies: ΣM_c = '
                '${j.sumColumnKNm.toStringAsFixed(1)} kN.m against 1.2 × ΣM_g = '
                '${j.requiredColumnKNm.toStringAsFixed(1)} kN.m.',
    ),
  );

  return out;
}

/// The rows in order, before any number: the keys, the letters, and the
/// sentence in both languages.
const List<(String, String, String, bool)> _rows = [
  (
    'a1',
    'أ',
    'The least side of the column section is not less than 300 mm',
    false,
  ),
  (
    'a2',
    'أ',
    'The ratio of the least side to the greatest is preferably not less than 0.40',
    false,
  ),
  (
    'b',
    'ب',
    'The column depth along the beam is not less than twenty times the '
        'largest bar',
    false,
  ),
  (
    'c',
    'ج',
    'ΣM_c is not less than 1.2 ΣM_g where the axial compression exceeds '
        '0.04 A_g f_cu',
    false,
  ),
];

/// The failed rows, in the order the clause prints them. Empty means nothing
/// this clause asks of this frame failed - which is not the same as the frame
/// passing, because a row that was not asked and a row that could not be
/// computed are both absent from here.
/// 6-8-2-1, printed p.6-81: the two conditions on the frame's own geometry, in
/// the plan, before any steel is chosen.
///
/// The page prints them as what the members of a seismic-resisting frame must
/// satisfy:
///   أ. «ألا تزيد المسافة بين محور الكمرة ومنتصف قطاع العمود في المسقط الأفقي
///      على ربع بُعد العمود مقاسًا في الاتجاه العمودي على محور الكمرة كما هو
///      موضح بشكل (٣٦-٦)»
///   ب. «ألا يزيد عرض الكمرة على الأقل من: عرض العمود + عمق الكمرة، أو ضعف عرض
///      العمود»
/// with figure (6-36) on p.6-82 showing the beam axis and the column axis in
/// plan and marking the column dimension measured perpendicular to the beam.
///
/// Both are geometry the model has, except the offset in (أ): a portal frame is
/// drawn on one centre line, so the distance between the beam axis and the
/// centre of the column section is a number nobody has entered. It is asked for
/// and never assumed zero - a zero offset passes the check, and a check that
/// passes because its input was missing is the defect this file exists to
/// prevent. Until it is entered the row says which number is missing.
List<FrameJointCheck> frameElementChecks({
  required DuctilityLevel? grade,
  required double beamWidthMm,
  required double beamDepthMm,
  required double columnWidthMm,
  required double? beamAxisOffsetMm,
}) {
  const String clause = '6-8-2-1';
  const String page = 'p.6-81';

  if (grade == null) {
    const why =
        'The frame is not declared seismic-resisting, so clause 6-8-2-1 does not '
        'apply to it: without a ductility grade there is no verdict on its '
        'geometry, and no passing by silence.';
    return [
      for (final row in const [
        (
          'g1',
          'أ',
          'The beam axis to the column centre ≤ a quarter of the column dimension',
          true,
        ),
        (
          'g2',
          'ب',
          'The beam width ≤ the smaller of column width + beam depth, or twice the column width',
          true,
        ),
      ])
        FrameJointCheck(
          key: row.$1,
          item: row.$2,
          text: row.$3,
          atMost: row.$4,
          state: FrameJointCheckState.notAsked,
          note: why,
          clause: clause,
          page: page,
        ),
    ];
  }

  // The clause has one owner: lib/seismic_frame_geometry.dart computes both
  // limits, and this file only puts them in the shape the screen prints. A
  // second copy of the arithmetic here would be a second answer to one clause.
  final offset = seismicFrameOffset(
    offsetMm: beamAxisOffsetMm,
    columnWidthMm: columnWidthMm,
  );
  final width = seismicFrameWidth(
    beamWidthMm: beamWidthMm,
    beamDepthMm: beamDepthMm,
    columnWidthMm: columnWidthMm,
    alongX: true,
  );
  return [
    FrameJointCheck(
      key: 'g1',
      item: 'أ',
      text: 'The beam axis to the centre of the column section ≤ a quarter '
          'of the column dimension, measured perpendicular to the beam axis',
      value: beamAxisOffsetMm,
      limit: offset.limitMm,
      unit: 'mm',
      atMost: true,
      state: beamAxisOffsetMm == null
          ? FrameJointCheckState.notComputed
          : (offset.ok
                ? FrameJointCheckState.passed
                : FrameJointCheckState.failed),
      note: offset.note,
      noteEn: offset.noteEn,
      noteArgs: offset.noteArgs,
      clause: clause,
      page: page,
    ),
    FrameJointCheck(
      key: 'g2',
      item: 'ب',
      text: 'The beam width ≤ the smaller of (column width + beam depth) and '
          'twice the column width',
      value: beamWidthMm,
      limit: width.limitMm,
      unit: 'mm',
      atMost: true,
      state: width.ok
          ? FrameJointCheckState.passed
          : FrameJointCheckState.failed,
      note: width.note,
      noteEn: width.noteEn,
      noteArgs: width.noteArgs,
      clause: clause,
      page: page,
    ),
  ];
}

List<FrameJointCheck> frameJointFailures(List<FrameJointCheck> checks) =>
    checks.where((c) => c.state == FrameJointCheckState.failed).toList();

// ---------------------------------------------------------------------------
// 6-8-2-2-3, printed p.6-84: the column of a frame of LIMITED ductility.
//
// Item (أ) is the spacing in the critical region, and s_o is the smallest of
// four numbers. Two of them are not a fixed multiple of the bar: the page
// prints 8 d_b for steel of f_y = 420 N/mm2 and 6 d_b for steel of f_y = 500,
// and prints nothing for any other grade. So the row is `notComputed` on a 400
// steel with that reason - a build that picked one of the two for a 400 bar
// would be putting a number the page prints for another steel on this one.
//
// The rest of the height takes twice s_o and never more than 200 mm, which is
// its own row because it is its own number.

/// The two rows of 6-8-2-2-3: (أ) the spacing at the critical region and over
/// the rest of the height, and (ب) the bars a face.
List<FrameJointCheck> limitedColumnChecks({
  required DuctilityLevel? grade,
  required double fyColumn,
  required double smallestColumnBarMm,
  required double stirrupDiaMm,
  required double leastSectionMm,
  required int barsPerFace,
  required double? providedSpacingMm,
}) {
  const String clause = '6-8-2-2-3';
  const String page = 'p.6-84';

  if (grade != DuctilityLevel.limited) {
    final why = grade == DuctilityLevel.adequate
        ? 'الإطار معلن كافي المطاولة، والحاكم على أعمدته البند ٦-٨-٢-٣-٢ '
              '(ص.٦-٨٧)، ومسافات كاناته أوسع: ٨d_b و٢٤d_b ونصف البعد و١٥٠ مم '
              'من غير شرط على إجهاد الخضوع.'
        : 'مستوى المطاولة مش معلن، فالبند مش موجّه للعمود ده.';
    final whyEn = grade == DuctilityLevel.adequate
        ? 'The frame is declared of adequate ductility, and its columns are '
              'governed by clause 6-8-2-3-2 (p.6-87), whose stirrup spacings '
              'are wider: 8 d_b, 24 d_b, half the least dimension and 150 mm, '
              'with no condition on the yield stress.'
        : 'The ductility level is not declared, so the clause does not apply to '
              'this column.';
    return [
      FrameJointCheck(
        key: 'so',
        item: 'أ',
        text: 'المسافة بين الكانات في المناطق الحرجة ≤ s_o',
        textEn: 'Stirrup spacing in the critical regions ≤ s_o',
        atMost: true,
        state: FrameJointCheckState.notAsked,
        note: why,
        clause: clause,
        page: page,
      ),
      FrameJointCheck(
        key: 'soRest',
        item: 'أ',
        text: 'المسافة في باقي ارتفاع العمود ≤ ٢s_o وبحد أقصى ٢٠٠ مم',
        textEn:
            'Spacing over the rest of the column height ≤ 2 s_o, and not more '
            'than 200 mm',
        atMost: true,
        state: FrameJointCheckState.notAsked,
        note: why,
        noteEn: whyEn,
        clause: clause,
        page: page,
      ),
      FrameJointCheck(
        key: 'faces',
        item: 'ب',
        text: 'ثلاثة أسياة طولية على الأقل في كل وجه من أوجه العمود',
        textEn: 'At least three longitudinal bars on every face of the column',
        atMost: false,
        state: FrameJointCheckState.notAsked,
        note: why,
        noteEn: whyEn,
        clause: clause,
        page: page,
      ),
    ];
  }

  // The bar row of s_o, and the grade it needs.
  double? barRow;
  String? barNote;
  String? barNoteEn;
  if ((fyColumn - 420).abs() < 1e-6) {
    barRow = 8 * smallestColumnBarMm;
    barNote =
        '٨ × ${smallestColumnBarMm.toStringAsFixed(0)} = '
        '${barRow.toStringAsFixed(0)} مم لصلب ٤٢٠';
    barNoteEn =
        '8 × ${smallestColumnBarMm.toStringAsFixed(0)} = '
        '${barRow.toStringAsFixed(0)} mm for 420 steel';
  } else if ((fyColumn - 500).abs() < 1e-6) {
    barRow = 6 * smallestColumnBarMm;
    barNote =
        '٦ × ${smallestColumnBarMm.toStringAsFixed(0)} = '
        '${barRow.toStringAsFixed(0)} مم لصلب ٥٠٠';
    barNoteEn =
        '6 × ${smallestColumnBarMm.toStringAsFixed(0)} = '
        '${barRow.toStringAsFixed(0)} mm for 500 steel';
  } else {
    barNote =
        'الصفحة بتطبع ٨d_b لصلب إجهاد خضوعه ٤٢٠ ن/مم² و٦d_b لصلب ٥٠٠، '
        'ومفيش صف لـ${fyColumn.toStringAsFixed(0)} ن/مم² — فـ s_o مش محسوبة.';
    barNoteEn =
        'The page prints 8 d_b for 420 N/mm² steel and 6 d_b for 500, and it '
        'has no row for ${fyColumn.toStringAsFixed(0)} N/mm², so s_o is not '
        'computed.';
  }

  final parts = <String>[
    barNote,
    '٢٤ × ${stirrupDiaMm.toStringAsFixed(0)} = '
        '${(24 * stirrupDiaMm).toStringAsFixed(0)} مم لكانة العمود',
    'نصف أصغر بعد = ${(leastSectionMm / 2).toStringAsFixed(0)} مم',
    '١٥٠ مم',
  ];
  final partsEn = <String>[
    barNoteEn,
    '24 × ${stirrupDiaMm.toStringAsFixed(0)} = '
        '${(24 * stirrupDiaMm).toStringAsFixed(0)} mm for the column stirrup',
    'half the least dimension = ${(leastSectionMm / 2).toStringAsFixed(0)} mm',
    '150 mm',
  ];
  final so = barRow == null
      ? null
      : [
          barRow,
          24 * stirrupDiaMm,
          leastSectionMm / 2,
          150.0,
        ].reduce((a, b) => a < b ? a : b);

  final restLimit = so == null ? null : (2 * so > 200 ? 200.0 : 2 * so);

  FrameJointCheckState stateOf(double? limit) {
    if (limit == null || providedSpacingMm == null) {
      return FrameJointCheckState.notComputed;
    }
    return providedSpacingMm <= limit + 1e-9
        ? FrameJointCheckState.passed
        : FrameJointCheckState.failed;
  }

  const int facesMin = 3;

  final noteCommon = 's_o = الأصغر من: ${parts.join('، ')}.';
  final noteCommonEn = 's_o is the least of: ${partsEn.join(', ')}.';

  return [
    FrameJointCheck(
      key: 'so',
      item: 'أ',
      text: 'المسافة بين الكانات في المناطق الحرجة ≤ s_o',
      textEn: 'Stirrup spacing in the critical regions ≤ s_o',
      value: providedSpacingMm,
      limit: so,
      unit: 'mm',
      atMost: true,
      state: stateOf(so),
      note: so == null
          ? parts.first
          : providedSpacingMm == null
          ? '$noteCommon مسافة الكانات المدخلة ناقصة، فمفيش مقارنة.'
          : '$noteCommon المسافة المدخلة '
                '${providedSpacingMm.toStringAsFixed(0)} مم.',
      noteEn: so == null
          ? partsEn.first
          : providedSpacingMm == null
          ? '$noteCommonEn The spacing entered is missing, so nothing is '
                'compared.'
          : '$noteCommonEn The spacing entered is '
                '${providedSpacingMm.toStringAsFixed(0)} mm.',
      clause: clause,
      page: page,
    ),
    FrameJointCheck(
      key: 'soRest',
      item: 'أ',
      text: 'المسافة في باقي ارتفاع العمود ≤ ٢s_o وبحد أقصى ٢٠٠ مم',
      textEn:
          'Spacing over the rest of the column height ≤ 2 s_o, and not more '
          'than 200 mm',
      value: providedSpacingMm,
      limit: restLimit,
      unit: 'mm',
      atMost: true,
      state: stateOf(restLimit),
      note: restLimit == null
          ? 'الحد في باقي الارتفاع مبني على s_o، وs_o مش محسوبة.'
          : '٢s_o = ${(2 * so!).toStringAsFixed(0)} مم، والحد ٢٠٠ مم، '
                'فالحاكم ${restLimit.toStringAsFixed(0)} مم.',
      noteEn: restLimit == null
          ? 'The limit over the rest of the height is built on s_o, and s_o is '
                'not computed.'
          : '2 s_o = ${(2 * so!).toStringAsFixed(0)} mm and the limit is '
                '200 mm, so the governing value is '
                '${restLimit.toStringAsFixed(0)} mm.',
      clause: clause,
      page: page,
    ),
    FrameJointCheck(
      key: 'faces',
      item: 'ب',
      text: 'ثلاثة أسياة طولية على الأقل في كل وجه من أوجه العمود',
      textEn: 'At least three longitudinal bars on every face of the column',
      value: barsPerFace.toDouble(),
      limit: facesMin.toDouble(),
      atMost: false,
      state: barsPerFace >= facesMin
          ? FrameJointCheckState.passed
          : FrameJointCheckState.failed,
      note: 'الأوجه فيها $barsPerFace سيخ، والحد ٣.',
      noteEn: 'Each face carries $barsPerFace bars, and the limit is 3.',
      clause: clause,
      page: page,
    ),
  ];
}
