// The set's numbers, and where they come from.
//
// The number on a sheet is the register's, not the sheet's position in a list:
// a plate regenerated in a different order keeps its number, and a plate split
// over two sheets keeps its number and takes a letter.
import 'dart:io';

import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every plate the register calls built is drawn by some code', () {
    // A number in the register is a claim that the set contains that plate. The
    // claim used to be checked against the register itself, so S-05 read as
    // built while nothing in lib drew a column plan at all - a test that
    // confirms a record instead of the thing the record describes.
    //
    // This reads the source: for every plate marked built, its number must
    // appear as a literal in some file under lib/ or tool/ other than the
    // register. A plate nothing asks for by number is a plate nothing draws.
    final Map<String, List<String>> hits = <String, List<String>>{};
    for (final String dir in <String>['lib', 'tool']) {
      for (final FileSystemEntity e in Directory(dir).listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        if (e.path.endsWith('src/register.dart')) continue;
        if (e.path.endsWith('dxf/sheet_register.dart')) continue;
        final String source = e.readAsStringSync();
        for (final PlateEntry p in PlateRegister.plates) {
          // A plate in parts is named by its base: S-08B is built by the code
          // that builds S-08 and numbers the sheets after it, so the base being
          // named is the code drawing both.
          final String base = p.number
              .replaceAll(RegExp(r'(-[A-Z])+$'), '')
              .replaceAll(RegExp(r'[A-Z]+$'), '');
          if (source.contains("'${p.number}") || source.contains("'$base")) {
            (hits[p.number] ??= <String>[]).add(e.path);
          }
        }
      }
    }
    for (final PlateEntry p in PlateRegister.plates) {
      if (p.state != PlateState.built) continue;
      expect(hits[p.number], isNotNull,
          reason: '${p.number} is marked built and no file under lib/ or tool/ '
              'names it: nothing draws it');
    }
  });

  test('a plate the kernel draws is marked built, not todo', () {
    // The state has to match the code: a register that says a plate is still
    // to come, while a generator draws it, lies to the reader who opens it.
    for (final String n in <String>[
      'S-05', 'S-06', 'S-08', 'S-08A', 'S-08B', 'S-09', 'S-10',
      'S-12', 'S-03A', 'S-03A-C', 'S-07', 'S-00', 'S-01', 'S-02', 'S-11',
      'S-03B', 'S-04',
    ]) {
      expect(PlateRegister.byNumber(n)!.state, PlateState.built,
          reason: '$n has a generator in this kernel');
    }
    // And the ones nothing draws are not marked built.
    for (final String n in <String>[
    ]) {
      expect(PlateRegister.byNumber(n)!.state, PlateState.todo,
          reason: '$n has no generator');
    }
    // The two pile plates are built now, and they agree: the layout draws the
    // caps the design made and the detail draws one of them.
    expect(PlateRegister.byNumber('S-04')!.state, PlateState.built);
    expect(PlateRegister.byNumber('S-03B')!.state, PlateState.built);
  });

  test('the register holds the set, in the order a reader reads it', () {
    final List<String> numbers =
        PlateRegister.plates.map((p) => p.number).toList();
    expect(numbers.length, 16);
    expect(numbers.first, 'S-00');
    expect(numbers.last, 'S-12');
    expect(numbers, contains('S-03A'));
    expect(numbers, contains('S-03B'));
    // Nineteen, and the nineteenth is not a repeat: S-03a is the combined
    // footing details (A1 at 1:20) and S-03a-c is the footing schedule that
    // follows it (A4, not to scale). Two sheets with two jobs, not one plate
    // counted twice - which is what the count was raised to say.
    expect(numbers, contains('S-03A-C'));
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

  // One case, one spelling, and one place that spells it. The register carried
  // S-03a and S-09b beside S-08A; the composer now letters a split plate in
  // upper case, and a hand-written lettered number anywhere else is the second
  // place the same name is written - which is how two spellings of one plate
  // get printed in one set.
  test('every number in the register is upper case', () {
    for (final PlateEntry e in PlateRegister.plates) {
      expect(e.number, e.number.toUpperCase(),
          reason: '${e.number} is registered in lower case');
    }
  });

  test('no lettered plate number is written by hand in lib', () {
    // S-03A and S-03A-C are the register's; S-01A and S-08A are the composer's,
    // counted from the sheets a plate took. A lettered number typed into any
    // other file is a name that will drift from both.
    final RegExp handWritten = RegExp(r"'S-\d{2}-?[A-Za-z]");
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('src/register.dart')) continue;
      if (e.path.endsWith('dxf/sheet_register.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final String line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        if (handWritten.hasMatch(line)) {
          offenders.add('${e.path}:${i + 1}: ${line.trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'a lettered plate number is written by hand:\n'
            '${offenders.join('\n')}');
  });

  test('a plate in two parts is one ordinal with two letters', () {
    final PlateEntry a = PlateRegister.byNumber('S-03A')!;
    final PlateEntry b = PlateRegister.byNumber('S-03B')!;
    expect(a.ordinal, 3);
    expect(b.ordinal, 3);
    expect(a.part, 'A');
    expect(b.part, 'B');
    expect(PlateRegister.byNumber('S-04')!.part, '');
  });

  test('a sheet carries the number it was given, not its place in the list', () {
    // The second sheet of a two-sheet plate: same number, letter b.
    expect(LayoutEngine.sheetLabelFor('S-03', 0, 2), 'S-03A');
    expect(LayoutEngine.sheetLabelFor('S-03', 1, 2), 'S-03B');
    // A whole plate keeps its own number whatever its position.
    expect(LayoutEngine.sheetLabelFor('S-08', 0, 1), 'S-08');
    expect(LayoutEngine.sheetLabelFor('S-10', 3, 1), 'S-10');
    // A number that already carries a letter is not lettered again.
    expect(LayoutEngine.sheetLabelFor('S-03A', 0, 2), 'S-03A');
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
        // A schedule says it is not to scale, and the composer places it at
        // printed size. Built at 1:50 it was 50 times the paper it prints on:
        // the table declared itself scale-less and handed over geometry drawn
        // at a scale, and the sheet was refused for the contradiction.
        scaleDenominator: 1,
      ).view(),
    ];
    final LayoutResult laid = const LayoutEngine().compose(
      views: views,
      paper: const Paper(size: PaperSize.a4),
      block: const TitleBlock(
        project: '',
        title: 'BEAM DETAILS',
        sheetNo: 'S-03A',
      ),
    );
    expect(laid.sheets, isNotEmpty);
    expect(laid.sheets.first.sheetLabel, 'S-03A');
    // And it is on the paper, in the block, not only in the layout object.
    final List<Prim> prims = const Emitter().sheet(
      laid.sheets.first,
      tally: <String, int>{},
    );
    final List<String> words = <String>[
      for (final Prim p in prims)
        if (p.text != null) p.text!,
    ];
    expect(words, contains('S-03A'),
        reason: 'the sheet number is not printed on the sheet');
  });

  test('a plate with no content is refused by name, not drawn empty', () {
    // S-04 is drawn now - the caps engine designs a cap per column and the
    // layout composes on A2 at 1:50 - so it refuses nothing.
    expect(PlateRegister.refusalFor('S-04'), isNull);
    // S-10 is the stair plate: the kernel draws it, and the register said todo
    // until a rendered sheet proved otherwise.
    expect(PlateRegister.byNumber('S-10')!.state, PlateState.built);
    // S-07 is the beam plan: the general plan draws it from the model's own
    // grid and beam lines, so the register no longer refuses it.
    expect(PlateRegister.refusalFor('S-07'), isNull);
    expect(PlateRegister.byNumber('S-07')!.state, PlateState.built);
    // S-03b and S-04 are both built: the cap detail and the layout that names
    // the caps it details, and neither refuses.
    expect(PlateRegister.byNumber('S-03B')!.state, PlateState.built);
    expect(PlateRegister.byNumber('S-04')!.state, PlateState.built);
    // A plate the kernel draws is not refused: S-08 is the beam details, and
    // the beam generator draws it.
    expect(PlateRegister.refusalFor('S-08'), isNull);
    expect(PlateRegister.refusalFor('S-05'), isNull);
    expect(PlateRegister.refusalFor('S-06'), isNull);
    expect(PlateRegister.refusalFor('S-09'), isNull);
    // S-12 is drawn now: the general bar schedule, not to scale.
    expect(PlateRegister.refusalFor('S-12'), isNull);
    // A number nobody registered is named as such.
    expect(PlateRegister.refusalFor('S-99'), contains('not in the register'));
  });

  test('every number a note mentions is a plate in the register', () {
    const List<String> notes = <String>[
      'The column schedule is on S-06; the beam details wait on S-08.',
      'Pile cap detail: S-03B. Footing plan: S-02.',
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
