import '../engine/design/column/column_engine.dart';
import '../engine/design/foundation/combined_footing_engine.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/design/foundation/pile_cap_engine.dart';
import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_footings.dart';
import '../engine/design/model/model_from_project.dart';
import '../engine/design/loads/beam_loads.dart';
import '../engine/design/quantities/material_takeoff.dart';
import '../engine/design/schedule/bar_schedules.dart';
import '../engine/design/slab/slab_engine.dart';
import '../engine/results/project_reading.dart';
import '../engine/input/project/combined_footing_from_project.dart';
import '../engine/input/project/pile_cap_from_project.dart';
import '../engine/input/project/project.dart';
import '../engine/input/tools/bar_schedule.dart';
import '../report/doc_l10n.dart';
import '../report/readiness.dart';
import '../report/report_action.dart' show ReportAction;
import '../report/report_inputs.dart';
import 'bar_schedule_dxf.dart';
import 'beam_dxf.dart';
import 'beam_plan_dxf.dart';
import 'column_details_dxf.dart';
import 'column_plan_dxf.dart';
import 'combined_footing_dxf.dart';
import 'pile_cap_dxf.dart';
import 'notes_dxf.dart';
import 'pile_layout_dxf.dart';
import 'foundation_plan_dxf.dart';
import 'dxf_document.dart';
import 'sheet_compose.dart';
import 'sheet_frame.dart';
import 'sheet_register.dart';
import 'slab_dxf.dart';

/// One element's shop drawing, ready to be written as a `.dxf`.
///
/// A drawing on its own is not an export: every builder in this folder returned
/// a [DxfDocument] and nothing in the app could hand one to the engineer, which
/// is the same fault the PDF report had before [ReportSet] existed - a writer
/// with no caller. This is the caller for the drawings, and it takes the same
/// [ReportInputs] the PDF set takes, so the two documents cannot disagree about
/// what the project holds.
class DxfSheet {
  const DxfSheet({
    required this.member,
    required this.title,
    required this.projectName,
    required this.document,
    this.problems = const <String>[],
  });

  /// The module the drawing is of: `slab`, `beams`, `columns`, `footings`.
  final String member;

  /// What the drawing is called on the sheet and in the index.
  final String title;

  final String projectName;
  final DxfDocument document;

  /// What the composer refused about the plate: a scale its views are not drawn
  /// at, a view outside the drawing area, a bar the schedule cannot count.
  ///
  /// A plate with a problem is not a shop drawing, and handing it out as one is
  /// the fault this list exists to stop: the file opens, the frame looks right,
  /// and the drawing under it is at a ratio the title block denies. Empty for a
  /// drawing that was never composed.
  final List<String> problems;

  /// The file itself. Written here and not by the caller, so the bytes a test
  /// measures are the bytes the engineer opens.
  String get dxf => document.toDxf();

  /// The name a man looks for later: the member, then the project.
  String get fileName =>
      ReportAction.fileName(title, projectName, extension: 'dxf');
}

/// What the DXF set can draw, in the one shape the PDF set answers in too.
///
/// The name is kept because the drawings' callers ask the drawings' question;
/// the answer is [DocumentReadiness], read from the same [ReportInputs] the
/// report reads, so the two documents cannot disagree about the project.
typedef DxfReadiness = DocumentReadiness;

/// The set of shop drawings a project makes, as DXF.
///
/// It draws what [ReportInputs] can read, and names what it cannot. That is
/// deliberately the same boundary the PDF set has: the two documents are two
/// views of one reading of the project, so a module the report cannot read is a
/// module the drawings cannot draw, and saying so in both places is one defect
/// reported once instead of two documents that disagree.
class DxfSet {
  const DxfSet._();

  /// What this project can be drawn as, before anything is built.
  ///
  /// The same answer the PDF set gets, from the same reading of the project: a
  /// module the report cannot read is a module the drawings cannot draw.
  static DxfReadiness readiness(ReportInputs read, {String lang = 'en'}) =>
      DocumentReadiness.of(read, lang: lang);

