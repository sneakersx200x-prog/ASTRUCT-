// ---------------------------------------------------------------------------
// The checks of clause 6-2-1-2-3 «التسليح», as rows, off the panel's design.
//
// The design already computes the numbers this clause asks for; what was
// missing is the step that turns them into a check the screens read. A panel
// 180 mm thick was designed, its top mesh was computed, and no row carried it -
// so the slab read green while it had no top mesh at all.
//
// Every function here is named after the item it applies, carries the page the
// item is printed on, and takes the number the design already holds rather than
// recomputing it. The item texts are quoted from the project's own page reads:
// `specs/findings.md` #31 (item 9), and the same register's rows for the items
// that follow.
// ---------------------------------------------------------------------------

import 'package:astruct/l10n/l10n.dart';

import '../../input/tools/development_length.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';
import 'slab_deflection_check.dart';
import 'slab_detailing.dart';
import 'slab_top_mesh.dart';
import 'slab_schedule.dart';
import 'slab_two_way.dart';

const String kSlabDirectionLong = 'the long direction';
const String kSlabDirectionShort = 'the short direction';
const String kTopMeshNotApplicable =
    'the clause reaches slabs thicker than 160 mm, and this one is {0} mm, so '
    'no top mesh is asked for';
const String kTopMeshPass =
    '{0} mm2/m of top mesh against the {1} mm2/m the clause asks in the {2} '
    '(thickness {3} mm > 160)';
const String kTopMeshFail =
    'the panel is {0} mm thick, so item 9 asks for {1} mm2/m of top mesh in the '
    '{2}, and the design places {3} mm2/m.';
const String kTopMeshGovernsShare =
    'The 20 per cent share governs: 20 per cent of the {0} mm2/m main steel is '
    '{1} mm2/m, and the floor is {2} mm2/m';
const String kTopMeshGovernsFloor =
    'The five 8 bars a metre floor governs: 20 per cent of the {0} mm2/m main '
    'steel is {1} mm2/m, and the floor is {2} mm2/m';

/// Item 9 of 6-2-1-2-3, printed 6-7 (PDF 198):
///
///   «يجب وضع شبكة علوية في البلاطات ذات سمك أكبر من ١٦٠ مم لا تقل عن ٢٠٪ من
///    التسليح الرئيسي في كل اتجاه وبحد أدنى ٥ أسياخ ٨ مم/م.»
///
/// Read at 400 dpi (slab_top_mesh.dart's own header carries the reading), and
/// recorded in `specs/findings.md` #31. The clause has two floors in one
/// sentence - a fifth of the main steel in each direction, and five 8 mm bars a
/// metre - and the greater of the two is what the mesh has to be.
///
/// [providedMm2PerM] is what the design actually places as a top mesh in that
/// direction. It is a parameter and not a lookup on purpose: the schedule is
/// what places bars, and a check that read its own number could not say what
/// the drawing will carry. Zero means nothing is placed, which is the state
/// that made this row worth writing.
Check slabTopMeshCheck({
  required String direction,
  required double thicknessMm,
  required SlabTopMeshRequirement requirement,
  required double providedMm2PerM,
  String elementId = '',
}) {
  final String dir = direction == 'long' ? 'long' : 'short';
  // The direction as a key, not as an Arabic word in this file: the engine
  // holds no Arabic, and a ternary between two Arabic words is still Arabic in
  // the engine. The dictionary carries both words.
  final String dirKey = dir == 'long' ? kSlabDirectionLong : kSlabDirectionShort;
  // The name is a whole string per direction, not one string with the direction
  // inside it: a key the dictionary can hold. A name with a variable in it is a
  // name the Arabic screen prints in English.
  final String nameKey = dir == 'long'
      ? 'Top mesh, long direction, item 9 of 6-2-1-2-3'
      : 'Top mesh, short direction, item 9 of 6-2-1-2-3';
  const SourceRef source = SourceRef.code(
    '6-2-1-2-3 item 9',
    page: '6-7',
    note: 'read at 400 dpi from PDF 198; recorded in specs/findings.md #31',
  );

  if (!requirement.applies) {
    return Check(
      id: 'top_mesh_$dir',
      elementId: elementId,
      nameKey: nameKey,
      verdict: CheckVerdict.notApplicable,
      source: source,
      value: thicknessMm,
      limit: kSlabTopMeshThicknessMm,
      unit: 'mm',
      atMost: false,
      // A key with its slot, not a pair of sentences: the English and the
      // Arabic were two hand-kept copies of one sentence, and the row reads it
      // in the page's language from one entry. The Arabic is the one `arf`
      // already resolved, so nothing new is written here.
      noteKey: kTopMeshNotApplicable,
      noteArgs: <String>[_mm(thicknessMm)],
      evidence: CheckEvidence.code,
    );
  }

  final double required = requirement.requiredMm2PerM;
  final bool ok = providedMm2PerM + 1e-6 >= required;
  return Check(
    id: 'top_mesh_$dir',
    elementId: elementId,
    nameKey: nameKey,
    verdict: ok ? CheckVerdict.pass : CheckVerdict.fail,
    source: source,
    value: providedMm2PerM,
    limit: required,
    unit: 'mm²/m',
    atMost: false,
    noteEn: ok
        ? '${_mm(providedMm2PerM)} mm²/m of top mesh against the ${_mm(required)} mm²/m '
            'the clause asks in the $dir direction (thickness ${_mm(thicknessMm)} mm > 160)'
        : 'the panel is ${_mm(thicknessMm)} mm thick, so item 9 asks for '
            '${_mm(required)} mm²/m of top mesh in the $dir direction, and the design '
            'places ${_mm(providedMm2PerM)} mm²/m. ${requirement.fractionGoverns ? 'The 20 % share governs' : 'The 5 phi 8 a metre floor governs'}: '
            '20 % of the ${_mm(requirement.mainMm2PerM)} mm²/m main steel is '
            '${_mm(requirement.fractionMm2PerM)} mm²/m, and the floor is '
            '${_mm(requirement.floorMm2PerM)} mm²/m',
    noteAr: ok
        ? arf(kTopMeshPass, <String>[
            _mm(providedMm2PerM),
            _mm(required),
            arf(dirKey, const <String>[]),
            _mm(thicknessMm),
          ])
        : '${arf(kTopMeshFail, <String>[
            _mm(thicknessMm),
            _mm(required),
            arf(dirKey, const <String>[]),
            _mm(providedMm2PerM),
          ])} '
            '${arf(
              requirement.fractionGoverns
                  ? kTopMeshGovernsShare
                  : kTopMeshGovernsFloor,
              <String>[
                _mm(requirement.mainMm2PerM),
                _mm(requirement.fractionMm2PerM),
                _mm(requirement.floorMm2PerM),
              ],
            )}',
    evidence: CheckEvidence.code,
  );
}


