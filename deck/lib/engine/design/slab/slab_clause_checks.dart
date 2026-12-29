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

import '../../input/tools/development_length.dart';
import '../../input/tools/ld_rule.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';
import 'slab_top_mesh.dart';
import 'slab_two_way.dart';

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
  // The direction in the page's own words. The Arabic notes carried the English
  // token - «في الاتجاه short» - inside an Arabic sentence, which is the same
  // defect the row's name had one line up.
  final String dirAr = dir == 'long' ? 'الطويل' : 'القصير';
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
      noteEn: 'the clause reaches slabs thicker than 160 mm, and this one is '
          '${_mm(thicknessMm)} mm, so no top mesh is asked for',
      noteAr: 'البند بيوصل للبلاطات الأسمك من ١٦٠ مم، والبلاطة دي ${_mm(thicknessMm)} مم، '
          'فمفيش شبكة علوية مطلوبة',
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
        ? '${_mm(providedMm2PerM)} مم²/م شبكة علوية مقابل ${_mm(required)} مم²/م '
            'المطلوبة في الاتجاه $dirAr (السمك ${_mm(thicknessMm)} مم > ١٦٠)'
        : 'البلاطة ${_mm(thicknessMm)} مم، فالبند ٩ بيطلب ${_mm(required)} مم²/م شبكة '
            'علوية في الاتجاه $dirAr، والتصميم بيحط ${_mm(providedMm2PerM)} مم²/م. '
            '${requirement.fractionGoverns ? 'الحاكم نسبة الـ٢٠٪' : 'الحاكم أرضية ٥ أسياخ ٨ مم/م'}: '
            '٢٠٪ من الرئيسي ${_mm(requirement.mainMm2PerM)} = ${_mm(requirement.fractionMm2PerM)} مم²/م، '
            'والأرضية ${_mm(requirement.floorMm2PerM)} مم²/م',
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
    unit: 'mm²/m',
    noteEn: ok
        ? '${_mm(atSupportsMm2PerM)} mm²/m of bottom steel reaches the supports in the $dir direction '
            'against the ${_mm(third)} mm²/m floor: a third of the '
            '${_mm(positiveMm2PerM)} mm²/m positive steel at midspan'
        : 'only ${_mm(atSupportsMm2PerM)} mm²/m of bottom steel reaches the supports in the $dir direction, '
            'and the clause asks for a third of the ${_mm(positiveMm2PerM)} mm²/m '
            'positive steel at midspan, which is ${_mm(third)} mm²/m',
    noteAr: ok
        ? '${_mm(atSupportsMm2PerM)} مم²/م حديد سفلي واصل للركائز في الاتجاه $dirAr مقابل أرضية '
            '${_mm(third)} مم²/م: ثلث الحديد الموجب ${_mm(positiveMm2PerM)} مم²/م في منتصف البحر'
        : 'واصل للركائز في الاتجاه $dirAr ${_mm(atSupportsMm2PerM)} مم²/م بس، والبند بيطلب ثلث الحديد '
            'الموجب ${_mm(positiveMm2PerM)} مم²/م في منتصف البحر، يعني ${_mm(third)} مم²/م',
    evidence: CheckEvidence.code,
  );
}


/// Item 3 of 6-2-1-2-3, printed 6-7 (PDF 198):
///
///   «يمكن أن يكمس نصف التسليح الرئيسي عند خُمس البحر الخالص من وجه الركائز…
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
  required double adjacentSpanMm,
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

  if (curtailedFraction <= 0) {
    return Check(
      id: 'curtailment',
      elementId: elementId,
      nameKey: 'Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3',
      verdict: CheckVerdict.notApplicable,
      source: source,
      unit: 'mm',
      noteEn: 'no bar is curtailed: the schedule draws the whole bottom mat '
          'through, so there is no cut for the clause to permit or refuse',
      noteAr: 'مفيش كمس: الجدول بيرسم الحديد السفلي كله، فمفيش قطع البند يسمح بيه '
          'أو يرفضه',
      evidence: CheckEvidence.code,
    );
  }

  final double fifth = clearSpanMm / 5;
  final double quarter = (clearSpanMm > adjacentSpanMm ? clearSpanMm : adjacentSpanMm) / 4;
  final double spanGap = clearSpanMm > 0
      ? (clearSpanMm - adjacentSpanMm).abs() / clearSpanMm
      : double.infinity;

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
            'الركيزة، بعد خُمس البحر الخالص (${_mm(fifth)} مم)، وممتد '
            '${_mm(extensionIntoAdjacentMm)} مم في البحر المجاور مقابل الربع '
            '(${_mm(quarter)} مم)، وفرق البحرين ${(spanGap * 100).toStringAsFixed(1)}٪'
        : 'الكمس بيخالف البند: ${broken.join('؛ ')}',
    evidence: CheckEvidence.code,
  );
}

