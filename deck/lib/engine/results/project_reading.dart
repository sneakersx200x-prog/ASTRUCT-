// The chain: a project and its model in, the designs and the bill out.
//
// This is reading and computing, not drawing: it was inside the results screen,
// where the report's own quantity sheet had no way to reach it, and a sheet that
// recomputes a bill is a second answer to one question. The screen and the sheet
// both call this now, so the numbers on the page and the numbers on the paper
// come from one run.
//
// Keys, not sentences: what this returns about a refusal is a flag and the list
// of what is missing, and the reader says it in its own language. A sentence
// built here would be built in whatever language the caller happened to have set
// when it ran, and the English sheet would print Arabic.

import '../design/column/column_engine.dart';
import '../design/column/columns_config_of.dart';
import '../design/column/effective_length.dart';
import '../design/foundation/footing_engine.dart';
import '../design/foundation/pile_cap_from_model.dart';
import '../design/loads/beam_loads.dart';
import '../design/misc/frame_beam_pass.dart';
import '../input/project/crack_section.dart';
import '../design/misc/frame3_for_model.dart';
import '../design/model/building_model.dart';
import '../design/model/footings_for_3d.dart' show kFootingsModule;
import '../design/quantities/concrete_rows.dart';
import '../design/quantities/project_materials.dart';
import '../design/quantities/quantity_board.dart';
import '../design/quantities/wall_takeoff.dart';
import '../design/walls/wall_engine.dart';
import '../design/walls/walls_for_model.dart';
import '../design/walls/walls_inputs_of.dart';
import '../../plan_editor/plan_source.dart'
    show PlanOpening, PlanSource, PlanWall, planSourceOf;
import '../design/schedule/schedule_engine.dart';
import '../design/slab/slab_ribbed_for_model.dart';
import '../design/slab/slab_panels_for_model.dart';
import '../design/quantities/stair_quantities.dart';
import '../design/schedule/bar_schedules.dart';
import '../design/stair/stair_detailing.dart';
import '../design/beam/beam_crack.dart';
import '../design/slab/slab_two_way.dart';
import '../input/materials/material_inputs.dart';
import '../input/project/project.dart';
import '../input/project/geotech_project.dart';
import '../input/project/soil_inputs.dart' show foundingDepthOf, soilDensityOf;
import '../input/project/project_inputs.dart';
import '../design/foundation/tie_beam_engine.dart';
import '../../l10n/l10n.dart';
import 'footing_seismic.dart';
import 'seismic_base_shear.dart';
import 'lateral_cases.dart';
import 'service_ratio_read.dart' show serviceRatioReadOf;

/// One reading of one project: the designs, the bill and the materials, all
/// from the same run.
/// How many times a whole reading has been computed in this process.
///
/// The app has one reading per project state, computed off the UI thread. This
/// counter is how a guard proves that nothing else computes a second one: a
/// count cannot pass on a fast machine, and a reading is the most expensive
/// thing the app does.
int readingRuns = 0;

class ProjectReading {
  const ProjectReading({
    required this.grades,
    this.pileCaps,
    required this.columns,
    this.columnsMissing = const <String>[],
    this.footingsMissing = const <String>[],
    this.beams = const <({BeamLine line, BeamLineDesign design})>[],
    this.beamRefusals =
        const <({BeamLine line, String key, List<String> args})>[],
    this.slabOnGround = false,
    this.stairCrack,
    this.stairDetail,
    required this.footings,
    required this.schedule,
    required this.board,
    required this.materials,
    required this.rows,
    required this.slabPanels,
    required this.lateralCases,
    required this.footingSeismic,
    required this.billEmpty,
    this.assumedFootingInputs = const <String>[],
    this.slabs,
    this.tensionZoneEndMm,
    this.tieBeams,
    this.walls = const <WallDesign>[],
    this.wallRefusals = const <String>[],
    this.model,
    this.project,
  });

  /// The model the reading was built from.
  ///
  /// The frame's counts are the building's own grid - how many lines carry a
  /// frame, and how many columns one frame stands on - and the grid is a
  /// property of the model, not of any design in this reading. Carried here so
  /// a row can ask the building instead of being handed a number.
  final BuildingModel? model;

  /// The project the reading was built from: the engineer's own counts live
  /// there (how many frames he says resist), and a row that needs one asks the
  /// project rather than being handed a copy that can drift.
  final Project? project;

  /// The grades the project states, and the ones it does not. Empty [unset]
  /// means the chain ran; a name in it means nothing below was designed.
  final MaterialsReadiness grades;

