/// The project's plate set as PDF pages, for the report to carry.
///
/// The plates the app draws and the plates the report prints are one set: the
/// rows come from [beamRowsForModel], the sheets from the composer, and the
/// primitives from the emitter. Nothing is redrawn here - a second drawing of
/// one plate disagrees with the first the day either is fixed.
library;

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/model/building_model.dart';
import '../engine/input/project/project.dart';
import '../plate_kernel/plate_kernel.dart';
import 'prim_page.dart';

/// The beams plate set, one page per composed sheet.
///
/// Two sheets on A2 for a five-metre line: the schedule and the elevation on
/// the first, the sections on the second. A set that fits no sheet of the size
/// asked for comes back empty, and [refusals] carries the composer's own
/// sentence rather than a page nobody can read.
List<pw.Page> beamPlatePages({
  required BuildingModel model,
  // The project whose name goes on the block. The report printed the beams
  // with a blank where the project belongs, so a page handed to a client did
  // not say which building it was drawn for.
  required Project project,

  /// The two faces the report prints with. Passed as fonts rather than as the
  /// report's font bundle so this file stays free of the Flutter bundle the
  /// bundle is loaded through: the page builder is then runnable on its own.
  required pw.Font latin,
  required pw.Font arabic,
  List<String>? refusals,
  String sheetNo = 'S-08',
  Paper paper = const Paper(size: PaperSize.a2),
}) {
  final List<BeamRow> rows = beamRowsForModel(model, refusals: refusals);
  if (rows.isEmpty) return const <pw.Page>[];
  final BridgeResult bridge =
      const PlateBridge().beamSheet(
        rows: rows,
        sheetNo: sheetNo,
        project: project.name,
      );
  return _pages(bridge, refusals: refusals, paper: paper, latin: latin, arabic: arabic);
}

/// The footings plate set: one detail sheet carrying every pad size the design
/// reached, and the schedule that belongs with it.
///
/// The bridge had this plate and the report never asked for it. The set the
/// report printed was the beams, the piles and the general schedule, so a pad
/// designed on the footings page had no sheet in the file that goes to the
/// site - a member with no plate is a member nobody builds from a drawing.
List<pw.Page> footingPlatePages({
  required BuildingModel model,
  required Project project,
  required pw.Font latin,
  required pw.Font arabic,
  List<String>? refusals,
  String sheetNo = PlateRegister.footingDetails,
  Paper paper = const Paper(size: PaperSize.a2),
}) {
  final List<FootingPlateInput> footings =
      footingInputsForModel(model, project, refusals: refusals);
  final BridgeResult bridge = const PlateBridge().footingSheet(
    footings: footings,
    sheetNo: sheetNo,
    project: project.name,
  );
  return _pages(bridge, refusals: refusals, paper: paper, latin: latin, arabic: arabic);
}

/// The bridge's plates as report pages, and the composer's own sentence in
/// [refusals] when there are none.
List<pw.Page> _pages(
  BridgeResult bridge, {
  List<String>? refusals,
  required Paper paper,
  required pw.Font latin,
  required pw.Font arabic,
}) {
  if (bridge.plates.isEmpty) {
    refusals?.addAll(bridge.refusals);
    return const <pw.Page>[];
  }
  final LayoutResult set = const LayoutEngine().composeSet(
    plates: <PlateRequest>[
      for (final BridgePlate plate in bridge.plates) plate.at(10),
    ],
    paper: paper,
  );
  if (set.sheets.isEmpty) {
    refusals?.addAll(set.refusals);
    return const <pw.Page>[];
  }
  return <pw.Page>[
    for (final SheetLayout sheet in set.sheets)
      primPage(
        prims: const Emitter().sheet(sheet, tally: <String, int>{}),
        paper: sheet.paper,
        latin: latin,
        arabic: arabic,
      ),
  ];
}