  /// The drawings, from the project and from nothing else.
  ///
  /// Empty when [ReportInputs] reads nothing: a set of no drawings is refused by
  /// the caller rather than written as a file with a header and no entity.
  static List<DxfSheet> build({
    required Project project,
    ReportInputs? inputs,
    String lang = 'en',
    String revision = 'A',
    String member = 'Solid slab panel',
  }) {
    final ReportInputs read = inputs ?? ReportInputs.of(project);
    final List<DxfSheet> out = <DxfSheet>[];
    if (read.slab != null && read.panel != null) {
      out.add(
        DxfSheet(
          member: 'slab',
          title: docTr(lang, member),
          projectName: project.name,
          document: SlabDxf.document(
            project: project,
            inputs: read.slab!,
            panel: read.panel!,
            member: docTr(lang, member),
            revision: revision,
            lang: lang,
          ),
        ),
      );
    }
    return out;
  }

  /// The same drawings, composed onto a plate: the frame, the title block, the
  /// notes band and the scale the view is actually drawn at.
  ///
  /// A bare drawing is not a shop drawing. The plate is what a draughtsman
  /// opens: it says which sheet it is, which project, which revision, and at
  /// what scale - and the composer refuses a plate whose title block states a
  /// scale its views are not drawn at, which is the fault a set of loose
  /// drawings cannot even report.
  ///
  /// The paper and the scale come from the register (S-09), not from here: one
  /// place decides what a plate prints on, and the test beside the register
  /// holds the two together.
  static List<DxfSheet> plates({
    required Project project,
    ReportInputs? inputs,
    String lang = 'en',
    String revision = 'A',
    String member = 'Solid slab panel',
  }) {
    final ReportInputs read = inputs ?? ReportInputs.of(project);
    final DxfSheet? sheet = composePlate(
      SheetRegister.plates.firstWhere((PlateEntry p) => p.number == 'S-09'),
      project: project,
      read: read,
      lang: lang,
      revision: revision,
      member: member,
    );
    return sheet == null ? <DxfSheet>[] : <DxfSheet>[sheet];
  }

