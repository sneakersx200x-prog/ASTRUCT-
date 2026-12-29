/// The project's plate set as PDF pages, for the report to carry.
///
/// The plates the app draws and the plates the report prints are one set: the
/// rows come from [beamRowsForModel], the sheets from the composer, and the
/// primitives from the emitter. Nothing is redrawn here - a second drawing of
/// one plate disagrees with the first the day either is fixed.
library;

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/model/building_model.dart';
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
      const PlateBridge().beamSheet(rows: rows, sheetNo: sheetNo);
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
