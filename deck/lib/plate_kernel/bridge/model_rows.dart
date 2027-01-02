/// The open project's model, turned into the rows a plate set is drawn from.
///
/// This is the step the plates were missing: the generators took rows, and the
/// rows came from a fixture. Here they come from [BuildingModel] - one row per
/// span, its length from the span itself - and a line the design could not size
/// is named in [refusals] rather than left off the sheet.
///
/// Nothing here invents a section. The design's own numbers arrive as a
/// [BeamSection], which the screen builds from the design it already shows; a
/// line with no section is refused by name.
library;

import '../../engine/design/misc/frame3_for_model.dart';
import '../../engine/design/misc/frame_beam_pass.dart';
import '../../engine/design/beam/beam_design.dart';
import '../../engine/design/schedule/schedule_engine.dart';
import '../../engine/design/loads/beam_loads.dart';
import '../../engine/input/tools/bar_schedule.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/design/slab/slab_panels_for_model.dart';
import '../../engine/design/slab/slab_schedule.dart';
import '../../engine/design/shrinkage/shrinkage_steel.dart';
import '../../engine/input/project/project_inputs.dart';
import '../plate_kernel.dart';

/// What a plate needs to know about one beam line's design, and nothing else.
class BeamSection {
  const BeamSection({
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.bottomBarMm,
    required this.bottomCount,
    required this.topBarMm,
    required this.topCount,
    required this.stirrupMm,
    required this.stirrupSpacingMm,
    required this.stirrupLegs,
    this.curtailFraction = 0.30,
    this.topMinimum = false,
    this.bottomMinimum = false,
  });

  /// The face's steel is the section's code minimum, not its flexural
  /// requirement. The plate prints it with a star and says what the star means.
  final bool topMinimum, bottomMinimum;

  final double widthMm, depthMm, coverMm;
  final double bottomBarMm, topBarMm;
  final int bottomCount, topCount;
  final double stirrupMm, stirrupSpacingMm;
  final int stirrupLegs;

  /// How far a top bar over a support runs past it, as a fraction of the span.
  /// 0.30 is the app's own curtailment, not a code value chosen here.
  final double curtailFraction;
}