/// Item 5 of 6-2-1-2-3, printed 6-7 (PDF 198):
///
///   «ألا تقل مساحة مقطع أسياخ التسليح السفلية والممتدة إلى الركائز عن ثلث
///    مساحة مقطع التسليح الموجب المستعمل في منتصف البحر.»
///
/// Recorded in `specs/findings.md` #32. The clause is a floor under what may
/// stop short of a support, and it exists because the item above it lets half
/// the main steel be curtailed: a bar that is cut leaves the support, and this
/// is how much has to stay.
///
/// [atSupportsMm2PerM] is the area of bottom steel that reaches the support.
/// The schedule as it stands carries the whole bottom mat through - a bottom
/// bar is `span + 2 x 0.75 Ld`, hooked at both ends - so the number is the
/// positive area itself and the row passes. That is the honest reading of the
/// drawing, not a pass written by hand: the day a curtailment is added, this
/// row is what refuses a cut that leaves less than a third.
Check slabBottomAtSupportsCheck({
  required String direction,
  required double positiveMm2PerM,
  required double atSupportsMm2PerM,
  String elementId = '',
}) {
  final String dir = direction == 'long' ? 'long' : 'short';
  final String dirAr = dir == 'long' ? 'الطويل' : 'القصير';
  final double third = positiveMm2PerM / 3;
  final bool ok = atSupportsMm2PerM + 1e-6 >= third;
  return Check(
    id: 'bottom_at_supports_$dir',
    elementId: elementId,
    nameKey: dir == 'long'
        ? 'Bottom steel reaching the supports, long direction, item 5 of 6-2-1-2-3'
        : 'Bottom steel reaching the supports, short direction, item 5 of 6-2-1-2-3',
    verdict: ok ? CheckVerdict.pass : CheckVerdict.fail,
    source: const SourceRef.code(
      '6-2-1-2-3 item 5',
      page: '6-7',
      note: 'read from PDF 198; recorded in specs/findings.md #32',
    ),
    value: atSupportsMm2PerM,
    limit: third,
    provided: atSupportsMm2PerM,
    requirement: third,
    unit: 'mm²/m',
    noteEn: ok
        ? '${_mm(atSupportsMm2PerM)} mm²/m of bottom steel reaches the supports in the $dir direction '
            'against the ${_mm(third)} mm²/m floor: a third of the '
            '${_mm(positiveMm2PerM)} mm²/m positive steel at midspan'
        : 'only ${_mm(atSupportsMm2PerM)} mm²/m of bottom steel reaches the supports in the $dir direction, '
            'and the clause asks for a third of the ${_mm(positiveMm2PerM)} mm²/m '
            'positive steel at midspan, which is ${_mm(third)} mm²/m',
    noteAr: ok
        ? '${_mm(atSupportsMm2PerM)} مم²/م حديد سفلي واصل للركائز في الاتجاه \u2066$dirAr\u2069 مقابل أرضية '
            '${_mm(third)} مم²/م: ثلث الحديد الموجب ${_mm(positiveMm2PerM)} مم²/م في منتصف البحر'
        : 'واصل للركائز في الاتجاه \u2066$dirAr\u2069 ${_mm(atSupportsMm2PerM)} مم²/م بس، والبند بيطلب ثلث الحديد '
            'الموجب ${_mm(positiveMm2PerM)} مم²/م في منتصف البحر، يعني ${_mm(third)} مم²/م',
    evidence: CheckEvidence.code,
  );
}


/// The sentences of item أ of 6-2-1-3-4, as keys: the engine holds no Arabic.
///
/// The notes were written inline in Arabic first, and the guard that keeps the
/// engine free of it counted three more lines than the file is allowed - which
/// is the guard doing its job. The Arabic lives in the dictionary, and the row
/// reads it through `arf`.
const String kSlabSpacingPass =
    'the widest spacing between the main bars in the moment regions is {0} mm, '
    'against the {1} mm the clause allows';
const String kSlabSpacingFail =
    'the main bars are {0} mm apart in the moment regions, and the clause '
    'allows {1} mm';
const String kSlabNoBars = 'the design chose no bars, so there is no spacing '
    'to judge';
const String kSlabSharePass =
    'the secondary direction carries {0} mm2 a metre against {1} mm2 a metre '
    'in the main one, a share of {2} per cent against the quarter the clause '
    'asks for';
const String kSlabShareFail =
    'the secondary direction carries only {0} mm2 a metre against {1} mm2 a '
    'metre in the main one, {2} per cent where the clause asks for a quarter';
const String kSlabOneDirectionEmpty =
    'one direction has no steel in the design, so there is no ratio between '
    'the two to judge';
const String kSlabCountPass =
    '{0} bars a metre at the widest spacing, against the five the clause asks '
    'for - the same limit as the {1} mm, stated as a count';
const String kSlabCountFail =
    '{0} bars a metre at the widest spacing, and the clause asks for five - '
    'the same limit as the {1} mm, stated as a count';
const String kSlabBarRefusal =
    'the schedule cannot build one of the areas at a spacing a slab bar may be '
    'called at: it needs {0} mm2/m, the largest bar at the tightest legal '
    'spacing provides {1} mm2/m, a shortfall of {2} mm2/m';
const String kSlabBarLine =
    '{0} mm2/m needed, {1} chosen, {2} mm2/m provided';
const String kSlabNoBarsChosen =
    'the design chose no bars, so there is no bar to print';
const String kSlabNoBarsCount =
    'the design chose no bars, so there is no count to judge';

/// Item أ of 6-2-1-3-4, printed p.6-9 (PDF 200): the largest spacing between
/// the main bars in the moment regions does not exceed 200 mm.
///
/// The page card prints this through `slabDetailing`, and the verification tab
/// had no row for it at all: a panel whose bars are drawn at 250 mm read green
/// in the tab, and the one place the limit lived was a card the reader has to
/// already be on. The number is the bars the design chose, not the area it
/// needs - an area says nothing about how it is arranged.
///
/// The same limit is item 4 of 6-2-1-2-3 (p.6-7) for the solid slab, and item
/// أ of 6-2-1-3-4 (p.6-9) for the two-way one. This design is the two-way one,
/// so the row cites the clause the page already cites for it.
Check slabMainSpacingCheck({
  required double spacingShortMm,
  required double spacingLongMm,
  String elementId = '',
}) {
  const SourceRef source = SourceRef.code(
    '6-2-1-3-4 item a',
    page: '6-9',
    note: 'the same 200 mm is item 4 of 6-2-1-2-3, p.6-7, for a solid slab',
  );
  const String nameKey =
      'Largest main-bar spacing in the moment regions, item a of 6-2-1-3-4';
  if (spacingShortMm <= 0 && spacingLongMm <= 0) {
    return Check(
      id: 'two_way_max_spacing',
      elementId: elementId,
      nameKey: nameKey,
      verdict: CheckVerdict.notComputed,
      source: source,
      atMost: true,
      noteKey: kSlabNoBars,
    );
  }
  final double widest =
      spacingShortMm > spacingLongMm ? spacingShortMm : spacingLongMm;
  final bool ok = widest <= kSlabMainBarSpacingMaxMm + 1e-9;
  return Check(
    id: 'two_way_max_spacing',
    elementId: elementId,
    nameKey: nameKey,
    verdict: ok ? CheckVerdict.pass : CheckVerdict.fail,
    source: source,
    value: widest,
    limit: kSlabMainBarSpacingMaxMm,
    unit: 'mm',
    atMost: true,
    noteEn: enf(ok ? kSlabSpacingPass : kSlabSpacingFail, <String>[
      _mm(widest),
      _mm(kSlabMainBarSpacingMaxMm),
    ]),
    noteAr: arf(ok ? kSlabSpacingPass : kSlabSpacingFail, <String>[
      _mm(widest),
      _mm(kSlabMainBarSpacingMaxMm),
    ]),
    evidence: CheckEvidence.code,
  );
}

