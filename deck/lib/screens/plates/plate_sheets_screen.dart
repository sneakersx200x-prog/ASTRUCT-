// The plate sheets page: the open project's beam lines drawn as a plate set.
//
// It is routed ('plates' in screenFor) and it has its row in the nav, because a
// screen written and not routed is a screen nobody opens - the import guard on
// this branch exists for exactly that.
//
// The rows are the model's own: every span of every beam line, its length from
// BeamNode.spanM, its section and its bars from the design the beams page
// already shows. A line the engine refused is listed with the engine's reason
// and is NOT drawn: a plate that quietly leaves a beam out is a plate a fixer
// builds a building without.
//
// What this page still does not do, and says so on the page: the slab plates
// are not wired to it. The stair, the footings and the columns are.
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/column/columns_config_of.dart';
import '../../engine/design/foundation/pile_cap_from_model.dart';
import '../../engine/design/loads/beam_loads.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/results/seismic_base_shear.dart';
import '../../l10n/l10n.dart';
import '../../painters/plate_plan_painter.dart';
import '../../painters/plate_sheet_painter.dart';
import '../../plate_kernel/bridge/pile_rows.dart';
import '../../plate_kernel/plate_kernel.dart';
import '../../report/report_action.dart';
import '../../report/report_fonts.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';

class PlateSheetsScreen extends StatefulWidget {
  const PlateSheetsScreen({super.key});

  @override
  State<PlateSheetsScreen> createState() => _PlateSheetsScreenState();
}

class _PlateSheetsScreenState extends State<PlateSheetsScreen> {
  bool _busy = false;
  ExportResult? _last;
  List<String> _refusals = const <String>[];
  /// What this run drew, counted from the plates it handed to the exporter.
  List<String> _tally = const <String>[];
  int _spans = 0;
  int _lines = 0;

  /// Bars as the section allows: the area the design chose, over the area of
  /// one bar of the diameter the inputs name. The same count the beams page
  /// draws, from the same two numbers.
  int _barCount(double areaMm2, double barMm) {
    final double one = 3.141592653589793 * barMm * barMm / 4;
    if (one <= 0) return 1;
    final int n = (areaMm2 / one).round();
    return n < 1 ? 1 : n;
  }

  /// Every span of every line as a row, from the model the project holds.
  ///
  /// The rows are built by the kernel's own mapper, not here: one row per span,
  /// its length from the span, its section from the design the beams page
  /// shows. A line the engine refused keeps the engine's reason.
  List<BeamRow> _rows(AppState app, List<String> refusals) {
    final BuildingModel? model = app.model;
    if (model == null) {
      refusals.add(tr('No project is open'));
      return const <BeamRow>[];
    }
    _lines = model.beamLines.length;
    // The rows are the state's: the schedule is every line of the building
    // designed, 857 ms cold on the reference project, and the page that solved
    // it itself paid it before its first pixel. Null is "not yet", never "no
    // beams".
    final ({List<BeamRow> rows, List<String> refusals})? got =
        app.beamRowsFor(model);
    if (got == null) return const <BeamRow>[];
    refusals.addAll(got.refusals);
    _spans = got.rows.length;
    return got.rows;
  }