  /// The whole set the register holds: one plate per entry, in the register's
  /// own order, and every plate it could not build named with the reason.
  ///
  /// A set that stops at the first plate it cannot draw hands over a folder with
  /// three sheets in it and no word about the fourth. The register is the list
  /// of what a set contains, so the export walks it: a plate with a drawing is
  /// written, a plate without one is named, and the export carries on.
  static PlateSetResult plateSet({
    required Project project,
    ReportInputs? inputs,
    String lang = 'en',
    String revision = 'A',
    String member = 'Solid slab panel',
  }) {
    final ReportInputs read = inputs ?? ReportInputs.of(project);
    // The model and the one reading of the project: the column plan and the
    // bar schedule are drawn from the designs, not from the project's keys, so
    // the set reads the project once - the same reading the PDF set reads - and
    // every plate that needs a design gets the same one.
    final BuildingModel? model = modelFor3D(project);
    ProjectReading? reading;
    if (model != null && model.panels.isNotEmpty) {
      try {
        reading = ProjectReading.read(project: project, model: model);
      } catch (_) {
        reading = null;
      }
    }
    // The beams: one design per line, from the same call the column design
    // makes for every line it frames, and one plate each.
    final List<(String, BeamLineDesign)> beams = <(String, BeamLineDesign)>[];
    if (model != null && reading?.columns != null) {
      final ColumnsDesign columns = reading!.columns!;
      for (final BeamLine line in model.beamLines) {
        final BeamLineDesign? d = designBeamLineWithLoads(
          model,
          line,
          fcu: columns.config.fcu,
          fy: columns.config.fy,
        );
        if (d != null) beams.add((line.name, d));
      }
    }
    final List<PlateEntry> beamPlates = SheetRegister.beamDetails(
      <String>[for (final (String name, _) in beams) name],
    );

    final List<DxfSheet> sheets = <DxfSheet>[];
    final List<ClosedPlate> closed = <ClosedPlate>[];
    for (final PlateEntry entry in SheetRegister.plates) {
      // The one "Beam details" plate the register carries is replaced by the
      // one plate per line: a plate that says "beam details" over seven beams
      // is a sheet the other six have no page in.
      if (entry.number == 'S-08' && beamPlates.isNotEmpty) continue;
      final DxfSheet? sheet = composePlate(
        entry,
        project: project,
        read: read,
        model: model,
        reading: reading,
        lang: lang,
        revision: revision,
        member: member,
      );
      if (sheet != null) {
        sheets.add(sheet);
      } else {
        closed.add(
          ClosedPlate(
            number: entry.number,
            title: docTr(lang, entry.title),
            why: plateWhyClosed(
              entry,
              read,
              project: project,
              reading: reading,
              lang: lang,
            ),
          ),
        );
      }
    }
    // The beam plates, one per line, each naming its line on the sheet.
    for (int i = 0; i < beams.length; i++) {
      final (String name, BeamLineDesign d) = beams[i];
      final double spanM =
          d.result.spans.isEmpty ? 0 : d.result.spans.first.lengthM;
      final BeamBarLayout bottom = beamBarLayout(
        requiredMm2: d.design.asPosMm2,
        widthMm: d.inputs.widthMm,
        coverMm: d.inputs.coverMm,
        sheetMm: <double>[d.inputs.bottomBarMm],
        stirrupMm: d.inputs.stirrupMm,
      );
      final BeamBarLayout top = beamBarLayout(
        requiredMm2: d.design.asNegMm2,
        widthMm: d.inputs.widthMm,
        coverMm: d.inputs.coverMm,
        sheetMm: <double>[d.inputs.topBarMm],
        stirrupMm: d.inputs.stirrupMm,
      );
      sheets.add(
        DxfSheet(
          member: 'beams',
          title: docTr(lang, beamPlates[i].title),
          projectName: project.name,
          document: BeamDxf.document(
            project: project,
            lang: lang,
            name: name,
            spanM: spanM,
            widthMm: d.inputs.widthMm,
            depthMm: d.design.depthMm,
            coverMm: d.inputs.coverMm,
            stirrupMm: d.inputs.stirrupMm,
            stirrupSpacingMm: d.design.stirrupSpacingMm,
            asPosMm2: d.design.asPosMm2,
            asNegMm2: d.design.asNegMm2,
            asMinMm2: d.design.asMinMm2,
            bottom: bottom,
            top: top,
            revision: revision,
          ),
        ),
      );
    }
    return PlateSetResult(sheets: sheets, closed: closed);
  }

  /// The general notes, each with the project field it was read from.
  ///
  /// Only notes the project holds a source for are here: a note with no source
  /// is a sentence this drawing made up, and a sheet a man signs does not carry
  /// those.
  static List<({String text, String source})> generalNotes({
    required Project project,
    ProjectReading? reading,
    String lang = 'en',
  }) {
    final List<({String text, String source})> out =
        <({String text, String source})>[];
    final double? fcu = reading?.grades.fcu;
    final double? fy = reading?.grades.fy;
    if (fcu != null) {
      out.add((
        text: 'Concrete grade f_cu = ${fcu.toStringAsFixed(0)} N/mm2',
        source: 'the grades the project holds',
      ));
    }
    if (fy != null) {
      out.add((
        text: 'Steel grade f_y = ${fy.toStringAsFixed(0)} N/mm2',
        source: 'the grades the project holds',
      ));
    }
    final double? columnCover = reading?.columns?.config.coverMm;
    if (columnCover != null) {
      out.add((
        text: 'Cover to the links, columns = ${columnCover.toStringAsFixed(0)} mm',
        source: 'the column design (ColumnsConfig.coverMm)',
      ));
    }
    final double? footingCover = reading?.footings?.config.coverMm;
    if (footingCover != null) {
      out.add((
        text: 'Cover to the reinforcement, footings = '
            '${footingCover.toStringAsFixed(0)} mm',
        source: 'the footing design (FootingsConfig.coverMm)',
      ));
    }
    final double? founding = reading?.footings?.config.foundingDepth;
    if (founding != null) {
      out.add((
        text: 'Founding level = ${(-founding).toStringAsFixed(2)} m',
        source: 'the footing design (FootingsConfig.foundingDepth)',
      ));
    }
    final MaterialTakeoff? mix = reading?.materials?.takeoff;
    if (mix != null) {
      out.add((
        text: 'Cement content = ${mix.cementBags.toStringAsFixed(1)} bags/m3 '
            'of concrete',
        source: 'the mix design the project holds',
      ));
    }
    return out;
  }