/// The bar the app chose for each of the four areas, and what it provides.
///
/// The design computes four areas and `chooseBar` turns each into a diameter
/// and a spacing; without this row the tab judged the areas and never said
/// which bar carries them - and a panel whose area the schedule cannot build at
/// a legal spacing had an empty bar list and no line anywhere saying why. The
/// row prints the rule it chose by, area against bar against provided, and a
/// refusal prints its shortfall.
Check slabBarChoiceCheck({
  required List<double> requiredAreasMm2PerM,
  required List<BarLine> bars,
  required SlabBarChoice? refusal,
  String elementId = '',
}) {
  const SourceRef source = SourceRef.code(
    '6-2-1-2-3',
    page: '6-6',
    note: 'the bar is chosen from the area by the same rule the sheet uses: '
        'the diameter that lands the area on a 5 mm spacing grid, never above '
        '200 mm, never below 75',
  );
  const String nameKey = 'The bar chosen for each area, and what it provides';
  final List<String> lines = <String>[];
  final List<String> linesAr = <String>[];
  for (int k = 0; k < requiredAreasMm2PerM.length && k < bars.length; k++) {
    final List<String> args = <String>[
      _mm(requiredAreasMm2PerM[k]),
      bars[k].call,
      _mm(bars[k].providedMm2),
    ];
    lines.add(enf(kSlabBarLine, args));
    linesAr.add(arf(kSlabBarLine, args));
  }
  if (refusal != null) {
    return Check(
      id: 'bar_choice',
      elementId: elementId,
      nameKey: nameKey,
      verdict: CheckVerdict.fail,
      source: source,
      value: refusal.maxProvidedMm2,
      limit: refusal.requiredMm2,
      unit: 'mm2/m',
      atMost: false,
      noteEn: enf(kSlabBarRefusal, <String>[
        _mm(refusal.requiredMm2),
        _mm(refusal.maxProvidedMm2),
        _mm(refusal.shortfallMm2),
      ]),
      noteAr: arf(kSlabBarRefusal, <String>[
        _mm(refusal.requiredMm2),
        _mm(refusal.maxProvidedMm2),
        _mm(refusal.shortfallMm2),
      ]),
      evidence: CheckEvidence.code,
    );
  }
  return Check(
    id: 'bar_choice',
    elementId: elementId,
    nameKey: nameKey,
    verdict: lines.isEmpty ? CheckVerdict.notComputed : CheckVerdict.pass,
    source: source,
    atMost: false,
    noteEn: lines.isEmpty
        ? enf(kSlabNoBarsChosen, const <String>[])
        : lines.join('; '),
    noteAr: linesAr.isEmpty
        ? arf(kSlabNoBarsChosen, const <String>[])
        : linesAr.join('; '),
    evidence: CheckEvidence.code,
  );
}

/// Item أ of 6-2-1-3-4, printed p.6-9 (PDF 200): the steel in the secondary
/// direction is at least a quarter of the main direction's.
///
/// The clause names a ratio between the two directions, not a floor under each:
/// the weaker direction is measured against the stronger one, so a panel that
/// put half its steel in the long direction fails here even though both areas
/// clear the minimum.
Check slabSecondaryShareCheck({
  required double shortMm2PerM,
  required double longMm2PerM,
  String elementId = '',
}) {
  const SourceRef source = SourceRef.code('6-2-1-3-4 item a', page: '6-9');
  const String nameKey =
      'Secondary steel against the main direction, item a of 6-2-1-3-4';
  if (shortMm2PerM <= 0 || longMm2PerM <= 0) {
    return Check(
      id: 'secondary_share',
      elementId: elementId,
      nameKey: nameKey,
      verdict: CheckVerdict.notComputed,
      source: source,
      atMost: false,
      noteKey: kSlabOneDirectionEmpty,
    );
  }
  final bool shortIsMain = shortMm2PerM >= longMm2PerM;
  final double main = shortIsMain ? shortMm2PerM : longMm2PerM;
  final double secondary = shortIsMain ? longMm2PerM : shortMm2PerM;
  final double share = secondary / main;
  final bool ok = share + 1e-9 >= kSlabSecondaryShareMin;
  return Check(
    id: 'secondary_share',
    elementId: elementId,
    nameKey: nameKey,
    verdict: ok ? CheckVerdict.pass : CheckVerdict.fail,
    source: source,
    value: share,
    limit: kSlabSecondaryShareMin,
    atMost: false,
    noteEn: enf(ok ? kSlabSharePass : kSlabShareFail, <String>[
      _mm(secondary),
      _mm(main),
      (share * 100).toStringAsFixed(0),
    ]),
    noteAr: arf(ok ? kSlabSharePass : kSlabShareFail, <String>[
      _mm(secondary),
      _mm(main),
      (share * 100).toStringAsFixed(0),
    ]),
    evidence: CheckEvidence.code,
  );
}

/// Item أ of 6-2-1-3-4, printed p.6-9 (PDF 200): at least five bars a metre in
/// the moment regions.
///
/// It is the 200 mm of the spacing row stated as a count - 1000 / 200 is
/// exactly five - and the row says so in its note, so a reader who sees two
/// rows does not go looking for a second condition that is not there.
Check slabMainBarCountCheck({
  required double spacingShortMm,
  required double spacingLongMm,
  String elementId = '',
}) {
  const SourceRef source = SourceRef.code('6-2-1-3-4 item a', page: '6-9');
  const String nameKey =
      'Bars per metre in the moment regions, item a of 6-2-1-3-4';
  if (spacingShortMm <= 0 && spacingLongMm <= 0) {
    return Check(
      id: 'main_bar_count',
      elementId: elementId,
      nameKey: nameKey,
      verdict: CheckVerdict.notComputed,
      source: source,
      atMost: false,
      noteKey: kSlabNoBarsCount,
    );
  }
  final double widest =
      spacingShortMm > spacingLongMm ? spacingShortMm : spacingLongMm;
  final double count = widest > 0 ? 1000 / widest : 0;
  final bool ok = count + 1e-9 >= kSlabMainBarCountMin;
  return Check(
    id: 'main_bar_count',
    elementId: elementId,
    nameKey: nameKey,
    verdict: ok ? CheckVerdict.pass : CheckVerdict.fail,
    source: source,
    value: count,
    limit: kSlabMainBarCountMin,
    unit: '/m',
    atMost: false,
    noteEn: enf(ok ? kSlabCountPass : kSlabCountFail, <String>[
      count.toStringAsFixed(1),
      _mm(kSlabMainBarSpacingMaxMm),
    ]),
    noteAr: arf(ok ? kSlabCountPass : kSlabCountFail, <String>[
      count.toStringAsFixed(1),
      _mm(kSlabMainBarSpacingMaxMm),
    ]),
    evidence: CheckEvidence.code,
  );
}

