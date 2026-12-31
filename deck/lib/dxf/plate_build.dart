import '../engine/design/column/column_engine.dart';
import '../engine/design/foundation/combined_footing_engine.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_footings.dart';
import '../engine/design/schedule/bar_schedules.dart';
import '../engine/design/slab/slab_ribbed_for_model.dart';
import '../engine/design/stair/stair_engine.dart';
import '../engine/design/walls/wall_engine.dart';
import '../engine/input/project/project.dart';
import '../plate_kernel/plate_kernel.dart' show PlateRegister;
import 'dxf_document.dart';
import 'column_dxf.dart';
import 'combined_footing_dxf.dart';
import 'footing_dxf.dart';
import 'foundation_plan_dxf.dart';
import 'plate_paper.dart';
import 'ribbed_slab_dxf.dart';
import 'stair_dxf.dart';
import 'wall_dxf.dart';
import 'sheet_compose.dart';
import 'sheet_frame.dart';
import '../plate_kernel/src/register.dart';

/// A plate built from the model, before anything is written: the document the
/// DXF and the PDF are both made from, and what the composer said about it.
///
/// The drawing stack in this folder was reachable from the tests and from
/// nothing else: the app's plate screen exports three sheets through the bridge
/// and the rest of the set had no producer. This is that producer, one sheet at
/// a time, in plain Dart - the screen's job is to call it and save the file.
class BuiltPlate {
  const BuiltPlate({
    required this.number,
    required this.title,
    required this.doc,
    required this.problems,
    required this.layoutProblems,
  });

  /// The sheet number the set gives it: S-02, S-10.
  final String number;
  final String title;

  /// The drawing itself. The DXF file of record is [DxfDocument.toDxf] and the
  /// page is `PlatePage.pdf(doc)`: one document, two writers, one drawing.
  final DxfDocument doc;

  /// What the composer refused or could not fit. A plate with a problem is not
  /// a plate to hand to a site.
  final List<String> problems;

  /// Views over each other and text over text: faults of position, which the
  /// fit checks above cannot see.
  final List<String> layoutProblems;

  bool get clean => problems.isEmpty && layoutProblems.isEmpty;
}

/// The paper the register states, as the drawing stack's own enum.
///
/// The register holds the paper as the words printed on the sheet - A1, A2, A3 -
/// and this is the one place those words become a size. A code this stack
/// cannot plot is a refusal, not a guess at the nearest size.
SheetPaper paperOfCode(String code) => switch (code.trim().toUpperCase()) {
      'A0' => SheetPaper.a0,
      'A1' => SheetPaper.a1,
      'A2' => SheetPaper.a2,
      'A3' => SheetPaper.a3,
      'A4' => SheetPaper.a4,
      // sheet: deliberately English - a StateError for a paper code this stack cannot plot; a programmer error
      _ => throw StateError('the register names a paper this stack cannot '
          'plot: $code'),
    };