  /// Why a plate has no drawing, in the sheet's words.
  ///
  /// Three different answers, and the reader acts differently on each: the
  /// register says nothing draws it yet, the project does not hold what the
  /// drawing needs, or a file draws the bare drawing and the set composes it
  /// onto no plate yet.
  static String plateWhyClosed(
    PlateEntry entry,
    ReportInputs read, {
    Project? project,
    ProjectReading? reading,
    String lang = 'en',
  }) {
    if (entry.number == 'S-04') {
      final PileCapInput cap = pileCapFromProject(project);
      return cap.missing.isEmpty
          ? docTr(lang, 'the cap inputs cannot make a design: the engine refused them')
          : docTr(
              lang,
              'no pile layout is drawn in this set: the project holds no cap to '
              'set piles out for (${cap.missing.join(', ')})',
            );
    }
    if (entry.number == 'S-03a') {
      return docTr(
        lang,
        'no combined footing is designed in this set: the project holds no '
        'combined-footing inputs, because nothing in the app writes them yet',
      );
    }
    if (entry.number == 'S-03b') {
      final PileCapInput cap = pileCapFromProject(project);
      return cap.missing.isEmpty
          ? docTr(
              lang,
              'the cap inputs cannot make a design: the engine refused them',
            )
          : docTr(
              lang,
              'no pile cap is designed in this set: the project does not hold '
              '${cap.missing.join(', ')}',
            );
    }
    if (entry.number == 'S-10') {
      return docTr(
        lang,
        'no stair is designed in this set: the reading of the project holds '
        'no stair, so this plate has nothing to draw',
      );
    }
    if (entry.number == 'S-11') {
      return docTr(
        lang,
        'no wall is designed in this set: the reading of the project holds no '
        'wall, so this plate has nothing to draw',
      );
    }
    if (entry.number == 'S-05' || entry.number == 'S-06') {
      return docTr(
        lang,
        'no column has been designed, so this plate has nothing to draw',
      );
    }
    if (entry.number == 'S-12') {
      return docTr(
        lang,
        'no column or footing has been designed, so the bar schedule has no row',
      );
    }
    if (entry.state == PlateState.todo) {
      return docTr(
        lang,
        'the register marks this plate todo: nothing draws it yet',
      );
    }
    if (entry.number == 'S-09' && (read.slab == null || read.panel == null)) {
      return docTr(
        lang,
        'the project holds no slab design, so this plate has nothing to draw',
      );
    }
    return docTr(
      lang,
      'the set composes no sheet for this plate yet: '
      '${entry.drawnBy ?? 'no file'} draws the bare drawing',
    );
  }