/// Item 3 of 6-2-1-2-3, printed 6-7 (PDF 198):
///
///   «يمكن أن يكمس نصف التسليح الرئيسي عند خمس البحر الخالص من وجه الركائز…
///    ويمتد في البحر المجاور إلى مسافة تساوي ربع أكبر البحرين»، بشرط ألا يزيد
///    فرق أطوال البحرين على ٢٠٪ وظروف تحميل عادية.
///
/// Recorded in `specs/findings.md` #33. The item PERMITS a curtailment; it does
/// not require one, and the app as it stands draws the whole bottom mat
/// through. So the row's honest state today is NOT APPLICABLE - nothing is cut -
/// and the function is here so that the day a curtailment is drawn, the three
/// conditions are already written and refuse a cut the page does not allow.
///
/// The three conditions the page prints:
///  * the cut is at a fifth of the CLEAR span from the face of the support;
///  * the bar runs on into the adjacent span for a quarter of the larger of the
///    two spans;
///  * the two spans differ by no more than 20 %, and the loading is ordinary.
///
/// A curtailment that breaks any of them is a FAIL with the number that broke.
Check slabCurtailmentCheck({
  required double clearSpanMm,

  /// The span of the panel beside this one **in the direction of the cut**.
  /// Null when there is no panel there: an edge bay has no adjacent span, and
  /// that is not a difference of zero per cent - it is nothing to compare, and
  /// the row says so instead of dividing by it.
  required double? adjacentSpanMm,
  required double cutFromSupportFaceMm,
  required double extensionIntoAdjacentMm,
  required double curtailedFraction,
  bool ordinaryLoading = true,
  String elementId = '',
}) {
  const SourceRef source = SourceRef.code(
    '6-2-1-2-3 item 3',
    page: '6-7',
    note: 'read from PDF 198; recorded in specs/findings.md #33',
  );

  final double? adjacent = adjacentSpanMm;
  final double fifth = clearSpanMm / 5;
  final double quarter =
      (clearSpanMm > (adjacent ?? 0) ? clearSpanMm : (adjacent ?? 0)) / 4;
  final double spanGap = adjacent == null || clearSpanMm <= 0
      ? double.infinity
      : (clearSpanMm - adjacent).abs() / clearSpanMm;

  // Nothing is cut today, and that is not the same answer on every panel. The
  // item permits a cut only while the two spans differ by no more than 20 %, so
  // a panel outside that limit has a decision on it - "none may be cut" - and a
  // panel inside it has a different one - "none is cut, and one could be". The
  // row said NOT APPLICABLE for both, which reads the same whether the clause
  // forbids the cut or merely allows one nobody drew.
  if (adjacent == null) {
    // An edge bay has no panel beside it in the direction of the cut, so the
    // item's 20 % test has nothing to compare. That is a third state, not a
    // gap of zero and not a refusal: the row names it and decides nothing.
    return Check(
      id: 'curtailment',
      elementId: elementId,
      nameKey: 'Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3',
      verdict: CheckVerdict.notApplicable,
      source: source,
      unit: 'mm',
      noteEn: 'no bar is curtailed, and whether one may be is not decided here: '
          'there is no panel beside this one in the direction of the cut, so '
          'item 3\'s 20 % test between two adjacent spans has nothing to '
          'compare. The schedule draws the whole bottom mat through',
      noteAr: 'مفيش كمس، وهل يجوز كمس ولا لأ مش محسوم هنا: مفيش لوح جنب اللوح ده '
          'في اتجاه القطع، فشرط الـ٢٠٪ بين بحرين متجاورين مفيش له حاجة يتقارن بيها. '
          'والجدول بيرسم الحديد السفلي كله',
      evidence: CheckEvidence.code,
    );
  }
  if (curtailedFraction <= 0) {
    final bool permitted = spanGap <= 0.2 + 1e-9;
    return Check(
      id: 'curtailment',
      elementId: elementId,
      nameKey: 'Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3',
      verdict: CheckVerdict.notApplicable,
      source: source,
      // No value and no limit: the row's unit is millimetres and this branch has
      // no length to report. The 20 % test is a condition on the cut, not a
      // measurement of one, so it is named in the sentence and not put in the
      // value column where it would read as a length against a 0.2 mm limit.
      unit: 'mm',
      noteEn: permitted
          ? 'no bar is curtailed: the schedule draws the whole bottom mat '
                'through. The item would permit half of it to be cut at the '
                'fifth of the clear span - the two spans are '
                '${(spanGap * 100).toStringAsFixed(1)} % apart, inside the 20 % '
                'it allows - and nothing is cut today'
          : 'no bar is curtailed, and none may be on these two spans: they '
                'differ by ${(spanGap * 100).toStringAsFixed(1)} %, above the '
                '20 % item 3 allows, so the cut it describes is not permitted '
                'here at all. The schedule draws the whole bottom mat through',
      noteAr: permitted
          ? 'مفيش كمس: الجدول بيرسم الحديد السفلي كله. البند كان يسمح بقطع نصه عند '
                'خُمس البحر الصافي - البحرين فرقهم \u2066${(spanGap * 100).toStringAsFixed(1)}\u2069٪ '
                'وهو داخل الـ٢٠٪ اللي البند بيسمح بيها - ومفيش حاجة مقطوعة النهاردة'
          : 'مفيش كمس، ومينفعش يتعمل على البحرين دول: فرقهم '
                '\u2066${(spanGap * 100).toStringAsFixed(1)}\u2069٪، أكتر من الـ٢٠٪ اللي البند '
                'بيسمح بيها، فالقطع اللي البند بيوصفه مش مسموح هنا أصلًا. '
                'والجدول بيرسم الحديد السفلي كله',
      evidence: CheckEvidence.code,
    );
  }

  final List<String> broken = <String>[];
  if (cutFromSupportFaceMm + 1e-6 < fifth) {
    broken.add('the cut is ${_mm(cutFromSupportFaceMm)} mm from the support face, '
        'and the fifth of the ${_mm(clearSpanMm)} mm clear span is ${_mm(fifth)} mm');
  }
  if (extensionIntoAdjacentMm + 1e-6 < quarter) {
    broken.add('the bar runs ${_mm(extensionIntoAdjacentMm)} mm into the adjacent '
        'span, and a quarter of the larger span is ${_mm(quarter)} mm');
  }
  if (spanGap > 0.2 + 1e-9) {
    broken.add('the two spans differ by ${(spanGap * 100).toStringAsFixed(1)} %, '
        'above the 20 % the item allows');
  }
  if (!ordinaryLoading) {
    broken.add('the loading is not ordinary, which the item requires');
  }

  final bool ok = broken.isEmpty;
  return Check(
    id: 'curtailment',
    elementId: elementId,
    nameKey: 'Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3',
    verdict: ok ? CheckVerdict.pass : CheckVerdict.fail,
    source: source,
    value: cutFromSupportFaceMm,
    limit: fifth,
    provided: cutFromSupportFaceMm,
    requirement: fifth,
    unit: 'mm',
    noteEn: ok
        ? 'half the main steel may be cut at ${_mm(cutFromSupportFaceMm)} mm from '
            'the support face, past the fifth of the clear span (${_mm(fifth)} mm), '
            'running ${_mm(extensionIntoAdjacentMm)} mm into the adjacent span '
            'against the quarter (${_mm(quarter)} mm), with the spans '
            '${(spanGap * 100).toStringAsFixed(1)} % apart'
        : 'the curtailment breaks the item: ${broken.join('; ')}',
    noteAr: ok
        ? 'يجوز كمس نصف الحديد الرئيسي على ${_mm(cutFromSupportFaceMm)} مم من وجه '
            'الركيزة، بعد خمس البحر الخالص (${_mm(fifth)} مم)، وممتد '
            '${_mm(extensionIntoAdjacentMm)} مم في البحر المجاور مقابل الربع '
            '(${_mm(quarter)} مم)، وفرق البحرين ${(spanGap * 100).toStringAsFixed(1)}٪'
        : 'الكمس بيخالف البند: ${broken.join('؛ ')}',
    evidence: CheckEvidence.code,
  );
}