/// S-02, the foundation plan: every pad where its column stands, at the size
/// the engine designed, with the row of the schedule it is poured from.
///
/// Null when the model has no columns to stand pads on: a plan of nothing is
/// not a plate, and the caller says so with the design's own refusals.
BuiltPlate? foundationPlanPlate({
  required BuildingModel model,
  required FootingsDesign design,
  required FootingsConfig config,
  String project = '',
  DateTime? date,
  SheetLanguage language = SheetLanguage.arabic,
}) {
  if (model.columns.isEmpty) return null;
  final placed = footingsOnModel(model, design);
  final entry = PlateRegister.byNumber('S-02');
  if (entry == null) return null;
  final paper = paperOfCode(entry.measuredPaper);
  final title = language == SheetLanguage.arabic
      ? (SheetFrame.arabicOf('FOUNDATION PLAN') ?? 'FOUNDATION PLAN')
      : 'FOUNDATION PLAN';
  final foundingMm = (config.foundingDepth ?? 0) * 1000;
  final plan = FoundationPlanDxf(
    model: model,
    pads: placed.pads,
    unplaced: placed.unplaced,
    projectName: project,
    date: date,
    language: language,
    foundationLevelMm: foundingMm == 0 ? null : -foundingMm,
    // Why the set is empty, in the engine's own words: a refused design comes
    // back as no pads, and a plan that prints its grid and its levels and says
    // nothing reads as a plan with twelve pads on it.
    noPadsReasons: [
      for (final s in design.skipped)
        '${s.column}: ${s.reasons.map((FootingReason r) => r.en).join('; ')}',
    ],
  );
  final view = plan.build(sheet: false);
  // The scale is measured on the drawing, not on the sheet: a composed plate's
  // own extent is its paper - the frame, the block and the border are entities
  // like any other - so measuring the composed document answers 1:50 whatever
  // is drawn on it. The view's extent is the plan itself.
  final viewExtent = view.extent;
  final fitsDenominator = standardScaleFor(
    contentWidthMm: viewExtent.maxX - viewExtent.minX,
    contentHeightMm: viewExtent.maxY - viewExtent.minY,
    paperWidthMm: paper.widthMm,
    paperHeightMm: paper.heightMm,
  );
  final drawnScale =
      fitsDenominator == null ? null : '1:${fitsDenominator.toStringAsFixed(0)}';
  final scale = drawnScale ?? entry.measuredScale;
  final composer = SheetComposer(
    frame: SheetFrame(
      paper: paper,
      title: title,
      number: 'S-02',
      scale: scale,
      project: project,
      date: date,
      level: language == SheetLanguage.arabic
          ? (SheetFrame.arabicOf('FOUNDATION -1.500') ?? 'FOUNDATION -1.500')
          : 'FOUNDATION -1.500',
      language: language,
      notes: const ['كل الأبعاد بالمليمترات إلا إذا ذكر غير ذلك.'],
    ),
  );
  final sheetScale = SheetScale.values.firstWhere(
    (s) => s.label == scale,
    orElse: () => SheetScale.values.first,
  );
  composer.place(view, label: title, scale: sheetScale);
  // One row per type, naming the pads it covers: a row that says "type" and not
  // who is in it is a row nobody can check against the plan.
  for (final t in plan.types) {
    final result = design.results.where((r) => r.code == t.code).firstOrNull;
    if (result == null) continue;
    composer.schedule(footingElementSchedule(config, result));
  }
  final doc = composer.build();
  // A plate with no pad on it is not a plate: the plan states why in the middle
  // of the sheet, and the refusal goes in `problems` too, so a caller that
  // gates on them stops here instead of publishing a full-looking sheet whose
  // drawing area holds nothing. The reasons are the engine's own - a missing
  // density, a refused column design - and they are named, not summarised.
  final List<String> noPads = <String>[
    if (placed.pads.isEmpty)
      // sheet: deliberately English
      'S-02: the plan carries no footing and is not published: '
          // sheet: deliberately English
          '${plan.noPadsReasons.isEmpty ? 'the design placed none and gave no reason' : plan.noPadsReasons.join('; ')}',
  ];
  return BuiltPlate(
    number: 'S-02',
    title: title,
    doc: doc,
    problems: <String>[...noPads, ...composer.problems],
    layoutProblems: composer.layoutProblems,
  );
}


/// The scale a plate is printed at, and the check that it says so.
///
/// The drawing is authored at 1:1 in millimetres and the paper is its frame, so
/// the ratio is a label until somebody reads it: a plate that prints no ratio
/// is a plate a site measures with a ruler and gets a wrong number, and one
/// that prints a ratio its geometry is not at is worse. The scale is the
/// largest standard one that fits the sheet, and a drawing that fits none is
/// refused by name.
double? _fittingDenominator(DxfDocument doc) {
  final extent = doc.extent;
  return standardScaleFor(
    contentWidthMm: extent.maxX - extent.minX,
    contentHeightMm: extent.maxY - extent.minY,
    paperWidthMm: doc.paperWidthMm,
    paperHeightMm: doc.paperHeightMm,
  );
}

List<String> _scaleProblems(String number, DxfDocument doc) {
  final extent = doc.extent;
  final w = extent.maxX - extent.minX;
  final h = extent.maxY - extent.minY;
  final d = standardScaleFor(
    contentWidthMm: w,
    contentHeightMm: h,
    paperWidthMm: doc.paperWidthMm,
    paperHeightMm: doc.paperHeightMm,
  );
  if (d == null) {
    return <String>[
      '$number: the drawing is ${w.round()}x${h.round()} mm and it does not '
          'fit ${doc.paperWidthMm.round()}x${doc.paperHeightMm.round()} at any '
          // sheet: deliberately English - a refusal in BuiltPlate.problems, which no screen reads yet; translated when the builder is wired
          'standard scale (1:10 to 1:100): it is refused rather than plotted at '
          'a ratio nobody can measure',
    ];
  }
  final label = '1:${d.toStringAsFixed(0)}';
  final printed = <String>[
    for (final e in doc.entities)
      if (e is DxfText && e.text.contains('1:')) e.text.trim(),
  ];
  if (printed.isEmpty) {
    return <String>[
      '$number is drawn to fit at $label and the plate prints no scale: a '
          // sheet: deliberately English - a refusal in BuiltPlate.problems, unread until the builder is wired
          'sheet a site cannot measure off is not a shop drawing',
    ];
  }
  final atLabel = printed.where((t) => t.contains(label)).length;
  if (atLabel == 0) {
    return <String>[
      '$number fits at $label and the plate prints ${printed.first}: the ratio '
          // sheet: deliberately English - a refusal in BuiltPlate.problems, unread until the builder is wired
          'on the sheet is not the ratio it is drawn at',
    ];
  }
  return const <String>[];
}

