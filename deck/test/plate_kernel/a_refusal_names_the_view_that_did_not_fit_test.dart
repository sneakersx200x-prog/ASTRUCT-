// A refusal names the drawing that did not fit, and how big it printed.
//
// The cover is one view. When its index was built at the set's 1:20 while
// declaring itself not to scale, it arrived twenty times the paper and the set
// came back with "no single sheet size holds every plate of the set with its
// words at 2.5 mm" - a sentence that names no plate, no view and no number, and
// sent whoever read it to the paper instead of to the scale. That sentence is
// still the fallback; it must not be the answer when there is something to say.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/plate_kernel.dart';

void main() {
  test('one view too big for the paper is named, with its printed size', () {
    // A table 400 mm wide on an A4 field of 277 mm: one view, and it cannot go
    // on the paper at any scale.
    final PlateView huge = ScheduleTable(
      title: 'SHEET INDEX',
      columns: const <ScheduleColumn>[ScheduleColumn('TITLE', 380)],
      rows: <List<String>>[
        <String>['A row wide enough to make the table wider than the paper'],
      ],
      scaleDenominator: 1,
    ).view();
    final LayoutResult laid = const LayoutEngine().compose(
      views: <PlateView>[huge],
      paper: const Paper(size: PaperSize.a4),
      block: const TitleBlock(
        project: '',
        title: 'SHEET INDEX',
        sheetNo: 'S-00',
      ),
    );
    expect(laid.sheets, isEmpty,
        reason: 'a 400 mm table cannot be an A4 sheet, and pretending it '
            'composed would be worse than the refusal');
    expect(laid.refusals, isNotEmpty,
        reason: 'an empty set with no sentence is the defect this holds');
    final String why = laid.refusals.join(' ');
    expect(why, contains('S-00'),
        reason: 'the refusal names the plate it is about');
    expect(why, contains('SHEET INDEX'),
        reason: 'and the view, so a reader knows which drawing to look at');
    expect(why, matches(RegExp(r'\d+ mm')),
        reason: 'and a size, because a number is what can be acted on');
    expect(why, isNot(contains('No single sheet size holds every plate')),
        reason: 'the fallback sentence names nothing and must not be the answer '
            'when there is a view to name');
  });
}