/// Item 2 of 6-2-1-2-3, printed 6-7 (PDF 198):
///
///   «يتم رص أسياخ التسليح بحيث تغطي كافة مناطق الشد، وتمتد بعد نهايتها مسافة
///    تساوي الطول اللازم للرباط طبقا للبند (4-2-5).»
///
/// Recorded in `specs/findings.md` #34, which is the page read this row cites.
///
/// What the sentence governs: «أسياخ التسليح» without naming a face, and
/// «مناطق الشد» - the tension zones. So it reaches every bar whose tension zone
/// ends inside the span, top or bottom, and the register carries no narrower
/// reading than that. It is NOT a rule about the bottom bars at a support: the
/// item above it (item 5) is the one that speaks about the support.
///
/// What it measures: the run past the END OF THE TENSION ZONE, held to the lap
/// length of 4-2-5. 4-2-5-4-1 item ب on printed 4-57 puts a tension lap at L_b
/// (the 4-2-5-4-1 row of `docs/references/ecp203-readings.md`), at 1.3 L_b
/// where more than half the bars are spliced at a section or the bars sit
/// closer than twice the required lap.
///
/// Why the row is REVIEW and not a pass or a fail: the schedule does not
/// compute where a bar's tension zone ends. It draws two fixed cut rules -
/// `span + 2 x 0.75 Ld` for a bottom bar (his Bars!I46) and `span/4 + 0.15 m
/// past the support axis` for a top one (his Bars!I42) - and neither of them is
/// a tension-zone end. The 0.75 in the first is the workbook's own hooked-bar
/// CHECK threshold, not an extension: `lib/engine/input/tools/ld_rule.dart`
/// records the port of Bars!L39 to L41 and the check in Bars!N39 to N41, where
/// at or above Ld is sufficient, at or above 0.75 Ld the bar needs its hook,
/// and below that it is short. Comparing that 0.75 to a lap would be comparing
/// a hook credit to an extension, which is how a row turns a wrong number into
/// a red mark on a drawing nobody changed.
///
/// So the row asks for the one number that would settle it - the distance from
/// the end of the tension zone to the end of the bar, as the analysis gives it -
/// and says so until it is held. Pass [extensionBeyondTensionZoneMm] and the
/// comparison runs; leave it null and the row stays under review.
Check slabBarExtensionCheck({
  required double barMm,
  required double fy,
  required double fcu,
  required double? extensionBeyondTensionZoneMm,
  bool moreThanHalfSpliced = false,
  bool barsCloserThanTwiceLap = false,
  String elementId = '',
  /// The schedule row the extension was read off, when it was read off one.
  String? drawnRow,
  /// Why the drawn length could not be read, when it could not.
  String? drawnWhy,
}) {
  final double ld = developmentLengthMm(
    phiMm: barMm,
    fy: fy,
    fcu: fcu,
    surface: BarSurface.deformed,
    end: BarEnd.straight,
    tension: true,
  );
  final double lap = tensionLapMm(
    ldMm: ld,
    lessThanTwiceRequired: barsCloserThanTwiceLap,
    moreThanHalfSpliced: moreThanHalfSpliced,
  );
  const SourceRef source = SourceRef.code(
    '6-2-1-2-3 item 2, with 4-2-5-4-1 item ب',  // [[tag:page-from-register:4-57]]
    page: '6-7, 4-57',
    note: 'item 2 read from PDF 198 (specs/findings.md #34); the lap length '
        'from the 4-2-5-4-1 row of docs/references/ecp203-readings.md',
  );

  if (extensionBeyondTensionZoneMm == null) {
    return Check(
      id: 'bar_extension',
      elementId: elementId,
      nameKey: 'Bar extension past the tension zone, item 2 of 6-2-1-2-3',
      verdict: CheckVerdict.review,
      source: source,
      limit: lap,
      unit: 'mm',
      fillInEn: drawnWhy ??
          'Why it is under review: the bar\'s drawn length is on the schedule, '
              'and what is missing is where its tension zone ends, the distance '
              'from the support face on the slab page',
      fillInAr: drawnWhy != null
          ? 'ليه تحت المراجعة: مفيش صف في جدول الحديد يتقرا منه طول مرسوم'
          : 'ليه تحت المراجعة: الطول المرسوم موجود في الجدول، والناقص هو فين '
              'بتنتهي منطقة الشد، والمسافة من وش الركيزة',
      // The row is under review for one reason, and the note says that reason
      // and stops: the schedule does not compute where a tension zone ends, so
      // the run past it is not held. The rest - the 0.75 being a check
      // threshold in Bars!N39 to N41 and a cut length in Bars!I46 - is the
      // workbook's business and lives in the register, not in a row that has to
      // be read on a phone.
      noteEn: 'The clause holds the bar\'s run past its tension zone to the lap '
          '4-2-5 puts on it (\u2066L_b\u2069 = ${_mm(lap)} mm). The drawn length '
          'is on the schedule; what is not entered is where the zone ends, '
          'measured from the support face on the slab page, so the run past it '
          'is not measured yet.',
      noteAr: 'البند بيحكم امتداد السيخ بعد نهاية منطقة الشد بطول الرباط من 4-2-5 '
          '(\u2066L_b\u2069 = ${_mm(lap)} مم). الطول المرسوم موجود في الجدول، '
          'واللي مش مدخل هو نهاية منطقة الشد، مقاسة من وش الركيزة على صفحة '
          'البلاطة، فالامتداد مش مقيس لسه.',
      evidence: CheckEvidence.code,
    );
  }

  final bool ok = extensionBeyondTensionZoneMm + 1e-6 >= lap;
  return Check(
    id: 'bar_extension',
    elementId: elementId,
    nameKey: 'Bar extension past the tension zone, item 2 of 6-2-1-2-3',
    verdict: ok ? CheckVerdict.pass : CheckVerdict.fail,
    source: source,
    value: extensionBeyondTensionZoneMm,
    limit: lap,
    provided: extensionBeyondTensionZoneMm,
    requirement: lap,
    unit: 'mm',
    noteEn: ok
        ? 'the bar${drawnRow == null ? '' : ' ($drawnRow)'} runs '
            '${_mm(extensionBeyondTensionZoneMm)} mm past the end of its tension '
            'zone against the ${_mm(lap)} mm tension lap 4-2-5 puts on a '
            '${_mm(barMm)} mm bar (L_b = ${_mm(ld)} mm)'
        : 'the bar${drawnRow == null ? '' : ' ($drawnRow)'} runs '
            '${_mm(extensionBeyondTensionZoneMm)} mm past the end of its tension '
            'zone, and the lap 4-2-5 puts on a ${_mm(barMm)} mm deformed bar in '
            'tension is ${_mm(lap)} mm (L_b = ${_mm(ld)} mm)',
    noteAr: ok
        ? 'السيخ بيمتد ${_mm(extensionBeyondTensionZoneMm)} مم بعد نهاية منطقة الشد '
            'مقابل رباط ${_mm(lap)} مم على سيخ ${_mm(barMm)} مم حسب 4-2-5 '
            '— \u2066L_b\u2069 = ${_mm(ld)} مم —'
        : 'السيخ بيمتد ${_mm(extensionBeyondTensionZoneMm)} مم بعد نهاية منطقة الشد، '
            'والرباط اللي 4-2-5 بيطلبه على سيخ ${_mm(barMm)} مم مشدود = ${_mm(lap)} مم '
            '— \u2066L_b\u2069 = ${_mm(ld)} مم —',
    evidence: CheckEvidence.code,
  );
}

