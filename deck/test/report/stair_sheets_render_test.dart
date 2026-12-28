// The six sheets, built from the engine's own numbers and checked before
// anybody looks at them.
//
// This test is the reason the sheets are not a pile of hand-placed boxes: it
// builds them the way the app does, then asks each one where its views landed
// and how much of the field they cover. A sheet whose box sits on the title
// block, runs off the field, or covers less than a third of its paper fails
// here, before it is exported and before it is sent.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/shop_sheet.dart';
import 'package:astruct/report/stair_sheet.dart';

/// The stair the set is drawn from: the same 3060 / 1200 / 160 / 3520 x 2550
/// the plan-extent test uses.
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
  final project = Project(name: 'stair set', modules: {
    'model': {'storeyHeightM': 3.06},
  });
  final space = StairSpaceSolver.solve(spaceInput, project: project);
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
      spaceInput: spaceInput, base: input, space: space);
  final worst = detail.flights.firstWhere((f) => f.isWorst,
      orElse: () => detail.flights.first);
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
  project: 'عمارة سكنية - القاهرة',
  client: 'المالك',
  consultant: 'الإنشائي',
  title: 'السلّم - الدور النموذجي',
  subtitle: 'لوحة تنفيذية',
  scale: 'حسب ما هو موضح',
  sheetNo: 'S-01',
  revision: 'A',
  date: '2026-12-28',
  drawn: 'S.E.',
);

// Notes are dictionary keys: the sheet's language picks the sentence.
const List<String> stairSetNotes = <String>[
  'All dimensions in millimetres unless noted otherwise.',
  'Concrete grade and steel grade as stated in the STAIR DATA table.',
  'Bars are placed as scheduled; no substitution without the engineer.',
];

void main() {
  final d = stairSheetDataForTheSet();

  test('the stair is the one the set was calculated on', () {
    expect(d.space.fits, isTrue, reason: d.space.verdict);
    expect(d.space.requiredLengthMm, closeTo(3520, 1e-9));
    expect(d.space.requiredWidthMm, closeTo(2500, 1e-9));
    expect(d.space.flightRunMm, closeTo(2320, 1e-9));
    expect(d.space.riserMm, closeTo(170, 1e-9));
    expect(d.space.treadMm, closeTo(290, 1e-9));
    expect(d.detail.refused, isFalse, reason: d.detail.refusal ?? '');
    expect(d.detail.marks, isNotEmpty);
    expect(d.waistMm, closeTo(d.detail.designThicknessMm, 1e-9),
        reason: 'the sheet draws the waist the steel was worked out on');
  });

  // Each sheet is built with its own block. Built from one shared block, all
  // six carried ST-01 in the title block, and the number a reader checks
  // against the transmittal was the number of the first sheet.
  ShopTitleBlock blockFor(int n, String title) =>
      stairSheetBlock(sheet: n, base: stairSetBlock, title: title);

  final sheets = <String, ShopSheet>{
    'S-01': stairSheet01(
        d: d,
        block: blockFor(1, 'السلّم - الدور النموذجي'),
        notes: stairSetNotes),
    'S-02': stairSheet02(
        d: d, block: blockFor(2, 'السلّم - التسليح'), notes: stairSetNotes),
    'S-03': stairSheet03(
        d: d, block: blockFor(3, 'السلّم - القطاعات'), notes: stairSetNotes),
    'S-04': stairSheet04(
        d: d, block: blockFor(4, 'السلّم - التفاصيل'), notes: stairSetNotes),
    'S-05': stairSheet05(
        d: d, block: blockFor(5, 'السلّم - جدول الأسياخ'), notes: stairSetNotes),
    'S-06': stairSheet06(
        d: d,
        block: blockFor(6, 'السلّم - الملاحظات'),
        siteNotes: stairSetNotes),
  };

  for (var i = 0; i < 6; i++) {
    final key = 'S-0${i + 1}';
    test('$key prints its own sheet number', () {
      expect(sheets[key]!.block.sheetNo, stairSheetNumbers[i]);
    });
  }

  for (final e in sheets.entries) {
    test('${e.key} has no box on the title block, off the field or on top of '
        'another, and covers a third of its paper', () {
      final s = e.value;
      expect(s.faults, isEmpty, reason: '${e.key}: ${s.faults.join('; ')}');
      expect(s.inkFraction, greaterThanOrEqualTo(0.35),
          reason: '${e.key} ink ${(s.inkFraction * 100).toStringAsFixed(1)}%');
      expect(s.entities, isNotEmpty);
      // The DXF is written from the same marks as the page: a dimension whose
      // line disagrees with its number throws here rather than in AutoCAD.
      expect(() => s.toDxf().toDxf(), returnsNormally);
    });
  }
}
