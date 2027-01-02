// The frame's input, read from the project instead of invented by the page.
//
// The frame page opens on `const PortalFrameInput(fcu: 30, fy: 420)`: nineteen
// numbers, seventeen of them the app's own suggestion and two of them not there
// at all. That is right for a page an engineer opens to design one bay, and
// wrong for anything that reads the frame without the page: a project with
// f_cu 25 opened a frame page suggesting 30, and a board that designed the
// frame itself would have designed it at 30 with nothing on the row saying
// where 30 came from.
//
// The rule this file follows: a field the project holds opens on the project's
// number, a field it does not hold opens on the app's suggestion and says so,
// and a field nobody can answer opens empty. The suggestion is a suggestion
// until the engineer accepts it - nothing here writes to the project.
//
// Two fields are read from the project only when it holds one answer. The bay
// and the storey height are per-bay and per-storey: a three-bay building does
// not have "the" span, and picking its first bay would be the app choosing the
// frame the engineer is about to design. Those open on the suggestion and are
// named in [FrameInputRead.ambiguous], which is the list a page shows beside
// the field and a board prints instead of a number.
import '../../input/covers/cover_table.dart'
    show CoverColumn, DesignCover, designCover;
import '../../input/project/crack_section.dart' show projectExposureSection;
import '../../input/project/project.dart';
import '../../input/project/project_inputs.dart';
import '../model/building_model.dart';
import 'portal_frame_engine.dart';

/// Where one field's opening value came from.
enum FrameValueSource {
  /// The project holds it, and this is the project's number.
  project,

  /// The app's suggestion, waiting for the engineer to accept it.
  app,

  /// Nobody has answered, and the row says so.
  none,
}

/// The frame's input as the project reads it, with the provenance of each field.
class FrameInputRead {
  const FrameInputRead({
    required this.input,
    required this.missing,
    required this.fromProject,
    required this.fromApp,
    required this.ambiguous,
  });

  /// The input the engine designs with, or null when a field the engine cannot
  /// invent is not answered. `PortalFrameInput` takes f_cu and f_y as required
  /// and has no zero for them: a frame with no grade is not a frame at 0.
  final PortalFrameInput? input;

  /// The field keys with no value at all, in the order the page prints them.
  final List<String> missing;

  /// The field keys whose opening value is the project's.
  final Set<String> fromProject;

  /// The field keys whose opening value is the app's suggestion.
  final Set<String> fromApp;

  /// The field keys the project holds more than one answer for: the bay, the
  /// storey height, the cover (a column's and a beam's). They open on the
  /// suggestion, and a reader is told which question the project could not
  /// answer with one number.
  final Set<String> ambiguous;

  FrameValueSource sourceOf(String key) => fromProject.contains(key)
      ? FrameValueSource.project
      : (fromApp.contains(key) ? FrameValueSource.app : FrameValueSource.none);
}