/// What the register says this sheet's paper is, checked against the paper the
/// drawing actually holds. A shop drawing carries its own sheet - it is one
/// member at one scale - so the register's entry is read here as a check and
/// not as a page to force: a sheet that prints on a paper the set does not
/// expect is named, and the drawing is not resized to hide it.
List<String> _registerPaperCheck(String number, DxfDocument doc) {
  final entry = PlateRegister.byNumber(number);
  if (entry == null) {
    return <String>['$number is not in the register: nothing says which sheet '
        // sheet: deliberately English - a refusal in BuiltPlate.problems, unread until the builder is wired
        'in the set this drawing is'];
  }
  final paper = paperOfCode(entry.measuredPaper);
  if ((paper.widthMm - doc.paperWidthMm).abs() > 0.5 ||
      (paper.heightMm - doc.paperHeightMm).abs() > 0.5) {
    return <String>[
      '$number is registered on ${entry.measuredPaper} '
          '(${paper.widthMm.round()}x${paper.heightMm.round()} mm) and this '
          'drawing is ${doc.paperWidthMm.round()}x${doc.paperHeightMm.round()} mm',
    ];
  }
  return const <String>[];
}

/// One pad as a shop drawing: the plan, the two sections, and the numbers the
/// engine designed it to.
///
/// The producer for this sheet lived in a test until now - the wrapper that
/// read the cover, the bars and the dowel off the config was written inside
/// `test/dxf/footing_dxf_test.dart`, so the drawing had no producer in the app
/// at all.
BuiltPlate footingDetailPlate({
  required FootingResult pad,
  required FootingsConfig config,
  required String project,
  DateTime? date,
  SheetLanguage language = SheetLanguage.english,
}) {
  DxfDocument build(double plotScale) => FootingDxf.document(
    project: Project(name: project),
    lang: language == SheetLanguage.arabic ? 'ar' : 'en',
    name: pad.code,
    sizeBM: pad.sizeBM,
    sizeLM: pad.sizeLM,
    cantileverBM: pad.cantileverBM,
    cantileverLM: pad.cantileverLM,
    thicknessMm: pad.thicknessMm,
    coverMm: config.coverMm,
    barDiaMm: config.footingBarMm,
    barsB: pad.barsB,
    barsL: pad.barsL,
    spacingBMm: pad.spacingB,
    spacingLMm: pad.spacingL,
    asBMm2: pad.asB,
    asLMm2: pad.asL,
    asMinMm2: pad.asMinTotalMm2,
    dActualMm: pad.dActualMm,
    dowelCount: pad.dowelCount,
    dowelDiaMm: config.columnBarMm,
    dowelLengthMm: pad.dowelCompressionMm,
    date: date,
    plotScale: plotScale,
  );
  // The drawing is authored at 1:1 and the ratio is what the sheet prints, so
  // it is measured and then set: a plate that states 1:20 while its geometry
  // fills 1:25 is a sheet a site measures wrong.
  final first = build(20);
  final fits = _fittingDenominator(first) ?? 20;
  final doc = fits == 20 ? first : build(fits);
  return BuiltPlate(
    number: pad.code,
    title: 'FOOTING ${pad.code}',
    doc: doc,
    problems: <String>[
      ..._registerPaperCheck('S-02', doc),
      ..._scaleProblems('S-02', doc),
    ],
    layoutProblems: const <String>[],
  );
}

/// S-10, the stair: the flight in longitudinal section, the transverse section
/// beside it, and the numbers the engine answered.
BuiltPlate stairPlate({
  required StairInput input,
  required StairResult design,
  required String project,
  String mark = 'ST1',
  DateTime? date,
  SheetLanguage language = SheetLanguage.english,
}) {
  final doc = StairDxf(
    input: input,
    design: design,
    mark: mark,
    projectName: project,
    date: date,
    language: language,
  ).build();
  return BuiltPlate(
    number: 'S-10',
    title: 'STAIR $mark',
    doc: doc,
    problems: <String>[
      ..._registerPaperCheck('S-10', doc),
      ..._scaleProblems('S-10', doc),
    ],
    layoutProblems: const <String>[],
  );
}