/// Item 8 of 6-2-1-2-3, printed 6-7 (PDF 198):
///
///   «أصغر قطر للأسياخ الرئيسية هو ٦ مم للأسياخ المستقيمة و٨ مم للأسياخ المكمسة»،
///   مع استثناء الشبك والوحدات سابقة الصب.
///
/// Recorded in `specs/findings.md` #36.
Check slabMinBarDiameterCheck({
  required double barMm,
  bool bentUp = false,
  bool mesh = false,
  bool precast = false,
  String elementId = '',
}) {
  const SourceRef source = SourceRef.code(
    '6-2-1-2-3 item 8',
    page: '6-7',
    note: 'read from PDF 198; recorded in specs/findings.md #36',
  );
  if (mesh || precast) {
    return Check(
      id: 'min_bar_diameter',
      elementId: elementId,
      nameKey: 'Smallest main bar diameter, item 8 of 6-2-1-2-3',
      verdict: CheckVerdict.notApplicable,
      source: source,
      unit: 'mm',
      noteEn: mesh
          ? 'the item exempts welded mesh reinforcement, and this slab is '
              'reinforced with mesh'
          : 'the item exempts precast units, and this slab is one',
      noteAr: mesh
          ? 'البند بيستثني شبك التسليح، والبلاطة دي مسلحة بشبك'
          : 'البند بيستثني الوحدات سابقة الصب، والبلاطة دي واحدة منها',
      evidence: CheckEvidence.code,
    );
  }
  final double floor = bentUp ? 8 : 6;
  final bool ok = barMm + 1e-9 >= floor;
  return Check(
    id: 'min_bar_diameter',
    elementId: elementId,
    nameKey: 'Smallest main bar diameter, item 8 of 6-2-1-2-3',
    verdict: ok ? CheckVerdict.pass : CheckVerdict.fail,
    source: source,
    value: barMm,
    limit: floor,
    provided: barMm,
    requirement: floor,
    unit: 'mm',
    noteEn: ok
        ? 'a ${_mm(barMm)} mm main bar against the ${_mm(floor)} mm floor for '
            '${bentUp ? 'bent-up' : 'straight'} bars'
        : 'a ${_mm(barMm)} mm main bar is under the ${_mm(floor)} mm the item puts '
            'on ${bentUp ? 'bent-up' : 'straight'} bars',
    noteAr: ok
        ? 'سيخ رئيسي ${_mm(barMm)} مم مقابل أرضية ${_mm(floor)} مم للأسياخ '
            '${bentUp ? 'المكمسة' : 'المستقيمة'}'
        : 'السيخ الرئيسي ${_mm(barMm)} مم أقل من أرضية ${_mm(floor)} مم اللي البند '
            'بيحطها للأسياخ ${bentUp ? 'المكمسة' : 'المستقيمة'}',
    evidence: CheckEvidence.code,
  );
}

