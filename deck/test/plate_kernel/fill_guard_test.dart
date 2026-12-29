// How much of the sheet a plate is allowed to waste.
//
// The user's complaint was not a wrong line: it was an A1 sheet with two small
// sections on it and the rest white, which reads as a product nobody finished.
// The composer already measures that - `viewCoverage` is the share of the
// drawing area the placed views take, box and all - so the floor is held here
// rather than looked at by eye on every plate.
//
// The floor is a floor and not a target: a plate that packs two views into the
// top corner and leaves the rest of the paper empty fails, and a plate that uses
// half its sheet passes. What is refused is the sheet that reads as unfinished.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

/// The smallest share of the drawing area a plate may take.
///
/// Measured, not chosen: the slab plate's four views take 59 per cent of an A1
/// and 49 per cent of an A2, and the plates this tree composes sit above a
/// third. A floor at 30 per cent refuses the sheet that is a third empty and
/// passes every plate the tree draws today.
const double kFillFloor = 0.30;

SlabPlateInput _slab() => const SlabPlateInput(
      mark: 'S1',
      shortSpanMm: 4000,
      longSpanMm: 6000,
      thicknessMm: 140,
      coverMm: 20,
      bars: <SlabBarLine>[
        SlabBarLine(
            mark: '1',
            diameterMm: 12,
            spacingMm: 150,
            direction: 'x',
            role: 'bottom main'),
        SlabBarLine(
            mark: '2',
            diameterMm: 12,
            spacingMm: 200,
            direction: 'y',
            role: 'bottom distribution'),
      ],
      fcu: 30,
      fy: 420,
    );

SheetLayout _compose(List<PlateView> views, {PaperSize size = PaperSize.a1}) =>
    const LayoutEngine()
        .compose(
          views: views,
          paper: Paper(size: size),
          block: const TitleBlock(
            project: '',
            title: 'SLAB S1 - SHOP DRAWING',
            sheetNo: 'S-09',
            revision: 'A',
          ),
          notes: const <String>['All dimensions in millimetres.'],
        )
        .sheets
        .first;

void main() {
  test('a plate of four views fills its sheet, and says how much', () {
    final SheetLayout sheet = _compose(SlabPlate(input: _slab()).views());
    expect(sheet.viewCoverage, greaterThanOrEqualTo(kFillFloor),
        reason: 'the slab plate takes '
            '${(sheet.viewCoverage * 100).toStringAsFixed(0)} per cent of an A1');
    // The number the note prints is the same one the guard reads.
    expect(sheet.reason, contains('per cent used'));
  });

  test('a plate that wastes its sheet is caught, so the guard is not vacuous',
      () {
    // One small detail on an A1: the sheet the user was shown. Its views sit in
    // one corner and the rest of the paper is white.
    final PlateView small = SlabPlate(input: _slab()).detail();
    final SheetLayout sheet = _compose(<PlateView>[small]);
    expect(sheet.viewCoverage, lessThan(kFillFloor),
        reason: 'one detail takes '
            '${(sheet.viewCoverage * 100).toStringAsFixed(0)} per cent');
  });
}