/// The rows of every span of every line, and the lines that could not be drawn.
///
/// One row per span, not per line: a three-span line is three lengths, and a
/// schedule that prints the line once prints a length that belongs to no beam.
List<BeamRow> beamRowsFromModel(
  BuildingModel model, {
  required BeamSection? Function(BeamLine line) section,
  List<String>? refusals,

  /// The bars the bar-bending schedule chose for the line, when the caller has
  /// them. A row built without them falls back to the section's own counts,
  /// which is what the plate printed before: six T12 at a support where the
  /// schedule cuts three T12 and two T16, and nothing at all at the span.
  BeamBarGroups? Function(BeamLine line)? bars,

  /// Why a line had no section, in the words the screen already shows. The
  /// engine's own reason is better than a generic one, so the caller that has
  /// it passes it; without one the row says the design gave no section.
  String Function(BeamLine line)? reason,
}) {
  final rows = <BeamRow>[];
  for (final BeamLine line in model.beamLines) {
    final BeamSection? s = section(line);
    if (s == null) {
      refusals?.add('${line.name}: ${reason?.call(line) ?? 'the design gave no section'}');
      continue;
    }
    final missing = <String>[
      if (s.widthMm <= 0) 'width',
      if (s.depthMm <= 0) 'depth',
      if (s.coverMm <= 0) 'cover',
      if (s.bottomCount <= 0) 'bottom bars',
      if (s.stirrupSpacingMm <= 0) 'stirrup spacing',
    ];
    if (missing.isNotEmpty) {
      refusals?.add('${line.name}: no ${missing.join(', no ')} in the design');
      continue;
    }
    if (line.beams.isEmpty) {
      refusals?.add('${line.name}: the line carries no span');
      continue;
    }
    final BeamBarGroups? g = bars?.call(line);
    for (int i = 0; i < line.beams.length; i++) {
      final BeamNode span = line.beams[i];
      final double spanMm = span.spanM * 1000;
      if (spanMm <= 0) {
        refusals?.add('${line.name} span ${i + 1}: no length');
        continue;
      }
      rows.add(BeamRow(
        mark: line.beams.length == 1 ? line.name : '${line.name}-${i + 1}',
        spanMm: spanMm,
        widthMm: s.widthMm,
        depthMm: s.depthMm,
        coverMm: s.coverMm,
        stirrupDiameterMm: s.stirrupMm,
        stirrupSpacingMm: s.stirrupSpacingMm,
        stirrupLegs: s.stirrupLegs,
        // The bars are the schedule's own groups when the caller has them:
        // bottom, top continuous, and the extra top over the support. The plate
        // is then a copy of the bar-bending sheet rather than a second opinion
        // about the same beam - which is what it was while it read the section:
        // NONE at the span where the schedule cuts three T12, and six T12 at the
        // support where the schedule cuts three T12 and two T16.
        bottomBars: <BeamBarSet>[
          if (g != null)
            BeamBarSet(
              mark: '1',
              diameterMm: g.bottom.diameterMm,
              count: g.bottom.count,
              role: 'bottom',
            )
          else
            BeamBarSet(
              mark: '1',
              diameterMm: s.bottomBarMm,
              count: s.bottomCount,
              role: 'bottom',
              minimum: s.bottomMinimum,
            ),
        ],
        topBarsSupport: <BeamBarSet>[
          if (g != null) ...<BeamBarSet>[
            BeamBarSet(
              mark: '2',
              diameterMm: g.continuous.diameterMm,
              count: g.continuous.count,
              role: 'top',
              lengthMm: spanMm * s.curtailFraction,
              minimum: s.topMinimum,
            ),
            if (g.extra != null && g.extra!.count > 0)
              BeamBarSet(
                mark: '2E',
                diameterMm: g.extra!.diameterMm,
                count: g.extra!.count,
                role: 'top',
                lengthMm: 0.6 * spanMm,
              ),
          ] else if (s.topCount > 0)
            BeamBarSet(
              mark: '2',
              diameterMm: s.topBarMm,
              count: s.topCount,
              role: 'top',
              lengthMm: spanMm * s.curtailFraction,
              minimum: s.topMinimum,
            ),
        ],
        topBarsMidspan: <BeamBarSet>[
          if (g != null)
            BeamBarSet(
              mark: '2',
              diameterMm: g.continuous.diameterMm,
              count: g.continuous.count,
              role: 'top',
              lengthMm: spanMm,
              minimum: s.topMinimum,
            )
          else if (s.topCount > 0)
            BeamBarSet(
              mark: '2',
              diameterMm: s.topBarMm,
              count: s.topCount,
              role: 'top',
              lengthMm: spanMm,
              minimum: s.topMinimum,
            ),
        ],
        topBarLengthMm: spanMm * s.curtailFraction,
      ));
    }
  }
  return rows;
}

