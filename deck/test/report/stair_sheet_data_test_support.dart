import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/report/shop_sheet.dart';
import 'package:astruct/report/stair_sheet.dart';

import '../engine/stair_project_test_support.dart';

/// The stair the drawing set is built on: 3060 storey, 1200 flight, 160 waist,
/// in a 3520 x 2550 opening - the same numbers the plan extent test uses, so the
/// sheet and the plan cannot disagree about which stair is drawn.
///
/// The design comes from detail.flights.firstWhere(isWorst), not from
/// StairEngine.run: the detailer raises the thickness in auto mode, and a sheet
/// that ran its own design would draw 160 over a 175 section.
StairSheetData stairSheetDataForTheSet({double coverMm = 25}) {
  const spaceInput = StairSpaceInput(
    openingLengthMm: 3520,
    openingWidthMm: 2550,
    unitsPerFloor: 2,
    stairWidthMm: 1200,
    waistMm: 160,
    finishesMm: 30,
    landingThicknessMm: 160,
  );

  final project = stairProjectAtStoreyHeightMm(3060);
  final space = StairSpaceSolver.solve(spaceInput, project: project);
  if (!space.fits) {
    throw StateError('the space refused the stair');
  }

  final input = StairInput(
    goingMm: space.treadMm,
    riserMm: space.riserMm,
    goingsPerFlight: space.goingsPerFlight,
    flightWidthM: space.widthMm / 1000,
    centrelineMm: space.flightSpanMm,
    thicknessMm: spaceInput.waistMm,
    fcu: 30,
    fy: 420,
    coverMm: coverMm,
    barMm: 12,
    bearingMm: 200,
    restraint: StairRestraint.simplySupported,
    loading: StairLoading.static,
    finishesKnm2: 1.5,
    liveKnm2: 3.0,
  );

  final detail = StairDetailer.detail(
    spaceInput: spaceInput,
    base: input,
    space: space,
  );
  if (detail.refused) {
    throw StateError('the stair was not detailed');
  }

  final worst = detail.flights.firstWhere(
    (f) => f.isWorst,
    orElse: () => detail.flights.first,
  );

  return StairSheetData(
    project: project,
    space: space,
    spaceInput: spaceInput,
    design: worst.design,
    input: input,
    detail: detail,
    coverMm: coverMm,
    scaleDenominator: 25,
  );
}

const ShopTitleBlock stairSetBlock = ShopTitleBlock(
  project: 'RESIDENTIAL BUILDING - CAIRO',
  client: 'OWNER',
  consultant: 'STRUCTURAL',
  title: 'STAIRCASE - TYPICAL FLOOR',
  subtitle: 'SHOP DRAWING',
  scale: 'AS SHOWN',
  sheetNo: 'S-01',
  revision: 'A',
  date: '2026-12-28',
);

/// The same block for a given sheet number. One block shared by six sheets
/// printed S-01 on all of them; the number is the one field a set must not
/// share.
ShopTitleBlock stairBlockFor(String sheetNo) => ShopTitleBlock(
      project: stairSetBlock.project,
      client: stairSetBlock.client,
      consultant: stairSetBlock.consultant,
      title: stairSetBlock.title,
      subtitle: stairSetBlock.subtitle,
      scale: stairSetBlock.scale,
      sheetNo: sheetNo,
      revision: stairSetBlock.revision,
      date: stairSetBlock.date,
    );

const List<String> stairSetNotes = <String>[
  'All dimensions in millimetres unless noted otherwise.',
  'Concrete grade and steel grade as stated in the STAIR DATA table.',
  'Bars are placed as scheduled; no substitution without the engineer.',
  'Cover to reinforcement as stated in the notes of S-06.',
];