  /// S-04 and S-03B, from the caps the engine designs for this project.
  ///
  /// Null project or null model is no plates and no complaint: the beam sheet
  /// already says the project is not open. A project whose ground has no
  /// boreholes says what it is missing, in the words the caps engine chose.
  List<BridgePlate> _pilePlates(AppState app, List<String> refusals) {
    final BuildingModel? model = app.model;
    final Project? project = app.project;
    if (model == null || project == null) return const <BridgePlate>[];
    // The caps are sized on the column's base load, so they are sized on the
    // app's own column design - the one the columns page shows and the footing
    // takes - and not on a second design built here. That second design was
    // built with no grades, and it came back with no groups: this method spent
    // 188 ms of the drawing frame to produce a refusal, and a project whose
    // columns are designed got no cap plate from it.
    //
    // Asking the state is also what takes the cost off this frame. In the app
    // `computeOffMain` is on, so the answer is null while the design runs on
    // another isolate and the plate arrives on the frame that has it; the
    // second design built here bypassed that flag entirely, which is why
    // turning the flag on did not help.
    final ColumnsDesign? design = app.columnsDesignFor(
      barScheduleColumnsConfig(model, project),
    );
    if (design == null) {
      refusals.add(
        '${tr('Pile caps')}: '
        '${tr('the columns are being designed; the page fills itself when the run finishes')}',
      );
      return const <BridgePlate>[];
    }
    final PileCapsFromModel caps = pileCapsFromColumns(
      design,
      config: pileDesignConfigOf(project),
      model: model,
    );
    if (caps.caps.isEmpty) {
      for (final String k in caps.missing) {
        refusals.add('${tr('Pile caps')}: ${tr(k)}');
      }
      if (caps.refusal != null) {
        refusals.add('${tr('Pile caps')}: ${tr(caps.refusal!)}');
      }
      return const <BridgePlate>[];
    }
    final ({List<PilePlanCap> caps, List<String> unplaced}) onPlan =
        pilePlanCapsOf(model, caps.caps);
    final List<BridgePlate> plates = <BridgePlate>[];
    if (onPlan.caps.isNotEmpty) {
      final PileLayoutPlate layout = PileLayoutPlate(
        xAtMm: pileAxisXmm(model),
        yAtMm: pileAxisYmm(model),
        caps: onPlan.caps,
        pileCapacityKn: caps.decision?.capacityKN,
        unplaced: onPlan.unplaced,
        notes: <String>[
          tr('the spacing is practice: ECP 203 has no pile clause'),
        ],
      );
      plates.add(
        BridgePlate(
          viewsAt: layout.viewsAt,
          block: TitleBlock(
            project: project.name,
            title: tr('Pile layout'),
            sheetNo: PileLayoutPlate.plateNumber,
          ),
        ),
      );
      // One detail per cap size: a sheet per cap would be the same drawing
      // eight times, and a sheet for the largest only would leave the others
      // unread.
      final Map<String, PileCapAtColumn> bySize = <String, PileCapAtColumn>{};
      for (final PileCapAtColumn c in caps.caps) {
        final String size =
            '${c.lengthMm.toStringAsFixed(0)}x${c.widthMm.toStringAsFixed(0)}'
            'x${c.thicknessMm.toStringAsFixed(0)}-${c.count}';
        bySize.putIfAbsent(size, () => c);
      }
      for (final PileCapAtColumn c in bySize.values) {
        final PileCapPlate detail = pileCapPlateOf(c);
        plates.add(
          BridgePlate(
            viewsAt: detail.viewsAt,
            block: TitleBlock(
              project: project.name,
              title: '${tr('Pile cap')} ${c.column}',
              sheetNo: PileCapPlate.plateNumber,
            ),
          ),
        );
      }
    }
    return plates;
  }