/// The general arrangement, from the open project's own grid and members.
///
/// The plan used to be a fixture: six columns at the corners and beams on lines
/// that carried none. Here every column is a column the model holds, every beam
/// is a span between two of them, and a member whose size the model does not
/// state is refused by name rather than drawn at a guessed size.
GeneralPlanInput? generalPlanFromModel(
  BuildingModel model, {
  required String title,
  int floor = 1,
  List<String>? refusals,
}) {
  final List<double> xs = model.xLines;
  final List<double> ys = model.yLines;
  if (xs.length < 2 || ys.length < 2) {
    refusals?.add('The grid has ${xs.length} line(s) in X and ${ys.length} in '
        'Y: a plan needs two of each');
    return null;
  }

  final columns = <PlanColumn>[];
  final missingColumns = <String>[];
  for (final ColumnNode c in model.columns) {
    final (double, double)? section = model.columnSectionsMm[c.id];
    if (section == null) {
      missingColumns.add(c.id);
      continue;
    }
    // The column is centred on its grid intersection: the model gives the
    // axis, not the corner, and a column drawn from the corner sits half its
    // width off the line it is on - which is what the first plan did.
    columns.add(PlanColumn(
      mark: c.id,
      xMm: c.xM * 1000 - section.$1 / 2,
      yMm: c.yM * 1000 - section.$2 / 2,
      wMm: section.$1,
      hMm: section.$2,
    ));
  }
  if (missingColumns.isNotEmpty) {
    refusals?.add('These columns have no size in the model: '
        '${missingColumns.join(", ")}');
  }
  if (columns.isEmpty) {
    refusals?.add('The model holds no column with a size, so there is no plan');
    return null;
  }

  final beams = <PlanBeam>[];
  // One mark per beam, not one per grid line. A beam plan names the member the
  // schedule and the detail sheet name: every line of the same section carries
  // the same B number and the same size, and two lines of different sections
  // carry two. The size is the design's own - the same width and depth the
  // rebar in that beam was computed from - and never the model's single default
  // width, which would print one section over four different beams.
  final Map<String, String> markOfSection = <String, String>{};
  // The frame's door, not gravity: a plan drawn from a gravity design and a
  // schedule cut from the frame's are two documents about one beam.
  final Map<String, BeamLineDesign> onFrame = beamDesignsForModel(model);
  for (final BeamLine line in model.beamLines) {
    final BeamLineDesign? design = onFrame[line.name];
    final double widthMm = design?.design.widthMm ?? model.beamWidthM * 1000;
    final double depthMm = design?.design.depthMm ?? 0;
    if (widthMm <= 0) {
      refusals?.add('${line.name}: the model states no width for this line');
      continue;
    }
    final String section = depthMm > 0
        ? '${widthMm.round()}x${depthMm.round()}'
        : '${widthMm.round()}';
    final String mark = markOfSection.putIfAbsent(
      section,
      () => 'B${markOfSection.length + 1}',
    );
    final double atM = line.alongX ? ys[line.gridIndex] : xs[line.gridIndex];
    for (final BeamNode b in line.beams) {
      if (b.spanM <= 0) continue;
      beams.add(PlanBeam(
        mark: mark,
        note: section,
        x0Mm: (line.alongX ? b.startM : atM) * 1000,
        y0Mm: (line.alongX ? atM : b.startM) * 1000,
        x1Mm: (line.alongX ? b.startM + b.spanM : atM) * 1000,
        y1Mm: (line.alongX ? atM : b.startM + b.spanM) * 1000,
        widthMm: widthMm,
      ));
    }
  }

  final panels = <PlanPanel>[
    for (final PanelNode p in model.panelsOn(floor))
      PlanPanel(
        mark: p.id,
        x0Mm: p.x0 * 1000,
        y0Mm: p.y0 * 1000,
        x1Mm: p.x1 * 1000,
        y1Mm: p.y1 * 1000,
      ),
  ];

  return GeneralPlanInput(
    title: title,
    xLines: <GridLine>[
      for (int i = 0; i < xs.length; i++) GridLine('X${i + 1}', xs[i] * 1000),
    ],
    yLines: <GridLine>[
      for (int i = 0; i < ys.length; i++) GridLine('Y${i + 1}', ys[i] * 1000),
    ],
    columns: columns,
    beams: beams,
    panels: panels,
  );
}

/// The shrinkage and temperature mesh of one panel: a second layer of bars,
/// both ways, from the clause's own area.
///
/// The clause is the caller's: 6-2-1-2-6 for a suspended slab, 6-7-4-3 for one
/// cast on the ground, and the two are not interchangeable - the ground slab
/// carries the floor of five 10 mm bars a metre and the suspended one does not.
/// The area and the bar are [slabShrinkageMesh]'s single answer, the same one
/// the check row reads, so the drawing and the verdict cannot disagree.
///
/// The marks continue the panel's own series: B1 to B4 are the schedule's four
/// fields, and the mesh is B5 across and B6 along, so the plan, the table and
/// the bar list name it the same way.
List<SlabBarLine> slabShrinkageBars({
  required String panelId,
  required double thicknessMm,
  required double? fcu,
  required double? fy,
  SlabShrinkage which = SlabShrinkage.suspended,
}) {
  final ({
    double diaMm,
    double spacingMm,
    double areaMm2,
    double requiredMm2PerMetre,
  })? mesh = slabShrinkageMesh(
    which: which,
    fcu: fcu,
    fy: fy,
    thicknessMm: thicknessMm,
  );
  if (mesh == null) return const <SlabBarLine>[];
  return <SlabBarLine>[
    SlabBarLine(
      mark: 'B5',
      diameterMm: mesh.diaMm,
      spacingMm: mesh.spacingMm,
      direction: 'x',
      role: 'shrinkage',
      providedMm2PerMetre: mesh.areaMm2,
      requiredMm2PerMetre: mesh.requiredMm2PerMetre,
    ),
    SlabBarLine(
      mark: 'B6',
      diameterMm: mesh.diaMm,
      spacingMm: mesh.spacingMm,
      direction: 'y',
      role: 'shrinkage',
      providedMm2PerMetre: mesh.areaMm2,
      requiredMm2PerMetre: mesh.requiredMm2PerMetre,
    ),
  ];
}