/// The frame's input, read from [project] and [model].
FrameInputRead portalFrameInputOf(Project? project, {BuildingModel? model}) {
  final MaterialsReadiness grades = materialsReadiness(
    ProjectInputs(project: project),
  );
  final Set<String> fromProject = <String>{};
  final Set<String> fromApp = <String>{};
  final Set<String> ambiguous = <String>{};
  final List<String> missing = <String>[];

  double? projectNumber(double? v, String key) {
    if (v == null) return null;
    fromProject.add(key);
    return v;
  }

  final double? fcu = projectNumber(grades.fcu, 'fcu');
  final double? fy = projectNumber(grades.fy, 'fy');

  // The section the model already states. One width for every beam, one side
  // for every column: those are single answers and are read as such.
  final double? beamWidthMm =
      projectNumber(model?.beamWidthM == null ? null : model!.beamWidthM * 1000, 'beamB');
  final double? columnWidthMm =
      projectNumber(model?.columnSideM == null ? null : model!.columnSideM * 1000, 'colB');

  // The bay and the storey height: the project holds them per bay and per
  // storey. One answer is the project's; more than one is a question the frame
  // page asks and this reader does not answer.
  double? single(List<double>? values, String key) {
    if (values == null || values.isEmpty) return null;
    if (values.length > 1) {
      ambiguous.add(key);
      return null;
    }
    return projectNumber(values.first, key);
  }

  final double? spanM = single(model?.xSpans, 'span');
  final double? heightM = single(model?.storeyHeights, 'height');

  // The cover: the project answers twice, for a column and for a beam, and the
  // frame has one field. Two answers are not one, so the field opens on the
  // suggestion and the page says the project has two.
  final double? columnCover = project?.maybeNumber('cover', 'column');
  final double? beamCover = project?.maybeNumber('cover', 'beam');
  if (columnCover != null || beamCover != null) ambiguous.add('cover');

  const PortalFrameInput fallback = PortalFrameInput(fcu: 0, fy: 0);
  // The number itself comes through the one door, raised to جدول (٤-١٣) for the
  // project's section - the same call the column and the beam make. The frame
  // used to design at `fallback.coverMm`, 50 mm written in the code, so on a
  // project whose columns read 25 the frame designed a section the element did
  // not: 392 mm² of beam steel against the beam's own 410. The frame has one
  // cover field, so it takes the column's - the member whose depth the frame's
  // own d' is built on - and a project whose two covers differ is already named
  // in [ambiguous].
  final DesignCover? frameCover = designCover(
    typedMm: columnCover ?? beamCover ?? 0,
    section: projectExposureSection(project),
    column: CoverColumn.general,
    fcu: fcu ?? 0,
    largestBarMm: fallback.columnBarMm > fallback.topBarMm
        ? fallback.columnBarMm
        : fallback.topBarMm,
  );
  if (frameCover == null) {
    missing.add(
      'the exposure section (the frame\'s cover is read from Table 4-13 '
      'through it, and the app does not choose one)',
    );
  }

  final PortalFrameInput? input = fcu == null || fy == null || frameCover == null
      ? null
      : PortalFrameInput(
          fcu: fcu,
          fy: fy,
          spanM: spanM ?? fallback.spanM,
          heightM: heightM ?? fallback.heightM,
          beamWidthMm: beamWidthMm ?? fallback.beamWidthMm,
          beamDepthMm: fallback.beamDepthMm,
          columnWidthMm: columnWidthMm ?? fallback.columnWidthMm,
          columnDepthMm: fallback.columnDepthMm,
          coverMm: frameCover.mm,
          deadKNm: fallback.deadKNm,
          liveKNm: fallback.liveKNm,
          columnFaceBars: fallback.columnFaceBars,
          columnSideBars: fallback.columnSideBars,
          columnBarMm: fallback.columnBarMm,
          topBarMm: fallback.topBarMm,
          bottomBarMm: fallback.bottomBarMm,
          stirrupMm: fallback.stirrupMm,
          // The two the clause asks and nothing suggests: 6-8-2-3-2's stirrup
          // spacing, and 6-8-2-1 (أ)'s axis offset - "asked, never assumed
          // zero, because a zero offset passes the check".
          columnStirrupSpacingMm: null,
          beamAxisOffsetMm: null,
        );

  // Every field the input did not take from the project is the app's
  // suggestion, except the two that have none.
  const List<String> keys = <String>[
    'span', 'height', 'beamB', 'beamH', 'colB', 'colC2', 'cover', 'dead',
    'live', 'faceBars', 'sideBars', 'columnBar', 'topBar', 'bottomBar',
    'stirrup', 'stirrupSpacing', 'axisOffset',
  ];
  // A field the project answers twice is the app's suggestion too: the value
  // it opens on is the suggestion, and [ambiguous] is what says why the
  // project's number is not the one on screen.
  for (final String k in keys) {
    if (fromProject.contains(k)) continue;
    fromApp.add(k);
  }
  for (final String k in <String>['stirrupSpacing', 'axisOffset']) {
    fromApp.remove(k);
  }
  for (final String k in <String>['fcu', 'fy']) {
    if (!fromProject.contains(k)) missing.add(k);
  }
  missing.addAll(<String>['stirrupSpacing', 'axisOffset']);

  return FrameInputRead(
    input: input,
    missing: missing,
    fromProject: fromProject,
    fromApp: fromApp,
    ambiguous: ambiguous,
  );
}