/// S-11, one wall: the elevation, the plan and the numbers the design carries.
BuiltPlate wallPlate({
  required WallDesign wall,
  required double coverMm,
  required String project,
  DateTime? date,
  SheetLanguage language = SheetLanguage.english,
  double? fcu,
  double? fy,
}) {
  final doc = WallDxf(
    wall: wall,
    coverMm: coverMm,
    fcu: fcu,
    fy: fy,
    projectName: project,
    date: date,
    language: language,
  ).build();
  return BuiltPlate(
    number: 'S-11',
    title: 'WALL ${wall.input.id}',
    doc: doc,
    problems: <String>[
      ..._registerPaperCheck('S-11', doc),
      ..._scaleProblems('S-11', doc),
    ],
    layoutProblems: const <String>[],
  );
}

/// S-03A, one combined footing: the plan with both columns on it, a section
/// along the length, and the numbers the engine answers.
BuiltPlate combinedFootingPlate({
  required CombinedFootingDesign design,
  required String project,
  String mark = 'CF1',
  DateTime? date,
  SheetLanguage language = SheetLanguage.english,
}) {
  final doc = CombinedFootingDxf(
    design: design,
    mark: mark,
    projectName: project,
    date: date,
    language: language,
  ).build();
  return BuiltPlate(
    number: PlateRegister.footingDetails,
    title: 'COMBINED FOOTING $mark',
    doc: doc,
    problems: <String>[
      ..._registerPaperCheck(PlateRegister.footingDetails, doc),
      ..._scaleProblems(PlateRegister.footingDetails, doc),
    ],
    layoutProblems: const <String>[],
  );
}

/// The ribbed panel's shop drawing: the ribs at their own spacing, the topping
/// over them, and the blocks between them.
///
/// No sheet in the register covers it: a ribbed panel is a system the sheet
/// draws inside its own tab, and the set has no plate for it yet. The number is
/// the panel's own, so the drawing is not filed under a sheet that means
/// something else.
BuiltPlate ribbedSlabPlate({
  required Project project,
  required RibbedPanel panel,
  String? member,
  String lang = 'en',
}) {
  final doc = RibbedSlabDxf.document(
    project: project,
    panel: panel,
    member: member,
    lang: lang,
  );
  return BuiltPlate(
    number: panel.id,
    title: 'RIBBED PANEL ${panel.id}',
    doc: doc,
    // No sheet number in the register, so no paper of the set's: the panel's
    // own A3 is kept and said out loud, and the scale is still checked.
    problems: <String>[
      '${panel.id}: no sheet in the register covers a ribbed panel, so the set '
          // sheet: deliberately English - a refusal in BuiltPlate.problems, unread until the builder is wired
          'states no paper for it - the register takes a number before this is '
          'filed with the others',
      ..._scaleProblems(panel.id, doc),
    ],
    layoutProblems: const <String>[],
  );
}

/// One column as a shop drawing: the elevation and the section, in millimetres,
/// from the numbers the column engine designed it to.
///
/// The producer the writer never had: the sheet existed, the group it draws
/// existed, and nothing joined them - so the column's own drawing reached
/// nobody while the plate drew the sections through the bridge.
BuiltPlate columnShopPlate({
  required ColumnGroupResult group,
  required double coverMm,
  required String project,
  DateTime? date,
  SheetLanguage language = SheetLanguage.english,
}) {
  DxfDocument build(double plotScale) => ColumnDxf.document(
        project: Project(name: project),
        lang: language == SheetLanguage.arabic ? 'ar' : 'en',
        name: group.code,
        bMm: group.bMm,
        hMm: group.hMm,
        heightM: group.groupHeightM,
        coverMm: coverMm,
        barCount: group.barCount,
        barsPerFaceB: group.barsPerFaceB,
        barsPerFaceH: group.barsPerFaceH,
        barDiaMm: group.barDiaMm,
        stirrupDiaMm: group.stirrupDiaMm,
        stirrupEndMm: group.stirrupEndMm,
        stirrupMidMm: group.stirrupMidMm,
        confineLengthMm: group.confineLengthMm,
        asProvidedMm2: group.asProvidedMm2,
        asMinMm2: group.asMinMm2,
        date: date,
        plotScale: plotScale,
      );
  final first = build(20);
  final fits = _fittingDenominator(first) ?? 20;
  final doc = fits == 20 ? first : build(fits);
  return BuiltPlate(
    number: 'S-06',
    title: 'COLUMN ${group.code}',
    doc: doc,
    problems: <String>[
      ..._registerPaperCheck('S-06', doc),
      ..._scaleProblems('S-06', doc),
    ],
    layoutProblems: const <String>[],
  );
}