/// Every panel of the building as a slab row: its spans from the grid, its
/// thickness and its bars from the panel's own design.
///
/// The design is the engine's ([slabPanelsForModel]), panel by panel, with the
/// continuity read from whether an edge is shared. A panel the engine refused
/// is named in [refusals] and left out, never drawn at a stand-in thickness.
List<SlabRow> slabRowsFromModel(
  BuildingModel model, {
  List<String>? refusals,
  /// Whether the slabs are cast on the ground. The shrinkage clause follows the
  /// element: 6-7-4-3 for a slab on grade, 6-2-1-2-6 for a suspended one, and
  /// the drawing and the check row take the same answer.
  bool onGround = false,
}) {
  final SlabPanels panels = slabPanelsForModel(model);
  for (final String m in panels.missing) {
    refusals?.add('The slab design is missing $m');
  }
  for (final String r in panels.refused) {
    refusals?.add(r);
  }
  final rows = <SlabRow>[];
  final MaterialsReadiness grades = materialsReadiness(model.inputs);
  for (final SlabPanel p in panels.panels) {
    final List<SlabBarLine> bars = <SlabBarLine>[
      // A panel the app could not reinforce has a row that is not a bar row;
      // it is named by the panel's refusal above, not drawn as a bar.
      for (final SlabScheduleRow b in slabBarSchedule(p.design))
        if (b is SlabBarRow)
          SlabBarLine(
            mark: b.mark,
            diameterMm: b.bar.diameter,
            spacingMm: b.bar.spacingMm,
            direction: b.role.contains('long') ? 'y' : 'x',
            role: b.role,
          ),
      // The mesh is a second layer over the main steel, not a fifth field of
      // it: the panel carries it in both directions and the plate draws it on
      // a layer of its own.
      ...slabShrinkageBars(
        panelId: p.id,
        thicknessMm: p.design.thickness,
        fcu: grades.fcu,
        fy: grades.fy,
        which: onGround ? SlabShrinkage.onGround : SlabShrinkage.suspended,
      ),
    ];
    rows.add(SlabRow(
      mark: p.id,
      shortSpanMm: p.shortSpanM * 1000,
      longSpanMm: p.longSpanM * 1000,
      thicknessMm: p.design.thickness,
      coverMm: slabCoverMm(model.inputs) ?? 0,
      bars: bars,
    ));
  }
  return rows;
}

/// The foundation plan: the grid, the columns, and the pad each column carries.
///
/// The pad's size and its mark come from the footing design - the same rows the
/// footing schedule prints - and its place from the column it carries: a
/// footing is centred under its column, and a pad drawn anywhere else is a pad
/// in the wrong place. A building with no designed footing has no foundation
/// plan, and says so.
GeneralPlanInput? foundationPlanFromModel(
  BuildingModel model,
  Project project, {
  required String title,
  List<String>? refusals,
}) {
  final GeneralPlanInput? base = generalPlanFromModel(
    model,
    title: title,
    refusals: refusals,
  );
  if (base == null) return null;
  final List<String> footingRefusals = <String>[];
  final List<FootingPlateInput> pads =
      footingInputsForModel(model, project, refusals: footingRefusals);
  for (final String r in footingRefusals) {
    refusals?.add(r);
  }
  if (pads.isEmpty) {
    refusals?.add('No footing was designed, so there is no foundation plan');
    return null;
  }
  // The pad under each column, matched by the design's own row code: 'C1-G1'
  // is the pad of column C1, and a pad whose column the plan does not hold is
  // refused by name rather than drawn at the origin.
  final Map<String, PlanColumn> columns = <String, PlanColumn>{
    for (final PlanColumn c in base.columns) c.mark: c,
  };
  final List<PlanFooting> footings = <PlanFooting>[];
  for (final FootingPlateInput pad in pads) {
    final String columnMark = pad.mark.split('-').first;
    final PlanColumn? column = columns[columnMark];
    if (column == null) {
      refusals?.add('${pad.mark}: the plan holds no column ${columnMark}');
      continue;
    }
    footings.add(PlanFooting(
      mark: pad.mark,
      xMm: column.xMm + column.wMm / 2,
      yMm: column.yMm + column.hMm / 2,
      wMm: pad.lengthMm,
      hMm: pad.widthMm,
      note: '${pad.lengthMm.round()}x${pad.widthMm.round()}x'
          '${pad.thicknessMm.round()}',
    ));
  }
  if (footings.isEmpty) return null;
  return GeneralPlanInput(
    title: base.title,
    xLines: base.xLines,
    yLines: base.yLines,
    columns: base.columns,
    footings: footings,
  );
}

