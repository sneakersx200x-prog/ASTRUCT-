// The shop drawing set for the project that is open: the sheets that exist
// today, built from the app's own engines and assembled in the order the set
// reads them. A member the app cannot design is left out rather than drawn
// empty.

import '../app_state.dart';
import '../column_convergence.dart';
import '../footing_engine.dart';
import '../stairs_project.dart';
import '../wall_engine.dart';
import '../walls_store.dart';
import 'dxf_set_sources.dart';
import 'column_dxf.dart';
import 'dxf_document.dart';
import 'shop_set.dart';
import 'stair_sheet.dart';
import 'shop_sheets.dart';

/// The building's shop drawing set, from the open project: the sheets that
/// exist today, assembled in their order, with the cover built from that same
/// list. [stairSheet] is the stair module's own A3 sheet: when it is passed it
/// becomes S-09, and until then the set says nothing about a stair.
/// The sheets of the set, in the order the set reads them, from the open
/// project. The page lists these and exports one of them; [appShopSet] stacks
/// the same list into one file. One builder, so a sheet that is listed is a
/// sheet that is in the file.
List<({String number, String title, DxfDocument sheet})> appShopSheets({
  DxfDocument? stairSheet,
  DateTime? date,
}) {
  final model = AppState.instance.model;
  final name = AppState.instance.projectName ?? 'Default model (demo)';
  final isDemo = AppState.instance.project == null;
  final stamp = date ?? DateTime.now();
  final footings = footingsForModel(
    columnCovers: coverInputsFromAppState(),
    model,
    config: footingsConfigFromAppState(),
  );
  final covers = coverInputsFromAppState();
  final coverNote = covers.durabilityCoverMm > 0
      ? '${covers.durabilityCoverMm.toStringAsFixed(0)} mm'
      : 'not set in the project';
  // The fallback line for a sheet whose level the survey has not given. It
  // used to print the founding depth as a level ("-1.800 m (founding depth)"),
  // which reads on paper as a level and is a depth: the one number this set
  // must not invent. A missing datum says so instead.
  final levelNote =
      'level not entered: no survey datum in the project'
      '${footings.config.foundingDepth == null ? '' : ' (founding depth '
                '${footings.config.foundingDepth!.toStringAsFixed(2)} m is a '
                'depth, not a level)'}';
  final concreteNote = footings.config.fcu == null
      ? 'fcu not entered in the project'
      : 'fcu ${footings.config.fcu!.toStringAsFixed(0)} N/mm2';

  // The stair is the project's own: when it has been designed, S-09 is the
  // stair module's four views on this set's own sheet; until then the set says
  // nothing about a stair rather than drawing a default one.
  final stair =
      stairSheet ??
      (stairIsSet()
          ? stairSheetDxf(
              detail: StairsProject.shared.detail,
              model: model,
              projectName: name,
              // The stair of storey N rises from the floor below it to the
              // floor of that storey, so its base is the top of storey N-1.
              // The plate used to say "typical floor" and carry no level at
              // all; now it carries the floor it starts from, with the mark.
              // "typical floor", not a level: the stair sheet holds its own
              // rise (totalRisers x riser) against this note and prints a
              // warning when the two do not meet, so the note is a storey
              // height, not a datum. Handing it an absolute level printed
              // "DOES NOT REACH LEVEL 19334 mm - 16333 mm SHORT" on a stair
              // that arrives. Carrying a level here needs the sheet's check and
              // its datum separated first; until then the plate says it does
              // not know the level rather than printing a false alarm.
              levelNote: 'typical floor',
              cover: StairsProject.shared.cover,
              date: stamp,
              isDemo: isDemo,
            )
          : null);

  return builtShopSheets(
    model: model,
    columns: convergeColumns(
      model,
      overrides: AppState.instance.columnOverrides,
      config: columnsConfigFromAppState(),
    ).design,
    footings: footings,
    projectName: name,
    levelNote: levelNote,
    coverNote: coverNote,
    concreteNote: concreteNote,
    covers: covers,
    levels: AppState.instance.levels,
    storey: AppState.instance.storey.value,
    stairSheet: stair,
    slabSettings: slabSettingsFromAppState(),
    walls: designWalls(
      projectWalls() ?? const <WallInput>[],
      wallConfigFromAppState(),
    ),
    date: stamp,
    isDemo: isDemo,
  );
}

/// The whole set as one drawing: the sheets stacked in their order, each in its
/// own frame. The cover is built from the list that was built, so the index and
/// the sheets cannot disagree.
DxfDocument appShopSet({DxfDocument? stairSheet, DateTime? date}) => shopSet(
  appShopSheets(stairSheet: stairSheet, date: date),
  projectName: AppState.instance.projectName ?? 'Default model (demo)',
);

/// The sheet a set carries for a combined footing that is set and cannot be
/// designed: the same rule the screen follows, on paper.
DxfDocument combinedFootingRefusalSheet({
  required List<String> missing,
  required String projectName,
  required DateTime date,
}) {
  final doc = DxfDocument(title: 'Combined footing');
  doc.text(projectName, x: 0, y: 40, heightMm: 5, layer: DxfLayers.text);
  doc.text(
    'COMBINED FOOTING - NOT DRAWN',
    x: 0,
    y: 24,
    heightMm: 7,
    layer: DxfLayers.text,
  );
  doc.text(
    'The design is waiting for:',
    x: 0,
    y: 12,
    heightMm: 4,
    layer: DxfLayers.text,
  );
  var y = 4.0;
  for (final m in missing) {
    doc.text('- $m', x: 5, y: y, heightMm: 4, layer: DxfLayers.text);
    y -= 7;
  }
  doc.text(
    'A footing sized on a value nobody entered is a footing for another '
    'building, so none is drawn.',
    x: 0,
    y: y - 8,
    heightMm: 3.5,
    layer: DxfLayers.text,
  );
  return doc;
}