  /// The pile caps under this building's columns, or null when the project has
  /// no cap at all.
  ///
  /// The reading carried no caps, so `checkOfCapRow` - the one bridge from a
  /// `CapCheck` to a row on the checks tab - had no caller and no data: the
  /// strut and the two node rows never reached the tab, whatever they cited.
  final PileCapsFromModel? pileCaps;

  final ColumnsDesign? columns;

  /// What the column design was refused for, named one field at a time, when
  /// the grades were there and the design still produced no group. Empty when
  /// the columns were designed, and empty when there was nothing to refuse.
  ///
  /// Without this the results board read "no column has been designed" for a
  /// column the engine had refused by name: the sheet's index printed the
  /// reason and the screen did not, so the paper said more than the app.
  final List<String> columnsMissing;

  /// The footings' own refusal list, in the same shape as [columnsMissing]: the
  /// footings are a design and not a list of them, so a project that cannot
  /// design one had nowhere to say why and answered with a null.
  final List<String> footingsMissing;

  /// The beams, one design per line the grid draws.
  ///
  /// The element an engineer designs most had no entry here at all: the reading
  /// carried columns, footings and slabs, so the verification tab could not list
  /// a beam check however many the engine made.
  final List<({BeamLine line, BeamLineDesign design})> beams;

  /// The beam lines the engine refused, with the key and the slots its sentence
  /// takes. A line whose design came back null used to vanish from the sheet
  /// with nothing said: the reader counted six lines, the grid had seven, and
  /// no page told him which one was missing or why.
  final List<({BeamLine line, String key, List<String> args})> beamRefusals;

  /// Whether the slabs are cast on the ground rather than suspended.
  ///
  /// The two are different elements with different clauses - 6-7-4-3 for the
  /// slab on the ground, 6-2-1-2-6 for the suspended one - and the same ratios
  /// do not make them the same check. Defaults to false: a building's floor
  /// slabs are suspended unless the project says otherwise, and a default that
  /// claimed they were on the ground would apply a clause the engineer never
  /// entered.
  final bool slabOnGround;

  /// The stair's crack width, from the detail the bill builds for it.
  final BeamCrackResult? stairCrack;

  /// The stair's whole detail, refused or not: the checks it made and the
  /// sentence it refused with. The reading kept only the crack, so a stair that
  /// did not fit its opening was a null and reached the verification tab as
  /// nothing at all - a building whose stair was never designed read as a
  /// building with every element checked.
  final StairDetail? stairDetail;
  final FootingsDesign? footings;

  /// The ties between the pads, designed from the footings this reading made.
  ///
  /// The chain built them and handed them to the bill, and nothing else could
  /// read them: a family the sheet prints a row for and the report had no way
  /// to reach. They are data here like every other design.
  final TieBeamDesign? tieBeams;

  /// The walls the model holds, designed. One reader for the sheet, the card
  /// and the bill: a wall designed on its own page and read by nothing else
  /// carried its concrete and its steel in no total.
  final List<WallDesign> walls;

  /// Why the walls were refused, when they were: the engine's own sentences.
  final List<String> wallRefusals;
  final BarSchedule? schedule;
  final QuantityBoard? board;
  final ProjectMaterials? materials;
  final List<ConcreteRow> rows;

  /// The panels the slab was designed on. Carried out of the reading so a check
  /// row can compare the thickness the man entered with the one the deflection
  /// route asks for, on the panel that decides it: the two numbers come from
  /// one run, and a reader sees them side by side.
  final SlabPanels slabPanels;

  /// The project's own lateral cases and its seismic axial, read once here so a
  /// reader does not pay for the seismic run a second time.
  final LateralCases lateralCases;
  final FootingSeismic? footingSeismic;

  /// The inputs the footing design was given a declared default for, because
  /// the project states none. Empty when every one of them came from the
  /// project.
  final List<String> assumedFootingInputs;

  /// The panels this reading designed, or null when the model could not be
  /// designed (a missing grade, a missing cover). Held so the slab's clause
  /// rows reach the same check list as the footings': a panel designed and not
  /// listed was a slab the board said nothing about.
  final SlabPanels? slabs;

  /// Where the slab's tension zone ends, measured from the support face, mm.
  /// Null when the project does not hold it, which is the state the item-2 row
  /// reports: the schedule does not compute a tension-zone end, so the one
  /// number that would close that row is an input until the analysis gives it.
  final double? tensionZoneEndMm;