  /// One plate, or null when the set has no drawing for it.
  ///
  /// The plates that are composed on the register's own sheet go through
  /// [SheetComposer], and the ones the register still marks `composed: false`
  /// print the sheet their writer draws - which is what the register says they
  /// do, and is not a claim that they are composed.
  static DxfSheet? composePlate(
    PlateEntry entry, {
    required Project project,
    required ReportInputs read,
    BuildingModel? model,
    ProjectReading? reading,
    required String lang,
    required String revision,
    required String member,
  }) {
    if (entry.number == 'S-00') {
      // The index is drawn from the register itself - one row per plate, its
      // state beside it - so the cover cannot disagree with the set it opens.
      return DxfSheet(
        member: 'cover',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: SheetRegister.coverSheet(
          project: project.name,
          date: DateTime.now(),
        ),
      );
    }
    if (entry.number == 'S-01') {
      final List<({String text, String source})> notes =
          generalNotes(project: project, reading: reading, lang: lang);
      // A notes plate with no notes is a blank sheet with a title on it: it is
      // not drawn, and the index says why.
      if (notes.isEmpty) return null;
      return DxfSheet(
        member: 'notes',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: NotesDxf(
          notes: notes,
          title: docTr(lang, entry.title),
          projectName: project.name,
          language: DocLang.isArabic(lang)
              ? SheetLanguage.arabic
              : SheetLanguage.english,
        ).build(),
      );
    }
    if (entry.number == 'S-02') {
      final FootingsDesign? footings = reading?.footings;
      if (model == null || footings == null || footings.results.isEmpty) {
        return null;
      }
      final FootingsOnModel placed = footingsOnModel(model, footings);
      return DxfSheet(
        member: 'footings',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: FoundationPlanDxf(
          model: model,
          pads: placed.pads,
          unplaced: placed.unplaced,
          projectName: project.name,
          // The founding depth the engine was given, not a number from the
          // sheet: the level the pads are poured at is the level they were
          // designed at.
          foundationLevelMm: -(footings.config.foundingDepth ?? 0) * 1000,
          language: DocLang.isArabic(lang)
              ? SheetLanguage.arabic
              : SheetLanguage.english,
        ).build(),
      );
    }
    if (entry.number == 'S-03a') {
      final CombinedFootingInput? input = combinedFootingFromProject(project);
      if (input == null) return null;
      final CombinedFootingDesign? design = CombinedFootingDesign.tryFrom(input);
      if (design == null) return null;
      return DxfSheet(
        member: 'footings',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: CombinedFootingDxf(
          design: design,
          projectName: project.name,
          revision: revision,
          language: DocLang.isArabic(lang)
              ? SheetLanguage.arabic
              : SheetLanguage.english,
        ).build(),
      );
    }
    if (entry.number == 'S-03b') {
      final PileCapInput input = pileCapFromProject(project);
      if (input.missing.isNotEmpty) return null;
      final PileCapDesign? design = PileCapDesign.tryFrom(input);
      if (design == null) return null;
      return DxfSheet(
        member: 'footings',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: PileCapDxf(
          design: design,
          name: 'PC1',
          projectName: project.name,
          revision: revision,
          language: DocLang.isArabic(lang)
              ? SheetLanguage.arabic
              : SheetLanguage.english,
        ).build(),
      );
    }
    if (entry.number == 'S-07') {
      if (model == null || model.beamLines.isEmpty) return null;
      // The depth of every line, from the design: a line the engine has not
      // designed is not in the map, and the plan prints "no depth designed"
      // where its section would be.
      final Map<String, double> depths = <String, double>{};
      if (reading?.columns != null) {
        final ColumnsDesign columns = reading!.columns!;
        for (final BeamLine line in model.beamLines) {
          final BeamLineDesign? d = designBeamLineWithLoads(
            model,
            line,
            fcu: columns.config.fcu,
            fy: columns.config.fy,
          );
          if (d != null) depths[line.name] = d.design.depthMm;
        }
      }
      return DxfSheet(
        member: 'beams',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: BeamPlanDxf(
          model: model,
          depthsMm: depths,
          widthMm: model.beamWidthM * 1000,
          language: DocLang.isArabic(lang)
              ? SheetLanguage.arabic
              : SheetLanguage.english,
          projectName: project.name,
        ).build(),
      );
    }
    if (entry.number == 'S-04') {
      // The layout of the cap the project holds: the same reader S-03b uses,
      // so the plan and the cap's own sheet are of one cap.
      final PileCapInput input = pileCapFromProject(project);
      if (input.missing.isNotEmpty) return null;
      final PileCapDesign? design = PileCapDesign.tryFrom(input);
      if (design == null) return null;
      final double? founding = reading?.footings?.config.foundingDepth;
      return DxfSheet(
        member: 'footings',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: PileLayoutDxf(
          design: design,
          name: 'PC1',
          projectName: project.name,
          foundingLevelMm: founding == null ? null : -founding,
          language: DocLang.isArabic(lang)
              ? SheetLanguage.arabic
              : SheetLanguage.english,
        ).build(),
      );
    }
    if (entry.number == 'S-05') {
      final ColumnsDesign? columns = reading?.columns;
      if (model == null || columns == null || columns.groups.isEmpty) {
        return null;
      }
      return DxfSheet(
        member: 'columns',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: ColumnPlanDxf(
          model: model,
          groups: columns.groups,
          language: DocLang.isArabic(lang)
              ? SheetLanguage.arabic
              : SheetLanguage.english,
          projectName: project.name,
        ).build(sheet: true),
      );
    }
    if (entry.number == 'S-06') {
      final ColumnsDesign? columns = reading?.columns;
      if (columns == null || columns.groups.isEmpty) return null;
      return DxfSheet(
        member: 'columns',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: ColumnDetailsDxf(
          groups: columns.groups,
          coverMm: columns.config.coverMm,
        ).build(),
      );
    }
    if (entry.number == 'S-12') {
      final ColumnsDesign? columns = reading?.columns;
      final FootingsDesign? footings = reading?.footings;
      final List<ElementSchedule> schedules = <ElementSchedule>[
        if (columns != null)
          for (final ColumnGroupResult g in columns.groups)
            columnElementSchedule(g),
        if (footings != null)
          for (final FootingResult f in footings.results)
            footingElementSchedule(footings.config, f),
      ];
      if (schedules.isEmpty) return null;
      return DxfSheet(
        member: 'schedule',
        title: docTr(lang, entry.title),
        projectName: project.name,
        document: BarScheduleDxf(
          schedules: schedules,
          language: DocLang.isArabic(lang)
              ? SheetLanguage.arabic
              : SheetLanguage.english,
        ).build(),
      );
    }
    if (entry.number != 'S-09') return null;
    if (read.slab == null || read.panel == null) return null;
    // The paper and the scale are read from the register, not chosen here: a
    // register that states one number while the code produces another is a
    // register that lies, and the test beside it cannot see the difference.
    final SheetPaper paper = SheetPaper.values
        .firstWhere((SheetPaper p) => p.name.toUpperCase() == entry.paper);
    final SheetScale scale = SheetScale.values
        .firstWhere((SheetScale s) => s.label == entry.scale);
    final SheetComposer composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: docTr(lang, entry.title),
        number: entry.number,
        scale: scale.label,
        project: project.name,
        revision: revision,
        language: DocLang.isArabic(lang)
            ? SheetLanguage.arabic
            : SheetLanguage.english,
      ),
    );
    composer.place(
      SlabDxf.document(
        project: project,
        inputs: read.slab!,
        panel: read.panel!,
        member: docTr(lang, member),
        revision: revision,
        lang: lang,
      ),
      label: docTr(lang, member),
      scale: scale,
    );
    final DxfDocument doc = composer.build();
    return DxfSheet(
      member: 'slab',
      title: docTr(lang, entry.title),
      projectName: project.name,
      document: doc,
      problems: composer.problems,
    );
  }
}

/// A plate the register holds that the export could not write, and why.
class ClosedPlate {
  const ClosedPlate({
    required this.number,
    required this.title,
    required this.why,
  });

  final String number;
  final String title;
  final String why;

  @override
  String toString() => '$number $title: $why';
}

/// The whole set: the plates that were built, and the ones that were not.
class PlateSetResult {
  const PlateSetResult({required this.sheets, required this.closed});

  final List<DxfSheet> sheets;
  final List<ClosedPlate> closed;

  /// Every plate the register holds is in one list or the other.
  int get accounted => sheets.length + closed.length;
}

/// A slab the project holds but that no panel can be designed from is not a
/// drawing: [SlabInputs] with no [PanelResult] is a section with no design, and
/// a shop drawing of it would print bars nobody sized.
///
/// Kept as a named refusal so a caller can say what is missing instead of
/// writing an empty file.
class DxfSetEmpty implements Exception {
  DxfSetEmpty(this.message);
  final String message;

  @override
  String toString() => message;
}
