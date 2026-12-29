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

/// Every check of 6-2-1-2-3 the panel's design can answer today.
///
/// Items 9 and 5 so far. Items 3, 2, 6 and 8 are named in the queue in
/// `specs/findings.md` #33-#36 and are not silently missing from this list -
/// they are absent because the design does not compute them yet, and the
/// register is where that is written.
List<Check> slabClauseChecks(
  TwoWayDesign design, {
  double topMeshShortMm2PerM = 0,
  double topMeshLongMm2PerM = 0,
  double? bottomAtSupportsShortMm2PerM,
  double? bottomAtSupportsLongMm2PerM,
  String elementId = '',
}) {
  final List<Check> out = <Check>[];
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