  /// True when the bill came back with no member at all: the reader says so in
  /// its own words instead of drawing an empty table.
  final bool billEmpty;

  /// Read the project. Expensive: the column design solves every beam line and
  /// the footings design runs the whole chain, so this is called once per change
  /// of the project's values and not once per rebuild.
  static ProjectReading read({
    required Project project,
    required BuildingModel model,
  }) {
    readingRuns++;
    final ProjectInputs inputs = ProjectInputs(
      project: project,
      beamWidthMm: model.beamWidthM * 1000,
      columnLeastDimensionMm: model.columnSideM * 1000,
    );
    final MaterialsReadiness grades = materialsReadiness(inputs);
    QuantityBoard? board;
    ProjectMaterials? materials;
    ColumnsDesign? columns;
    List<String> columnsMissing = const <String>[];
    List<String> footingsMissing = const <String>[];
    FootingsDesign? footings;
    BarSchedule? schedule;
    PileCapsFromModel? pileCaps;
    SlabPanels? slabs;
    SlabPanels? slabPanelsRead;
    List<({BeamLine line, BeamLineDesign design})> beams =
        const <({BeamLine line, BeamLineDesign design})>[];
    final List<({BeamLine line, String key, List<String> args})> beamRefusals =
        <({BeamLine line, String key, List<String> args})>[];

    List<ConcreteRow> rows = const <ConcreteRow>[];
    List<SlabPanel> slabPanelList = const <SlabPanel>[];
    BeamCrackResult? stairCrack;
    StairDetail? stairDetail;
    TieBeamDesign? tieBeams;
    List<WallDesign> wallDesigns = const <WallDesign>[];
    final List<String> wallRefusals = <String>[];
    bool billEmpty = false;
    List<String> assumedFootingInputs = const <String>[];
    final LateralCases lateralCases = lateralCasesOf(project, model: model);
    final FootingSeismic? footingSeismic = footingSeismicOf(project);
    if (grades.complete) {
      // The cases go into the config, so the design's own gate on a seismic
      // project with no case can fire. It could not before: every config this
      // app built carried no `seismic` at all, and a 64 m building - whose
      // seismic run stops at 8-b-2 p.156, the 60 m limit of the period formula
      // - was designed on gravity with a table that read complete.
      ColumnsConfig columnsConfig = columnsConfigOf(
        model: model,
        project: project,
        fcu: grades.fcu,
        fy: grades.fy,
        seismicProject: seismicReportOf(project) != null,
        lateralCases: lateralCases.cases,
      );
      // The bar is a design output and the cover is a function of the bar: the
      // loop runs the design, reads the cover for the bar it settled on, and
      // runs it again. It lives in the engine, where it is tested without a
      // project and a screen.
      columns = designWithCoverForItsBar(
        designAt: (ColumnsConfig c) =>
            modelColumnDesignSettled(model, lateralCases.cases, c),
        configFor: (double largestBarMm) => columnsConfigOf(
          model: model,
          project: project,
          fcu: grades.fcu,
          fy: grades.fy,
          seismicProject: seismicReportOf(project) != null,
          lateralCases: lateralCases.cases,
          largestBarMm: largestBarMm == 0
              ? ColumnsConfig.defaultBarDiaMm
              : largestBarMm,
        ),
      );
      columnsConfig = columns!.config;
      // The design is in hand and it refused: the config names what it is
      // missing, one field at a time, and the board prints that instead of
      // saying no column exists.
      if (columns!.groups.every((ColumnGroupResult g) => !g.active) &&
          columnsConfig.missing.isNotEmpty) {
        columnsMissing = List<String>.of(columnsConfig.missing);
      }
      // One design per beam line, from the same loads the beam's own page
      // reads: a second load build here would be a second number for one beam.
      final List<({BeamLine line, BeamLineDesign design})> built =
          <({BeamLine line, BeamLineDesign design})>[];
      // The frame's envelope, solved once for the building: a beam standing
      // under a wind or seismic case is not sized as if the case were absent.
      final Map<String, BeamLineDesign> onFrame = beamDesignsFor(
        model,
        fcu: grades.fcu,
        fy: grades.fy,
        lateralCases: lateralCases.cases,
      );
      for (final BeamLine line in model.beamLines) {
        final BeamLineDesign? design =
            onFrame[line.name] ?? designBeamLineWithLoads(model, line);
        if (design != null) {
          built.add((line: line, design: design));
        } else {
          // The engine's own reason for this line, not a sentence composed
          // here: the key and its slots travel together and the sheet resolves
          // them in the reader's language.
          beamRefusals.add((
            line: line,
            key: beamLineRefusalKey(model, line) ??
                'the beam line is not designed',
            args: beamLineRefusalArgs(model, line),
          ));
        }
      }
      beams = built;
      final ({FootingsConfig config, List<String> assumed}) footingsInputs =
          footingsConfigOf(project, grades);
      assumedFootingInputs = footingsInputs.assumed;
      footings = footingsForModel(
        model,
        config: footingsInputs.config,
        seismic: footingSeismic,
        // The config the design settled on, not the one this file built before
        // the cover loop: the loop re-runs the design at the cover the bar it
        // settled on asks for, and that is the design the screen shows. Handing
        // the footings the earlier config gave them a column design the engine
        // itself had already rejected - a 20 mm bar in a 16 mm cover - and the
        // two agreed only while the bar landed on the default 16.
        columnsConfig: columns.config,
        // The design the page shows, handed over rather than designed again:
        // the footing set used to run the whole column design a third time on
        // the same model and the same cases.
        columnsDesign: columns,
        lateralCases: lateralCases.cases,
      );
      // One design of the panels, and everything downstream reads it: the
      // schedule's slab marks, the board's slab steel, and the check row that
      // compares the thickness the man entered with the one the clause asks
      // for. Designing them twice was how the concrete came to read one
      // thickness and the steel another.
      final SlabPanels slabPanels = slabPanelsForModel(model);
      slabPanelsRead = slabPanels;
      // One stair, one detail: the takeoff the bill uses, read for its crack.
      // The waist is a slab, and the design carries its own width now.
      final StairDetail? stair = grades.fcu == null || grades.fy == null
          ? null
          : stairDetailForSchedule(
              project: project,
              fcu: grades.fcu!,
              fy: grades.fy!,
              spaceInput: stairSpaceInputFor(model),
            );
      stairDetail = stair;
      stairCrack = () {
        final StairDetail? d = stair;
        if (d == null || d.refused) return null;
        for (final StairFlight f in d.flights) {
          final BeamCrackResult? c = f.design.crack;
          if (c != null) return c;
        }
        return null;
      }();
      slabs = slabPanels;
      slabPanelList = slabPanels.panels;
      final List<({String id, TwoWayDesign design})> panelList =
          <({String id, TwoWayDesign design})>[
            for (final SlabPanel p in slabPanels.panels)
              (id: p.id, design: p.design),
          ];
      schedule = scheduleForModel(
        model,
        fcu: grades.fcu,
        fy: grades.fy,
        lateralCases: lateralCases.cases,
        panels: panelList,
        // The ribbed panels are the slabs this project has when its type is
        // ribbed: a schedule that leaves them out prints a bill with no steel
        // where the ribbed slab's steel is.
        ribbed: ribbedPanelsForModel(model).panels,
      );
      // The ties, designed from the pads this reading already has: a family the
      // sheet prints a row for and the bill named without counting.
      final TieBeamDesign ties = tieBeamsForModel(
        model,
        footings,
        config: TieBeamConfig(fcu: grades.fcu, fy: grades.fy),
        // A seismic project's ties carry a force this build does not compute,
        // and the engine refuses rather than printing the clause minimum as a
        // design. The reading asks the same question the column design asks
        // (:251), so the two cannot answer it differently.
        seismic: seismicReportOf(project) != null,
      );
      tieBeams = ties;
      // Whether a pile cap belongs to this building at all: the cap page writes
      // its own inputs under this module, so a project that never had one is a
      // building with no cap - not a cap nobody measured.
      final bool pileCapInProject =
          project.has('pileCap', 'pileCount') ||
          project.has('pileCap', 'thickness');
      // The caps themselves, from the same builder the footings card and the
      // plate read: a second design here would be a second number for one cap.
      pileCaps = pileCapInProject
          ? pileCapsFromColumns(
              columns,
              config: pileDesignConfigOf(project),
              model: model,
            )
          : null;
      // The walls the plan holds, measured wall by wall: its own length, its
      // own height, its own openings. The brick is the project's own; a project
      // that states no brick gets no masonry section rather than a brick nobody
      // chose - a brick count on a default brick is a number about another
      // building.
      final MaterialInputsRead mats = MaterialInputs.read(project);
      final PlanSource plan = planSourceOf(project);
      final WallTakeoff? walls = mats.inputs == null || plan.walls.isEmpty
          ? null
          : wallTakeoffOf(
              walls: drawnWallsOf(
                <
                  ({
                    String id,
                    double lengthM,
                    double heightM,
                    double thicknessM,
                  })
                >[
                  for (final PlanWall w in plan.walls)
                    (
                      id: w.id,
                      lengthM: (w.b - w.a).distance,
                      heightM: w.heightM,
                      thicknessM: w.thicknessM,
                    ),
                ],
                <
                  ({
                    String id,
                    String wallId,
                    double fromM,
                    double widthM,
                    double heightM,
                    double sillM,
                  })
                >[
                  for (final PlanOpening o in plan.openings)
                    (
                      id: o.id,
                      wallId: o.wallId,
                      fromM: o.fromM,
                      widthM: o.widthM,
                      heightM: o.heightM,
                      sillM: o.sillM,
                    ),
                ],
                brick: mats.inputs!.externalBrick,
              ),
              brick: mats.inputs!.externalBrick,
            );
      // The walls, designed here so the bill and the card can count them. The
      // loads come from `wallsInputsOf`, the one reader the walls page, the
      // plate and the bar schedule already share.
      // A building with no wall is asked nothing: the walls' inputs read the
      // column bar, and the column bar reads the frame - a reading that went
      // looking for walls a project does not have would throw on a project
      // whose beams are not designed yet, which is not a wall's business.
      if ((model.walls ?? const <WallNode>[]).isNotEmpty) {
        wallDesigns = wallDesignsForModel(
          walls: model.walls!,
          inputs: wallsInputsOf(project, model),
          refusals: wallRefusals,
          project: project,
        );
      }
      board = QuantityBoard.of(
        model: model,
        columns: columns,
        footings: footings,
        schedule: schedule,
        tieBeams: ties,
        pileCapInProject: pileCapInProject,
        panels: panelList,
        walls: walls,
        wallDesigns: wallDesigns,
      );
      rows = <ConcreteRow>[
        ...slabRows(model),
        ...beamRows(
          model,
          model.beamDepthPerLine,
          // The sheet's own measure: the whole section, the strip over the beam
          // counted in the slab and in the beam as well. The bill prints the
          // other measure beside it as a comparison line.
          fullSection: true,
        ),
        ...columnRows(columns),
        // A pad weighed on an assumed density says so on its own row: a number
        // with a source is a number the reader can accept or replace.
        for (final ConcreteRow r in footingRows(footings))
          footingsInputs.assumed.isEmpty
              ? r
              : ConcreteRow(
                  id: r.id,
                  partId: r.partId,
                  member: r.member,
                  section: r.section,
                  volumeM3: r.volumeM3,
                  missing: r.missing,
                  missingId: r.missingId,
                  note: 'the densities are assumed, not from a soil report',
                ),
        // A footing set that came back empty says why, on the bill, in the
        // same shape as the parts below: an empty list of pads reads as a
        // building with no footings.
        if (footings != null && footings.results.isEmpty)
          ConcreteRow(
            id: 'footings',
            partId: 'footings',
            member: tr('Footings'),
            section: '',
            // Each reason is a key: the engine used to hand back one sentence
            // with the reasons joined, which the dictionary never held.
            missing: footings.skipped.isEmpty
                ? tr('no footing has been designed')
                : <String>[
                    for (final FootingSkipped s in footings.skipped)
                      for (final FootingReason r in s.reasons)
                        trf(r.key, r.args),
                  ].join(' · '),
            missingId: 'footings.not_computed',
          ),
        ...pileCapRows(null, inProject: pileCapInProject),
        ...tieBeamRows(ties),
        ...stairRows(model),
      ];
      billEmpty = rows.isEmpty;
      materials = projectMaterials(
        model: model,
        board: board,
        inputs: MaterialInputs.read(project),
      );
        } else {
      // The grades are not entered, so nothing inside this guard runs - and
      // until now nothing was said either. One gate, and it silenced four
      // elements at once: the board came back with no columns, no beams, no
      // footings and no slabs, and not one reason among them. The naming that
      // does exist for the columns (line 277) and the footings (line 489) sits
      // *inside* the guard, so it never ran on this path either.
      //
      // One reason and one key, carried by each element's own list: the reason
      // is the grades, and four keys would be four spellings of one fact. The
      // key travels to the dictionary like every other refusal; no sentence is
      // written here.
      const String gradesKey = 'element.refusal.grades';
      columnsMissing = <String>[gradesKey];
      footingsMissing = <String>[gradesKey];
      for (final BeamLine line in model.beamLines) {
        beamRefusals.add((
          line: line,
          key: gradesKey,
          args: beamLineRefusalArgs(model, line),
        ));
      }
      // The panels carry their own lists, and an empty reading that says
      // nothing is the sheet that looks complete: the refusal travels with the
      // panels even when there are none to travel with.
      slabPanelsRead = const SlabPanels(
        panels: <SlabPanel>[],
        missing: <String>[gradesKey],
        refused: <String>[],
        refusedPanels: <({String id, String key, List<String> args})>[],
      );
}
    return ProjectReading(
      grades: grades,
      pileCaps: pileCaps,
      columns: columns,
      columnsMissing: columnsMissing,
      footingsMissing: footingsMissing,
      beams: beams,
      beamRefusals: beamRefusals,
      slabOnGround: project.maybeNumber('model', 'slabOnGround') == 1,
      footings: footings,
      schedule: schedule,
      board: board,
      materials: materials,
      slabs: slabs,
      stairCrack: stairCrack,
      stairDetail: stairDetail,
      tensionZoneEndMm: project.maybeNumber('slab', 'tensionZoneEnd'),
      rows: rows,
      // The refusals travel with the panels. They were dropped here - the
      // reading built a SlabPanels with empty missing and refused lists - so a
      // refused panel reached the sheet as no panel at all, and the sheet
      // looked complete.
      slabPanels: SlabPanels(
        panels: slabPanelList,
        missing: slabPanelsRead?.missing ?? const <String>[],
        refused: slabPanelsRead?.refused ?? const <String>[],
        refusedPanels:
            slabPanelsRead?.refusedPanels ??
            const <({String id, String key, List<String> args})>[],
      ),
      lateralCases: lateralCases,
      footingSeismic: footingSeismic,
      billEmpty: billEmpty,
      assumedFootingInputs: assumedFootingInputs,
      tieBeams: tieBeams,
      walls: wallDesigns,
      wallRefusals: wallRefusals,
      model: model,
    project: project,
  );
  }
}