  /// The face the sheets print Arabic in, read from the app's own bundle.
  Future<Uint8List?> _plateFace() async {
    try {
      final ByteData b = await rootBundle.load(ReportFonts.arabicAsset);
      return b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes);
    } catch (_) {
      return null;
    }
  }

  Future<void> _draw() async {
    setState(() {
      _busy = true;
      _last = null;
      _refusals = <String>[];
      _tally = const <String>[];
    });
    final AppState app = context.app;
    final Project? openProject = app.project;
    final BuildingModel? openModel = app.model;
    final List<String> refusals = <String>[];
    // A set whose column design has not arrived is not a set that can be
    // exported. The column plate and the general bar schedule are both built
    // from that one design, and a schedule that printed the waiting sentence
    // where a buyer reads bar marks would be a PDF that says "still computing"
    // in a schedule row. The set refuses, in the app's own words, and nothing
    // is written.
    ColumnsDesign? columnsDesign;
    if (app.model != null && app.project != null) {
      columnsDesign = app
          .columnsDesignFor(barScheduleColumnsConfig(app.model!, app.project!));
      if (columnsDesign == null) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _last = null;
          _refusals = <String>[
            '${tr('Plates')}: '
                '${tr('the columns are being designed; the page fills itself when the run finishes')}',
          ];
          _tally = const <String>[];
        });
        return;
      }
    }
    final List<BeamRow> rows = _rows(app, refusals);
    BridgeResult built = const BridgeResult();
    if (rows.isNotEmpty && openProject != null) {
      built = const PlateBridge().beamSheet(
        rows: rows,
        sheetNo: PlateRegister.beamSchedule,
        project: openProject.name,
      );
    }
    // The pile plates come from the caps the engine designed, not from rows
    // typed on this page: the layout names the caps and the detail draws one of
    // them, and both are the same design the footings page shows. A cap the
    // ground cannot carry, or a column the frame never reached, is named in the
    // refusals rather than drawn at a place somebody will build.
    final List<BridgePlate> pilePlates = _pilePlates(app, refusals);
    // The general bar schedule: every bar of the building, from the bridge
    // that reads the model - not from a table this page typed. It had no caller
    // for a long time, which is why the one sheet the buyer counts against was
    // never in the set.
    BridgeResult schedule = const BridgeResult();
    if (openModel != null && openProject != null) {
      final List<BarRow> bars = barRowsForModel(
        openModel,
        openProject,
        refusals: refusals,
        columns: columnsDesign,
      );
      schedule = const PlateBridge().generalScheduleSheet(
        rows: bars,
        sheetNo: PlateRegister.barSchedule,
      project: openProject.name,
      );
    }

    // The stair, the footings and the columns. The bridge carried all three and
    // this page drew none of them: the set it printed was the beams, the piles
    // and the schedule, and a member with no plate is a member nobody builds
    // from a drawing. Each comes from the same model and project the rest of the
    // page reads, and each refuses by name rather than leaving a plate out.
    BridgeResult stair = const BridgeResult();
    BridgeResult footings = const BridgeResult();
    BridgeResult columns = const BridgeResult();
    if (openModel != null && openProject != null) {
      final double? fcu = openModel.inputs.maybeNumber('slab', 'fcu');
      final double? fy = openModel.inputs.maybeNumber('slab', 'fy');
      if (fcu == null || fy == null) {
        refusals.add(
          tr('the stair plate needs the concrete grade f_cu and the steel grade f_y'),
        );
      } else {
        stair = const PlateBridge().stairSheet(
          model: openModel,
          project: openProject,
          fcu: fcu,
          fy: fy,
          // S-10 is the stair in the register; the bridge's default S-01 is
          // the general notes, so the stair and the notes shared a number.
          sheetNo: PlateRegister.stairPlan,
        );
      }
      footings = const PlateBridge().footingSheet(
        footings: footingInputsForModel(openModel, openProject, refusals: refusals),
        sheetNo: PlateRegister.footingDetails,
        project: openProject.name,
      );
      columns = const PlateBridge().columnSheet(
        rows: columnRowsForModel(openModel, openProject, refusals: refusals),
        // S-06 is the columns in the register. S-05 is the column plan.
        sheetNo: PlateRegister.columnSchedule,
      project: openProject.name,
      );
    }
    // The plans the bridge could draw and no page asked for: the general plan,
    // the column plan, the slab plan and the walls. Written and never called, so
    // the set held no plan of the building it was drawn from.
    BridgeResult plans = const BridgeResult();
    if (openModel != null && openProject != null) {
      final List<String> planRefused = <String>[];
      final GeneralPlanInput? plan = generalPlanFromModel(
        openModel,
        title: PlateRegister.titleOf(PlateRegister.generalPlan),
        refusals: planRefused,
      );
      if (plan == null) {
        plans = BridgeResult(refusals: planRefused);
      } else {
        final List<BridgePlate> planPlates = <BridgePlate>[];
        final List<BridgeResult> drawnPlans = <BridgeResult>[
          const PlateBridge().generalPlanSheet(
            plan: plan,
            sheetNo: PlateRegister.generalPlan,
      project: openProject.name,
            title: PlateRegister.titleOf(PlateRegister.generalPlan),
          ),
          const PlateBridge().columnPlanSheet(
            plan: plan,
            rows: columnRowsForModel(
              openModel,
              openProject,
              refusals: planRefused,
            ),
            sheetNo: PlateRegister.columnPlan,
      project: openProject.name,
          ),
          const PlateBridge().slabPlanSheet(
            plan: plan,
            rows: slabRowsFromModel(openModel, refusals: planRefused),
            sheetNo: PlateRegister.slabPlan,
      project: openProject.name,
          ),
          // The walls read the model's own wall nodes and the project's inputs,
          // never a list this page typed. A model with no wall comes back empty
          // and the plate refuses by name.
          // The project's own wall sheet, not the input list built here: this
          // call is what carries the wall's cut list and what keeps the sheet
          // in the set when the wall cannot be designed. The list built at the
          // call site was the second path, and the two drifted - the app's S-11
          // had no bars on it and vanished when a wall was refused.
          const PlateBridge().wallSheetFromProject(
            project: openProject,
            model: openModel,
            sheetNo: PlateRegister.wallSchedule,
          ),
        ];
        for (final BridgeResult r in drawnPlans) {
          planPlates.addAll(r.plates);
          planRefused.addAll(r.refusals);
        }
        plans = BridgeResult(plates: planPlates, refusals: planRefused);
      }
    }

    // One set, in the order a reader opens it: the stair, the footings and their
    // schedule, the columns, the beam sheet, the pile layout, a cap detail per
    // size, the plans and the schedule. The cover is added below, after the
    // sheets it counts exist.
    // The general notes: the first sheet a reader opens, and the one sheet the
    // pack did not carry. `notesSheet` was built and tested and no screen
    // called it, so S-01 was missing from every set this page exported.
    final BridgeResult notes = openProject == null
        ? BridgeResult(refusals: <String>[
            tr('No project is open, so there are no general notes'),
          ])
        : const PlateBridge().notesSheet(
            sheetNo: PlateRegister.generalNotes,
            project: openProject.name,
            notes: generalNotesFor(openProject),
          );
    final List<BridgePlate> body = <BridgePlate>[
      ...notes.plates,
      ...stair.plates,
      ...footings.plates,
      ...columns.plates,
      ...built.plates,
      ...pilePlates,
      ...plans.plates,
      ...schedule.plates,
    ];
    // What this run drew, taken from the plates it is about to hand to the
    // exporter. The cover is built from this same set, so the count on the cover
    // and the count on the sheets are one variable, not two equal numbers.
    final Set<String> drawnNumbers = <String>{
      for (final BridgePlate p in body) p.block.sheetNo,
    };
    // The cover leads the set: a pack that arrives with its first sheet a beam
    // detail is a pack whose reader has to work out what he is holding. A plate
    // this issue could not draw is named in it with the bridge's own reason.
    // The cover is the one plate called from outside the block where the
    // project is guaranteed, so it is the one that can be asked for with no
    // project open. It refuses in words instead of printing an empty title
    // block: a cover sheet with no project name is not handed over.
    final BridgeResult cover = openProject == null
        ? BridgeResult(
            refusals: <String>[
              tr(
                'No project is open, so there is no cover: a cover sheet with '
                'no project name is not handed over',
              ),
            ],
          )
        : const PlateBridge().coverSheet(
            sheetNo: PlateRegister.cover,
            drawn: drawnNumbers,
            project: openProject,
            refused: <String, String>{
        for (final String r in <String>[
          ...refusals,
          ...stair.refusals,
          ...footings.refusals,
          ...columns.refusals,
          ...built.refusals,
          ...plans.refusals,
          ...schedule.refusals,
          ...notes.refusals,
        ])
          if (r.contains(':')) r.split(':').first: r,
      },
    );
    final List<String> allRefusals = <String>[
      ...refusals,
      ...stair.refusals,
      ...footings.refusals,
      ...columns.refusals,
      ...built.refusals,
      ...plans.refusals,
      ...schedule.refusals,
      ...notes.refusals,
      ...cover.refusals,
    ];
    final List<BridgePlate> plates = <BridgePlate>[
      ...cover.plates,
      ...body,
    ];
    // The count this page prints, from the same set the cover was given: the
    // plates the register lists that nothing drew are named one by one, and the
    // sheet count is kept apart from the plate count because a plate that split
    // over three pages is one number and three sheets.
    final List<String> missingNumbers = <String>[
      for (final PlateEntry e in PlateRegister.plates)
        if (!drawnNumbers.contains(e.number)) e.number,
    ];
    final List<String> tally = <String>[
      '${drawnNumbers.length} ${tr('Drawn')}',
      missingNumbers.isEmpty
          ? '0 ${tr('Not drawn')}'
          : '${missingNumbers.length} ${tr('Not drawn')}: '
                '${missingNumbers.join(', ')}',
      '${plates.length} ${tr('sheets')} · ${drawnNumbers.length} '
          '${tr('numbers')}',
    ];
    // The set's title block carries the project's own name, which is Arabic,
    // and the writer's standard face has no glyph for it: the Arabic face goes
    // into the file so the sheet prints the name it was given instead of
    // refusing the set. A build with no asset bundle has no face to hand over,
    // and the writer then refuses the word by name rather than print a box.
    final Uint8List? face = await _plateFace();
    final ExportResult out = plates.isNotEmpty
        ? const PlateExporter().write(
            plates,
            fontTtf: face,
            fontName: 'NotoSansArabic',
          )
        : ExportResult(refusals: allRefusals);
    if (!out.ok) allRefusals.addAll(out.refusals);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _last = out;
      _refusals = allRefusals;
      _tally = tally;
    });
    // A refusal on one sheet does not stop the set: the sheets that were drawn
    // are saved, and the ones that were not are on the page under "Not drawn".
    if (out.pdfs.isEmpty) return;
    // Saved where the app saves every report, and shared so the file reaches
    // the engineer: a PDF written into a folder nothing opens is a file nobody
    // has.
    for (int i = 0; i < out.pdfs.length; i++) {
      await ReportAction.save(
        fileName: 'plates-${i + 1}.pdf',
        build: () async => out.pdfs[i],
        share: i == 0,
      );
    }
    for (int i = 0; i < out.dxfs.length; i++) {
      await ReportAction.save(
        fileName: 'plates-${i + 1}.dxf',
        build: () async => out.dxfs[i].codeUnits,
        share: false,
      );
    }
  }

  /// The plan is built once per project state, and from the same rows the
  /// header counts.
  ///
  /// It used to be built in `didChangeDependencies`, and the rows it needs were
  /// built again by the header in the first `build`: the building's whole bar
  /// schedule, twice, on the main isolate, before the page drew - 2,050 ms of
  /// first frame on the reference project, measured on `70f3056`. One cache
  /// keyed on the project's write stamp, and the schedule is built once.
  List<PlatePlanLine>? _plan;
  int _planStamp = 0;

  List<PlatePlanLine>? _planFor(AppState app) {
    final int stamp = app.valueRevision.value * 31 + app.revision.value;
    if (_planStamp == stamp && _plan != null) return _plan;
    final List<PlatePlanLine> lines = _planLines(app);
    if (lines.isEmpty && app.model != null && app.computingBeamRows) return null;
    _planStamp = stamp;
    _plan = lines;
    return lines;
  }

  /// The plan's lines, straight off the model: the geometry a beam line has
  /// whether or not the design finished. The section comes from the row the
  /// same line produced, so the picture and the table cannot disagree.
  List<PlatePlanLine> _planLines(AppState app) {
    final BuildingModel? model = app.model;
    if (model == null) return const <PlatePlanLine>[];
    // The header's cached rows, not a second pass: `_rows` builds the whole bar
    // schedule, and this page asked for it twice per state.
    final List<BeamRow>? rows = _headerRows(app);
    if (rows == null) return const <PlatePlanLine>[];
    final Map<String, String> sections = <String, String>{
      for (final BeamRow r in rows)
        r.mark: '${r.widthMm.toStringAsFixed(0)}x${r.depthMm.toStringAsFixed(0)}',
    };
    return <PlatePlanLine>[
      for (final BeamLine line in model.beamLines)
        PlatePlanLine(
          name: line.name,
          spansMm: <double>[for (final BeamNode s in line.beams) s.spanM * 1000],
          section: sections[line.name],
        ),
    ];
  }

  int? _headerStamp;
  List<BeamRow>? _headerCache;

  /// The rows the header counts, built once per project change.
  ///
  /// `_spans` was set inside `_rows()`, and `_rows()` was called by the export
  /// button alone - so the header printed "spans: 0" until the reader pressed a
  /// button he had no reason to press. The count is read here, and cached on
  /// the project's own write stamp so a frame does not re-design every line.
  List<BeamRow>? _headerRows(AppState app) {
    final int stamp = app.valueRevision.value * 31 + app.revision.value;
    if (_headerStamp == stamp && _headerCache != null) return _headerCache;
    final List<BeamRow> rows = _rows(app, <String>[]);
    // A schedule that has not arrived is not cached: the stamp does not move
    // when it lands, and an empty answer kept under it would be kept for ever.
    if (rows.isEmpty && app.model != null && app.computingBeamRows) return null;
    _headerStamp = stamp;
    _headerCache = rows;
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    // The shell owns the Scaffold and the top bar; this page is its body, the
    // way every other routed screen is.
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(tr('Plate sheets'), style: ts(context, size: 20)),
          const SizedBox(height: 6),
          Text(
            // Read from the model here, not from a field another method sets
            // while this one is building: the header printed 0 lines beside a
            // beams page that printed 7, because the count was one build behind.
            '${tr('Beam lines')}: ${context.app.model?.beamLines.length ?? 0}'
            ' · ${tr('spans')}: ${_headerRows(context.app)?.length ?? 0}',
            style: ts(context, size: 13, color: t.muted),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              'Every span is drawn from its own length and its line design. '
              'The pile layout and one cap detail per cap size come from the '
              'caps the engine designed. The stair, the footings and their '
              'schedule, the columns, the beam sheet and the pile caps are '
              'exported with this set. The wall and the slab plates are not '
              'drawn on this page yet.',
            ),
            style: ts(context, size: 12.5, color: t.muted),
          ),
          const SizedBox(height: 16),
          // The plan above the rows: the page a fixer opens to see the plates
          // showed him a table of numbers, and a table is not a drawing of the
          // building. The same rows feed both, so the picture cannot say one
          // thing and the table another.
          if (_headerRows(context.app) == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                tr(context.app.designFailed
                    ? 'the design stopped - the reason is in the log; open the '
                        'project again'
                    : 'computing the design - the answers arrive when it lands'),
                style: ts(context, size: 12, color: t.muted),
              ),
            ),
          _PlatePlanCard(
            lines: _planFor(context.app) ?? const <PlatePlanLine>[],
            tokens: t,
          ),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              // The set is made from the schedule: a button that draws before
              // it arrives writes a file with no bars in it.
              onPressed: _busy || _headerRows(context.app) == null
                  ? null
                  : _draw,
              icon: const Icon(Icons.architecture),
              label: Text(_busy ? tr('Drawing...') : tr('Draw the sheets')),
            ),
          ),
          if (_tally.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            for (final String line in _tally)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(line, style: ts(context, size: 12.5)),
              ),
          ],
          if (_refusals.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(tr('Not drawn'), style: ts(context, size: 13, color: t.amber)),
            for (final String r in _refusals)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(r, style: ts(context, size: 12.5, color: t.amber)),
              ),
          ],
          if (_last != null && _last!.ok) ...<Widget>[
            const SizedBox(height: 16),
            Text(tr('Drawn'), style: ts(context, size: 13, color: t.green)),
            for (final String line in _last!.lines)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(line, style: ts(context, size: 12.5)),
              ),
            // The first sheet of the set, painted from the primitives the PDF
            // was written from. A page that lists the plates and never shows
            // one leaves the reader to take the set on faith.
            if (_last!.sheets.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              _PlateSheetCard(sheet: _last!.sheets.first, tokens: t),
            ],
          ],
        ],
      ),
    );
  }
}