/// Item 6 of 6-2-1-2-3, printed 6-7 (PDF 198):
///
///   «في حالة استعمال شبك التسليح فإنه يجب الالتزام بالشرط الوارد في الفقرة السابقة.»
///
/// Recorded in `specs/findings.md` #35. The previous paragraph is item 5: a
/// third of the positive steel has to reach the supports. The app places bars
/// and no mesh, so the row says the clause does not reach this slab - and the
/// day a mesh route exists it is judged by the same third rather than by a
/// second rule invented here.
Check slabMeshRouteCheck({
  required bool usesMesh,
  required double positiveMm2PerM,
  required double atSupportsMm2PerM,
  String elementId = '',
}) {
  const SourceRef source = SourceRef.code(
    '6-2-1-2-3 item 6',
    page: '6-7',
    note: 'read from PDF 198; recorded in specs/findings.md #35',
  );
  if (!usesMesh) {
    return Check(
      id: 'mesh_route',
      elementId: elementId,
      nameKey: 'Welded mesh route, item 6 of 6-2-1-2-3',
      verdict: CheckVerdict.notApplicable,
      source: source,
      unit: 'mm²/m',
      noteEn: 'this slab is reinforced with bars, not welded mesh, so the item '
          'does not reach it',
      noteAr: 'البلاطة دي مسلحة بأسياخ مش بشبك ملحوم، فالبند مش واصل لها',
      evidence: CheckEvidence.code,
    );
  }
  final double third = positiveMm2PerM / 3;
  final bool ok = atSupportsMm2PerM + 1e-6 >= third;
  return Check(
    id: 'mesh_route',
    elementId: elementId,
    nameKey: 'Welded mesh route, item 6 of 6-2-1-2-3',
    verdict: ok ? CheckVerdict.pass : CheckVerdict.fail,
    source: source,
    value: atSupportsMm2PerM,
    limit: third,
    provided: atSupportsMm2PerM,
    requirement: third,
    unit: 'mm²/m',
    noteEn: ok
        ? 'the mesh carries ${_mm(atSupportsMm2PerM)} mm²/m to the supports '
            'against the ${_mm(third)} mm²/m third that item 5 asks'
        : 'the mesh carries ${_mm(atSupportsMm2PerM)} mm²/m to the supports, and '
            'item 6 holds it to item 5: a third of the ${_mm(positiveMm2PerM)} mm²/m '
            'positive steel, which is ${_mm(third)} mm²/m',
    noteAr: ok
        ? 'الشبك بيوصل ${_mm(atSupportsMm2PerM)} مم²/م للركائز مقابل التلث '
            '${_mm(third)} مم²/م اللي البند 5 بيطلبه'
        : 'الشبك بيوصل ${_mm(atSupportsMm2PerM)} مم²/م للركائز، والبند 6 بيربطه '
            'بالبند 5: تلث الحديد الموجب ${_mm(positiveMm2PerM)} مم²/م يعني ${_mm(third)} مم²/م',
    evidence: CheckEvidence.code,
  );
}

/// Every check of 6-2-1-2-3 the panel's design can answer today.
///
/// Items 9, 5, 3, 2, 8 and 6 so far, which is the whole of the clause's are named in the queue in
/// `specs/findings.md` #33-#36 and are not silently missing from this list -
/// they are absent because the design does not compute them yet, and the
/// register is where that is written.

/// The minimum steel of 6-2-1-2-3, and which of the two governed it.
///
/// One row, built once: the verification tab puts it in the panel's list, and
/// the slab page prints it instead of a row of its own. A page that built its
/// own would be the second copy of the row, and the two would drift the first
/// time either changed.
///
/// The note is a key with slots, resolved when the row is printed, so the tab
/// and the sheet print the same sentence from the same entry.
Check slabMinSteelRow(TwoWayDesign design, {String elementId = ''}) {
  return Check(
    id: 'slab_min_steel',
    elementId: elementId,
    nameKey: 'Minimum steel',
    verdict: verdictAgainst(
      value: design.asPosShort,
      limit: design.asMinPerMetreMm2,
      atMost: false,
    ),
    source: const SourceRef.code(
      '6-2-1-2-3',
      page: '6-6',
      note: 'the floor on the gross section, 1000 t',
    ),
    provided: design.asPosShort,
    requirement: design.asMinPerMetreMm2,
    value: design.asPosShort,
    limit: design.asMinPerMetreMm2,
    unit: 'mm²/m',
    noteKey: design.minGovernsShortPos
        ? 'The minimum steel is {0} mm2/m and it governs: the moment gives {1} mm2/m, '
            'which is less. The steel carried is the minimum itself.'
        : 'The minimum steel is {0} mm2/m and the moment gives {1} mm2/m: '
            'the steel is above the minimum.',
    noteArgs: <String>[
      design.asMinPerMetreMm2.toStringAsFixed(0),
      design.flexureAsShortPos.toStringAsFixed(0),
    ],
  );
}