/// The two densities a footing is weighed with when the project states none.
///
/// Declared, not silent: a project with no soil report still needs a weight to
/// stand on, and a footing set that came back empty was read as a building with
/// no footings. The reader is told which numbers were assumed, so a pad sized on
/// 18 and 25 is a pad with a stated source and not a number from nowhere.
const double kAssumedSoilDensityKNm3 = 18;
const double kAssumedConcreteDensityKNm3 = 25;

/// The footings config the project states, or null when it is short a number.
({FootingsConfig config, List<String> assumed}) footingsConfigOf(
  Project project,
  MaterialsReadiness grades,
) {
  // The bearing pressure the design runs on: the soil card's number, or the
  // lowest q_all the boreholes give at the founding level - the same function
  // the 3D and the footings page read.
  final BearingRead bearingRead = bearingKpaOf(project);
  final double? qAllow = bearingRead.known ? bearingRead.kpa : null;
  final double? foundingDepth = foundingDepthOf(project).value;
  final double? cover = project.maybeNumber(kFootingsModule, 'cover');
  final double? fcu = project.maybeNumber(kFootingsModule, 'fcu') ?? grades.fcu;
  final double? fy = project.maybeNumber(kFootingsModule, 'fy') ?? grades.fy;
  final double? serviceRatio = serviceRatioReadOf(project).ratio;
  final double? soilDensity = soilDensityOf(project).value;
  final double? concreteDensity = project.maybeNumber(
    kFootingsModule,
    'concreteDensity',
  );
  if (qAllow == null ||
      foundingDepth == null ||
      cover == null ||
      fcu == null ||
      fy == null ||
      serviceRatio == null) {
    return (
      config: FootingsConfig(fcu: fcu, fy: fy),
      assumed: const <String>[],
    );
  }
  final List<String> assumed = <String>[
    if (soilDensity == null) 'the soil density',
    if (concreteDensity == null) 'the concrete density',
  ];
  return (
    config: FootingsConfig(
      qAllow: qAllow,
      foundingDepth: foundingDepth,
      coverOverrideMm: cover,
      correctedCover: true,
      exposureSection: projectExposureSection(project),
      fcu: fcu,
      fy: fy,
      serviceRatio: serviceRatio,
      soilDensity: soilDensity ?? kAssumedSoilDensityKNm3,
      concreteDensity: concreteDensity ?? kAssumedConcreteDensityKNm3,
    ),
    assumed: assumed,
  );
}