/// Item 2 of 6-2-1-2-3, printed 6-7 (PDF 198):
///
///   «يتم رص أسياخ التسليح بحيث تغطي كافة مناطق الشد، وتمتد بعد نهايتها مسافة
///    تساوي الطول اللازم للرباط طبقاً للبند (4-2-5).»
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
    '6-2-1-2-3 item 2, with 4-2-5-4-1 item ب',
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
      fillInEn: 'Why it is under review: the schedule draws fixed cut rules and '
          'does not compute where a bar\'s tension zone ends, so the distance '
          'from that end to the end of the bar is not held',
      fillInAr: 'ليه تحت المراجعة: الجدول بيرسم أطوال قطع ثابتة ومبيحسبش فين '
          'بتنتهي منطقة الشد، فالمسافة من نهايتها لنهاية السيخ مش معلومة',
      noteEn: 'The clause holds the run past the end of a tension zone to the lap '
          'length of 4-2-5, which is ${_mm(lap)} mm on a ${_mm(barMm)} mm bar '
          '(L_b = ${_mm(ld)} mm). The schedule draws span + 2 x 0.75 Ld for a '
          'bottom bar and span/4 + 0.15 m for a top one, and neither is measured '
          'from a tension-zone end. The same 0.75 is used twice in the workbook '
          'and the two are not the same thing: in Bars!N39 to N41 it is the '
          'CHECK threshold (at or above 0.75 Ld the bar needs its hook), and in '
          'Bars!I46 it is a CUT LENGTH (span + 2 x 0.75 Ld). A threshold decides '
          'whether a bar is anchored; a cut length is how long the bar is. '
          'Neither is an extension past a tension zone, so neither is compared '
          'to the lap here: the comparison needs the zone end first. Read from '
          'PDF 198 and recorded in specs/findings.md #34.',
      noteAr: 'البند بيحكم الامتداد بعد نهاية منطقة الشد بطول الرباط من 4-2-5، '
          'وهو ${_mm(lap)} مم على سيخ ${_mm(barMm)} مم (L_b = ${_mm(ld)} مم). '
          'الجدول بيرسم البحر + 2 × ٠٫٧٥ Ld للسفلي وربع البحر + ٠٫١٥ م للعلوي، '
          'ومفيش واحد منهم بيتقاس من نهاية منطقة شد. والـ٠٫٧٥ دي حد فحص الكعب في '
          'الشيت (Bars!N39 إلى N41، منقولة في ld_rule.dart)، مش امتداد. ونفس الـ٠٫٧٥ مستعملة مرتين في الشيت والاتنين مش نفس الحاجة: في Bars!N39 إلى N41 هي عتبة فحص (عند ٠٫٧٥ Ld أو أكتر السيخ محتاج كعبه)، وفي Bars!I46 هي طول قطع (البحر + 2 × ٠٫٧٥ Ld). العتبة بتقرر إذا كان السيخ مثبت، وطول القطع هو طول السيخ، ومفيش واحد منهم امتداد بعد منطقة شد، فمش '
          'بتتقارن بالرباط هنا: المقارنة محتاجة نهاية المنطقة الأول.',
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
    unit: 'mm',
    noteEn: ok
        ? 'the bar runs ${_mm(extensionBeyondTensionZoneMm)} mm past the end of '
            'its tension zone against the ${_mm(lap)} mm tension lap 4-2-5 puts '
            'on a ${_mm(barMm)} mm bar (L_b = ${_mm(ld)} mm)'
        : 'the bar runs ${_mm(extensionBeyondTensionZoneMm)} mm past the end of '
            'its tension zone, and the lap 4-2-5 puts on a ${_mm(barMm)} mm '
            'deformed bar in tension is ${_mm(lap)} mm (L_b = ${_mm(ld)} mm)',
    noteAr: ok
        ? 'السيخ بيمتد ${_mm(extensionBeyondTensionZoneMm)} مم بعد نهاية منطقة الشد '
            'مقابل رباط ${_mm(lap)} مم على سيخ ${_mm(barMm)} مم حسب 4-2-5 '
            '(L_b = ${_mm(ld)} مم)'
        : 'السيخ بيمتد ${_mm(extensionBeyondTensionZoneMm)} مم بعد نهاية منطقة الشد، '
            'والرباط اللي 4-2-5 بيطلبه على سيخ ${_mm(barMm)} مم مشدود = ${_mm(lap)} مم '
            '(L_b = ${_mm(ld)} مم)',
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
    unit: 'mm²/m',
    noteEn: ok
        ? 'the mesh carries ${_mm(atSupportsMm2PerM)} mm²/m to the supports '
            'against the ${_mm(third)} mm²/m third that item 5 asks'
        : 'the mesh carries ${_mm(atSupportsMm2PerM)} mm²/m to the supports, and '
            'item 6 holds it to item 5: a third of the ${_mm(positiveMm2PerM)} mm²/m '
            'positive steel, which is ${_mm(third)} mm²/m',
    noteAr: ok
        ? 'الشبك بيوصل ${_mm(atSupportsMm2PerM)} مم²/م للركائز مقابل التلث '
            '${_mm(third)} مم²/م اللي البند ٥ بيطلبه'
        : 'الشبك بيوصل ${_mm(atSupportsMm2PerM)} مم²/م للركائز، والبند ٦ بيربطه '
            'بالبند ٥: تلث الحديد الموجب ${_mm(positiveMm2PerM)} مم²/م يعني ${_mm(third)} مم²/م',
    evidence: CheckEvidence.code,
  );
}