List<Check> slabClauseChecks(
  TwoWayDesign design, {
  double topMeshShortMm2PerM = 0,
  double topMeshLongMm2PerM = 0,
  double? bottomAtSupportsShortMm2PerM,
  double? bottomAtSupportsLongMm2PerM,
  double? extensionBeyondTensionZoneMm,
  double? tensionZoneEndMm,
  double? mainBarMm,
  bool moreThanHalfSpliced = false,
  bool barsCloserThanTwiceLap = false,
  bool bentUpBars = false,
  bool mesh = false,
  bool precast = false,
  double curtailedFraction = 0,
  double? adjacentSpanMm,
  double? cutFromSupportFaceMm,
  double? extensionIntoAdjacentMm,
  bool ordinaryLoading = true,
  String elementId = '',
}) {
  final List<Check> out = <Check>[];

  // The minimum steel of 6-2-1-2-3, and which of the two governed it.
  //
  // The steel the panel carries is max(moment, floor), and a max keeps the
  // number and loses the loser: a page that printed the floor beside the steel
  // left the reader to compare them, and a panel whose steel IS the floor
  // printed a steel that happened to equal it and said nothing about why. The
  // design keeps the moment route's own area, so the row can say which of the
  // two it used and give both numbers.
  //
  // The note is a key with slots, resolved when the row is printed, so the tab
  // and the sheet print the same sentence from the same entry. A sentence
  // written here would be a second copy of it, in a language this layer does
  // not hold.
  out.add(slabMinSteelRow(design, elementId: elementId));
  // Item 2: the extension past the tension zone against the lap 4-2-5 puts on
  // the bar. The schedule does not compute where a tension zone ends, so the
  // row is under review until a caller holds that number.
  //
  // It is NOT given the workbook's 0.75 Ld. That number is the sheet's cut on
  // its ladder - `span + 2 x 0.75 Ld`, his Bars!I46 - and 0.75 Ld is also the
  // sheet's hooked-bar CHECK threshold in Bars!N39 to N41. Neither is an
  // extension, and neither is the clause's requirement: item 2 holds the run
  // past the zone to the lap of 4-2-5, L_b = Ld, and 1.3 Ld where more than
  // half the bars are spliced at a section or the steel there is under twice
  // what is required.
  //
  // Measuring the clause's Ld with the sheet's 0.75 Ld is measuring the bar
  // with a shorter ruler than the clause holds it to - a quarter short in the
  // ordinary case and 42 % short in the aggravated one. With a zone end at or
  // after the support face the row could not pass at all: the test beside this
  // one only made it pass by handing it a zone end of -150 mm, which no
  // building has. A test that needs an impossible number to go green is a test
  // that proves the row is broken, not that it works.
  //
  // `tensionZoneEndMm` stays in the signature because `slab.tensionZoneEnd` is
  // a real project input, and it is read by nothing here on purpose: the test
  // that pins that is the guard. When the drawn length arrives, that test fails
  // and whoever wires it replaces the guard instead of deleting it quietly.
  //
  // The drawn length is in the schedule, so the row reads it there. What was
  // missing is the other end of the measurement: where the tension zone stops,
  // which is `slab.tensionZoneEnd`, the one project input with no consumer.
  //
  // The run past the zone is the drawn run from the support face less the zone
  // end. The drawn run is the bar's own: a bottom bar is cut span + 2 x 0.75 Ld,
  // so the embed at each end is (cut - span) / 2 and the run from one face is
  // the cut less the other end's embed; a top bar is cut span/4 + 150, and the
  // 150 is past the support axis, not into the panel.
  //
  // The governing row is the shortest run: a panel passes only if every bar
  // that carries the clause's steel runs far enough past the zone, and a row
  // that reported the bottom bar's 4.9 m would hide a top bar that stops on the
  // line.
  double? extension = extensionBeyondTensionZoneMm;
  String? extensionRow;
  String? drawnWhy;
  double? extensionBarMm;
  if (extension == null && tensionZoneEndMm != null) {
    final List<SlabScheduleRow> rows =
        slabBarSchedule(design, tensionZoneEndMm: tensionZoneEndMm);
    final List<(String, double)> runs = <(String, double)>[];
    final Map<String, double> barOfMark = <String, double>{};
    for (final SlabScheduleRow r in rows) {
      if (r is! SlabBarRow) continue;
      final bool shortWay = r.role.contains('short');
      final double spanMm =
          (shortWay ? design.shortSpan : design.longSpan) * 1000;
      final double run = r.role.startsWith('bottom')
          // cut = span + 2 e, so e = (cut - span) / 2 and the run from one
          // face is span + e = (cut + span) / 2.
          ? (r.cutMm + spanMm) / 2
          // cut = span/4 + 150, the 150 past the support axis.
          : r.cutMm - 150;
      runs.add((r.mark, run - tensionZoneEndMm));
      barOfMark[r.mark] = r.bar.diameter;
    }
    if (runs.isEmpty) {
      drawnWhy = 'the panel has no bar schedule row to read a drawn length '
          'from: the schedule refused the bars';
    } else {
      runs.sort((a, b) => a.$2.compareTo(b.$2));
      extension = runs.first.$2;
      extensionRow = runs.first.$1;
      extensionBarMm = barOfMark[runs.first.$1];
    }
  }
  out.add(slabBarExtensionCheck(
    // The bar the clause is measured on is the bar the schedule draws, not the
    // panel's starting diameter: a 180 mm panel was checked against Ø12 while
    // its schedule cut Ø10, and Ld for the two is 600 and 500.
    barMm: extensionBarMm ?? design.barMm,
    drawnRow: extensionRow,
    drawnWhy: drawnWhy,
    fy: design.fy,
    fcu: design.fcu,
    extensionBeyondTensionZoneMm: extension,
    moreThanHalfSpliced: moreThanHalfSpliced,
    barsCloserThanTwiceLap: barsCloserThanTwiceLap,
    elementId: elementId,
  ));
  // Item 8: the smallest main bar.
  out.add(slabMinBarDiameterCheck(
    barMm: mainBarMm ?? design.barMm,
    bentUp: bentUpBars,
    mesh: mesh,
    precast: precast,
    elementId: elementId,
  ));
  // Item 6: the mesh route, held to item 5's third.
  out.add(slabMeshRouteCheck(
    usesMesh: mesh,
    positiveMm2PerM: design.asPosShort,
    atSupportsMm2PerM: bottomAtSupportsShortMm2PerM ?? design.asPosShort,
    elementId: elementId,
  ));
  // Item 3: a curtailment is the engineer's, so the design reports none until
  // one is drawn. The row is NOT APPLICABLE today and refuses a bad cut the day
  // one exists.
  out.add(slabCurtailmentCheck(
    clearSpanMm: design.shortSpan * 1000,
    // The panel beside this one in the direction of the cut, not the other
    // direction of the same panel: item 3 compares two ADJACENT spans, and the
    // short and long span of one bay are not adjacent to each other.
    adjacentSpanMm: adjacentSpanMm,
    cutFromSupportFaceMm: cutFromSupportFaceMm ?? 0,
    extensionIntoAdjacentMm: extensionIntoAdjacentMm ?? 0,
    curtailedFraction: curtailedFraction,
    ordinaryLoading: ordinaryLoading,
    elementId: elementId,
  ));
  final SlabTopMeshRequirement? shortMesh = design.topMeshShort;
  final SlabTopMeshRequirement? longMesh = design.topMeshLong;
  if (shortMesh != null) {
    out.add(slabTopMeshCheck(
      direction: 'short',
      thicknessMm: design.thickness,
      requirement: shortMesh,
      providedMm2PerM: topMeshShortMm2PerM,
      elementId: elementId,
    ));
  }
  out.add(slabBottomAtSupportsCheck(
    direction: 'short',
    positiveMm2PerM: design.asPosShort,
    atSupportsMm2PerM: bottomAtSupportsShortMm2PerM ?? design.asPosShort,
    elementId: elementId,
  ));
  out.add(slabBottomAtSupportsCheck(
    direction: 'long',
    positiveMm2PerM: design.asPosLong,
    atSupportsMm2PerM: bottomAtSupportsLongMm2PerM ?? design.asPosLong,
    elementId: elementId,
  ));
  final List<BarLine> mainBars = design.bars;
  out.add(slabBarChoiceCheck(
    requiredAreasMm2PerM: design.requiredAreas,
    bars: design.bars,
    refusal: design.barRefusal,
    elementId: elementId,
  ));

  out.add(slabMainSpacingCheck(
    spacingShortMm: mainBars.isEmpty ? 0 : mainBars[0].spacingMm,
    spacingLongMm: mainBars.length > 1 ? mainBars[1].spacingMm : (mainBars.isEmpty ? 0 : mainBars[0].spacingMm),
    elementId: elementId,
  ));
  out.add(slabSecondaryShareCheck(
    shortMm2PerM: design.asPosShort,
    longMm2PerM: design.asPosLong,
    elementId: elementId,
  ));
  out.add(slabMainBarCountCheck(
    spacingShortMm: mainBars.isEmpty ? 0 : mainBars[0].spacingMm,
    spacingLongMm: mainBars.length > 1
        ? mainBars[1].spacingMm
        : (mainBars.isEmpty ? 0 : mainBars[0].spacingMm),
    elementId: elementId,
  ));
  if (longMesh != null) {
    out.add(slabTopMeshCheck(
      direction: 'long',
      thicknessMm: design.thickness,
      requirement: longMesh,
      providedMm2PerM: topMeshLongMm2PerM,
      elementId: elementId,
    ));
  }
  // cl. 4-3-1-2, p.4-63: the panel's own deflection, computed by
  // slab_deflection.dart and carried on the design. It was computed and no row
  // read it, so a panel that failed L/250 and a panel nobody computed reached
  // the list looking the same.
  out.add(slabDeflectionCheck(design: design, elementId: elementId));
  return out;
}

/// A number as the notes print it: one decimal, wrapped in U+2066 ... U+2069
/// so it keeps its own direction inside an Arabic sentence. Isolated here,
/// once, because every note that carries a number goes through this function:
/// a number that reaches an Arabic line without its mark reads 115.0 mm as
/// mm 115.0.
String _mm(double v) => '\u2066${v.toStringAsFixed(1)}\u2069';
