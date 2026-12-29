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
  final String nameKey = 'Top mesh, $dir direction, item 9 of 6-2-1-2-3';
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
            'المطلوبة في الاتجاه $dir (السمك ${_mm(thicknessMm)} مم > ١٦٠)'
        : 'البلاطة ${_mm(thicknessMm)} مم، فالبند ٩ بيطلب ${_mm(required)} مم²/م شبكة '
            'علوية في الاتجاه $dir، والتصميم بيحط ${_mm(providedMm2PerM)} مم²/م. '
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
  final double third = positiveMm2PerM / 3;
  final bool ok = atSupportsMm2PerM + 1e-6 >= third;
  return Check(
    id: 'bottom_at_supports_$dir',
    elementId: elementId,
    nameKey: 'Bottom steel reaching the supports, $dir direction, item 5 of 6-2-1-2-3',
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
        ? '${_mm(atSupportsMm2PerM)} mm²/m of bottom steel reaches the supports '
            'against the ${_mm(third)} mm²/m floor: a third of the '
            '${_mm(positiveMm2PerM)} mm²/m positive steel at midspan'
        : 'only ${_mm(atSupportsMm2PerM)} mm²/m of bottom steel reaches the supports, '
            'and the clause asks for a third of the ${_mm(positiveMm2PerM)} mm²/m '
            'positive steel at midspan, which is ${_mm(third)} mm²/m',
    noteAr: ok
        ? '${_mm(atSupportsMm2PerM)} مم²/م حديد سفلي واصل للركائز مقابل أرضية '
            '${_mm(third)} مم²/م: ثلث الحديد الموجب ${_mm(positiveMm2PerM)} مم²/م في منتصف البحر'
        : 'واصل للركائز ${_mm(atSupportsMm2PerM)} مم²/م بس، والبند بيطلب ثلث الحديد '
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

/// Every check of 6-2-1-2-3 the panel's design can answer today.
///
/// Items 9, 5 and 3 so far. Items 2, 6 and 8 are named in the queue in
/// `specs/findings.md` #33-#36 and are not silently missing from this list -
/// they are absent because the design does not compute them yet, and the
/// register is where that is written.
List<Check> slabClauseChecks(
  TwoWayDesign design, {
  double topMeshShortMm2PerM = 0,
  double topMeshLongMm2PerM = 0,
  double? bottomAtSupportsShortMm2PerM,
  double? bottomAtSupportsLongMm2PerM,
  double curtailedFraction = 0,
  double? cutFromSupportFaceMm,
  double? extensionIntoAdjacentMm,
  bool ordinaryLoading = true,
  String elementId = '',
}) {
  final List<Check> out = <Check>[];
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

String _mm(double v) => v.toStringAsFixed(1);