/// Every check of 6-2-1-2-3 the panel's design can answer today.
///
/// Items 9, 5, 3, 2, 8 and 6 so far, which is the whole of the clause's are named in the queue in
/// `specs/findings.md` #33-#36 and are not silently missing from this list -
/// they are absent because the design does not compute them yet, and the
/// register is where that is written.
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
  double? cutFromSupportFaceMm,
  double? extensionIntoAdjacentMm,
  bool ordinaryLoading = true,
  String elementId = '',
}) {
  final List<Check> out = <Check>[];
  // Item 2: the extension past the tension zone against the lap 4-2-5 puts on
  // the bar. The schedule does not compute where a tension zone ends, so the
  // row is under review until a caller holds that number - it is not given the
  // schedule's 0.75 Ld, which is the workbook's hooked-bar check threshold and
  // not an extension.
  // The drawn cut is span + 2 x 0.75 Ld on the workbook's ladder, so the run
  // past the support face is 0.75 Ld. With the tension-zone end held, the
  // extension the clause measures is what is left of that run past the zone.
  final double drawnRunPastSupportMm =
      0.75 * LdRule(fcu: design.fcu).forBar(design.barMm);
  final double? extension = extensionBeyondTensionZoneMm ??
      (tensionZoneEndMm == null
          ? null
          : drawnRunPastSupportMm - tensionZoneEndMm);
  out.add(slabBarExtensionCheck(
    barMm: design.barMm,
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
    adjacentSpanMm: design.longSpan * 1000,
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
  if (longMesh != null) {
    out.add(slabTopMeshCheck(
      direction: 'long',
      thicknessMm: design.thickness,
      requirement: longMesh,
      providedMm2PerM: topMeshLongMm2PerM,
      elementId: elementId,
    ));
  }
  return out;
}

/// A number as the notes print it: one decimal, wrapped in U+2066 ... U+2069
/// so it keeps its own direction inside an Arabic sentence. Isolated here,
/// once, because every note that carries a number goes through this function:
/// a number that reaches an Arabic line without its mark reads 115.0 mm as
/// mm 115.0.
String _mm(double v) => '\u2066${v.toStringAsFixed(1)}\u2069';