/// One composed sheet, painted from the primitives the exporter wrote.
class _PlateSheetCard extends StatelessWidget {
  const _PlateSheetCard({required this.sheet, required this.tokens});

  final SheetLayout sheet;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final Map<String, int> tally = <String, int>{};
    final List<Prim> prims = const Emitter().sheet(sheet, tally: tally);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '${sheet.sheetLabel} · ${sheet.paper.size.code} · '
          '${sheet.scaleLabel}',
          style: ts(context, size: 12.5, color: tokens.muted),
        ),
        const SizedBox(height: 6),
        Container(
          height: 420,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: CustomPaint(
            painter: PlateSheetPainter(
              prims: prims,
              paperWidthMm: sheet.paper.widthMm,
              paperHeightMm: sheet.paper.heightMm,
              ink: const Color(0xFF111111),
              paperColor: Colors.white,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}

/// The beam plan, in the card the plates page shows above its rows.
class _PlatePlanCard extends StatelessWidget {
  const _PlatePlanCard({required this.lines, required this.tokens});

  final List<PlatePlanLine> lines;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 240,
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: PlatePlanPainter(
          tokens: tokens,
          lines: lines,
          caption: tr('Beam plan'),
          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily ?? 'Inter',
          nothingToDraw: tr('No beam line to draw yet'),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
