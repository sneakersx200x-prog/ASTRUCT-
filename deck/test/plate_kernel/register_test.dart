// The set's numbers, and where they come from.
//
// The number on a sheet is the register's, not the sheet's position in a list:
// a plate regenerated in a different order keeps its number, and a plate split
// over two sheets keeps its number and takes a letter.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:test/test.dart';

void main() {
  test('the register holds the set, in the order a reader reads it', () {
    final List<String> numbers =
        PlateRegister.plates.map((p) => p.number).toList();
    expect(numbers.length, 14);
    expect(numbers.first, 'S-00');
    expect(numbers.last, 'S-12');
    expect(numbers, contains('S-03a'));
    expect(numbers, contains('S-03b'));
    // Nothing repeats, and nothing is out of order: the ordinals only go up.
    expect(numbers.toSet().length, numbers.length);
    var last = -1;
    for (final p in PlateRegister.plates) {
      expect(p.ordinal, greaterThanOrEqualTo(last),
          reason: '${p.number} sits after a higher number');
      last = p.ordinal;
    }
    // Every plate has both of its names.
    for (final p in PlateRegister.plates) {
      expect(p.title.trim(), isNotEmpty);
      expect(p.titleAr.trim(), isNotEmpty);
    }
  });

  test('a plate in two parts is one ordinal with two letters', () {
    final PlateEntry a = PlateRegister.byNumber('S-03a')!;
    final PlateEntry b = PlateRegister.byNumber('S-03b')!;
    expect(a.ordinal, 3);
    expect(b.ordinal, 3);
    expect(a.part, 'a');
    expect(b.part, 'b');
    expect(PlateRegister.byNumber('S-04')!.part, '');
  });

  test('a sheet carries the number it was given, not its place in the list', () {
    // The second sheet of a two-sheet plate: same number, letter b.
    expect(LayoutEngine.sheetLabelFor('S-03', 0, 2), 'S-03a');
    expect(LayoutEngine.sheetLabelFor('S-03', 1, 2), 'S-03b');
    // A whole plate keeps its own number whatever its position.
    expect(LayoutEngine.sheetLabelFor('S-08', 0, 1), 'S-08');
    expect(LayoutEngine.sheetLabelFor('S-10', 3, 1), 'S-10');
    // A number that already carries a letter is not lettered again.
    expect(LayoutEngine.sheetLabelFor('S-03a', 0, 2), 'S-03a');
    // A sheet with no number stays without one rather than inventing one.
    expect(LayoutEngine.sheetLabelFor('', 0, 3), '');
  });

  test('the number on the paper is the register number', () {
    final List<PlateView> views = <PlateView>[
      ScheduleTable(
        title: 'BAR SCHEDULE',
        columns: const <ScheduleColumn>[
          ScheduleColumn('MARK', 20),
          ScheduleColumn('BARS', 40),
        ],
        rows: <List<String>>[
          <String>['B1', '3Ø16'],
        ],
        scaleDenominator: 50,
      ).view(),
    ];
    final LayoutResult laid = const LayoutEngine().compose(
      views: views,
      paper: const Paper(size: PaperSize.a4),
      block: const TitleBlock(
        project: '',
        title: 'BEAM DETAILS',
        sheetNo: 'S-03a',
      ),
    );
    expect(laid.sheets, isNotEmpty);
    expect(laid.sheets.first.sheetLabel, 'S-03a');
    // And it is on the paper, in the block, not only in the layout object.
    final List<Prim> prims = const Emitter().sheet(
      laid.sheets.first,
      tally: <String, int>{},
    );
    final List<String> words = <String>[
      for (final Prim p in prims)
        if (p.text != null) p.text!,
    ];
    expect(words, contains('S-03a'),
        reason: 'the sheet number is not printed on the sheet');
  });

  test('a plate with no content is refused by name, not drawn empty', () {
    // S-04 has nothing: there is no pile-classified footing in the building.
    final String? s04 = PlateRegister.refusalFor('S-04');
    expect(s04, isNotNull);
    expect(s04, contains('S-04'));
    expect(s04, contains('توزيع الخوازيق'));
    // S-07 and S-08 wait on a beam design that the model does not carry.
    expect(PlateRegister.refusalFor('S-07'), contains('S-07'));
    expect(PlateRegister.refusalFor('S-08'), contains('S-08'));
    // A partial plate is drawn: it says on its face what it is short of.
    expect(PlateRegister.refusalFor('S-09'), isNull);
    expect(PlateRegister.refusalFor('S-12'), isNull);
    // A number nobody registered is named as such.
    expect(PlateRegister.refusalFor('S-99'), contains('not in the register'));
  });

  test('every number a note mentions is a plate in the register', () {
    const List<String> notes = <String>[
      'The column schedule is on S-06; the beam details wait on S-08.',
      'Pile cap detail: S-03b. Footing plan: S-02.',
      'Nothing here points at S-04 yet.',
    ];
    for (final String note in notes) {
      for (final String n in PlateRegister.referencesIn(note)) {
        expect(PlateRegister.byNumber(n), isNotNull,
            reason: 'the note points at $n, which the register does not hold');
      }
    }
    // A number that is not in the set is caught, so the check is not vacuous.
    expect(PlateRegister.referencesIn('see S-42'), <String>['S-42']);
    expect(PlateRegister.byNumber('S-42'), isNull);
  });
}