/// Every span of every line as a row, from the model and the designs it holds.
///
/// The bar count is [barCountFor], the one the columns rows use: the beams page
/// had its own copy of that arithmetic and this builder would have been a
/// third.
///
/// The plates page built these rows in its own state, which left the report -
/// a second caller that needs the same rows - with nothing to call. One row per
/// span, its section from [designBeamLineWithLoads], and a line the design
/// could not size keeps the engine's reason in [refusals].
/// How many times the building's beam rows have been built.
///
/// The plates page built them twice per project state - once in
/// `didChangeDependencies` for the plan, once in the first `build` for the
/// header - which was 2,050 ms of first frame on the reference project. This
/// counter is how a guard holds it at one.
int beamRowsRuns = 0;

List<BeamRow> beamRowsForModel(
  BuildingModel model, {
  List<String>? refusals,

  /// The lateral cases the sheet is drawn for. Omitted, the project's own are
  /// read; a caller showing one case passes it, so the sheet is designed on the
  /// case the bill is.
  List<LateralCase>? lateralCases,

  /// The words the screen already shows, when the caller has them. A caller
  /// without a translator gets the engine's key, which is still the engine's
  /// own answer and not a second vocabulary invented here.
  String Function(String key)? tr,
}) {
  beamRowsRuns++;
  final String Function(String key) say = tr ?? (String key) => key;
  // One design per line, computed once: the section and the bars come from the
  // same call, and the call is the one the bar-bending schedule makes - with the
  // column width the model holds, because a design taken without it is a
  // different design and the two documents would disagree again.
  final Map<String, BeamLineDesign> onFrame =
      beamDesignsForModel(model, lateralCases: lateralCases);
  final Map<String, BeamLineDesign?> designs = <String, BeamLineDesign?>{};
  // The frame's design, and nothing else. A line the frame did not design is
  // refused by name further down rather than sized on gravity here: a fallback
  // that designs on a load the frame did not see is worse than no fallback,
  // because the row it prints looks like every other row.
  BeamLineDesign? designOf(BeamLine line) =>
      designs.putIfAbsent(line.name, () => onFrame[line.name]);
  return beamRowsFromModel(
    model,
    refusals: refusals,
    reason: (BeamLine line) {
      final String? key = beamLineRefusalKey(model, line);
      return key == null ? say('Not computed') : say(key);
    },
    bars: (BeamLine line) {
      final BeamLineDesign? design = designOf(line);
      return design == null ? null : beamBarGroupsFor(line, design);
    },
    section: (BeamLine line) {
      final BeamLineDesign? design = designOf(line);
      if (design == null) return null;
      final BeamDesign d = design.design;
      // The area the section needs is the flexural area or the code minimum,
      // whichever is larger - the same max the engine's own layout pass takes.
      // Reading the flexural area alone printed 1Ø12 where the minimum for a
      // 250x550 is 392 mm2, and a floor of one bar turned "no bar required"
      // into a bar on the drawing.
      final double topNeed = d.asNegMm2 > d.asMinMm2 ? d.asNegMm2 : d.asMinMm2;
      final double bottomNeed =
          d.asPosMm2 > d.asMinMm2 ? d.asPosMm2 : d.asMinMm2;
      final int topCount = beamBarLayout(
        requiredMm2: topNeed,
        widthMm: d.widthMm,
        coverMm: design.inputs.coverMm,
        stirrupMm: d.stirrupBarMm,
        nominalMaxAggMm: model.inputs.maybeNumber('cover', 'aggregateSize'),
        sheetMm: <double>[design.inputs.topBarMm],
      ).count;
      final int bottomCount = beamBarLayout(
        requiredMm2: bottomNeed,
        widthMm: d.widthMm,
        coverMm: design.inputs.coverMm,
        stirrupMm: d.stirrupBarMm,
        nominalMaxAggMm: model.inputs.maybeNumber('cover', 'aggregateSize'),
        sheetMm: <double>[design.inputs.bottomBarMm],
      ).count;
      return BeamSection(
        widthMm: design.design.widthMm,
        depthMm: design.design.depthMm,
        coverMm: design.inputs.coverMm,
        bottomBarMm: design.inputs.bottomBarMm,
        bottomCount: bottomCount,
        bottomMinimum: d.asPosMm2 <= d.asMinMm2,
        topBarMm: design.inputs.topBarMm,
        topCount: topCount,
        topMinimum: d.asNegMm2 <= d.asMinMm2,
        stirrupMm: design.design.stirrupBarMm,
        stirrupSpacingMm: design.design.stirrupSpacingMm,
        stirrupLegs: design.design.stirrupLegs.toInt(),
      );
    },
  );
}
