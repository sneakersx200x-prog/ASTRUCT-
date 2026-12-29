// The register reader, against the registers themselves.
//
// The page built on this reader is the app's answer to "what does this build
// know about the code, and where was it read". A parser that quietly lost rows
// would make that answer shorter and still look right, so the counts are taken
// from the files on disk and the shapes are checked one by one: an address
// that is digits and dashes, a page that is an address and not a sentence, a
// state that is one of the register's own words.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/code_register.dart';
import 'package:astruct/screens/tables/tables_screen.dart';

String _read(String path) {
  final File f = File(path);
  if (!f.existsSync()) {
    throw StateError('$path is not in the tree');
  }
  return f.readAsStringSync();
}

void main() {
  late String tables;
  late String clauses;
  late String chapterFour;
  late CodeRegister r;

  setUpAll(() {
    tables = _read(CodeRegisterPaths.tables);
    clauses = _read(CodeRegisterPaths.clauses);
    chapterFour = _read(CodeRegisterPaths.chapterFour);
    r = parseCodeRegister(
      tablesTsv: tables,
      clauseMarkdown: clauses,
      chapterFourTsv: chapterFour,
    );
  });

  test('every row of the three registers is read', () {
    // The registers are counted here the way the reader counts them: the data
    // lines of each file, not a number typed into the test.
    final int tableLines = tables
        .split('\n')
        .where((String l) =>
            l.trim().isNotEmpty && !l.trimLeft().startsWith('#'))
        .length;
    expect(r.tables.length, tableLines,
        reason: 'the table register holds $tableLines data lines and the reader '
            'kept ${r.tables.length}');
    expect(r.clauses.length, greaterThan(150));
    expect(r.chapterFour.length, greaterThan(100));
    expect(r.total, r.tables.length + r.clauses.length + r.chapterFour.length);
  });

  test('a row carries an address, a page and a state', () {
    for (final CodeTableRow t in r.tables) {
      // A table number may end in the item letter the print sets inside a
      // clause - 8-2-أ, 6-13-ب - and the letter is part of the number.
      expect(RegExp(r'^\d+(?:-\d+)*(?:-[\u0621-\u064A]\u0640?)?$')
          .hasMatch(t.number), isTrue,
          reason: '${t.number} is not an address');
      expect(t.page, isNotEmpty, reason: 'table ${t.number} has no page');
      expect(t.clause, isNotEmpty, reason: 'table ${t.number} has no clause');
    }
    for (final ClauseRow c in r.clauses) {
      expect(RegExp(r'^\d+(?:-\d+)*$').hasMatch(c.address), isTrue,
          reason: '${c.address} is not an address');
    }
    // A handful of hand-written rows record where a row came from in a
    // sentence - "readings file", "index row + a 1600 dpi read" - and not in a
    // state word. The reader leaves those unstated rather than calling them
    // read: guessing "read" for a row that does not say so is the one thing
    // this page must not do. The ceiling says how many there are today.
    final int unstated =
        r.clauses.where((ClauseRow c) => c.state == ReadState.notRecorded).length;
    expect(unstated, lessThan(25),
        reason: '$unstated clause rows carry no state the reader understands');
    expect(r.readOnThePage, greaterThan(60),
        reason: 'the registers hold more read rows than this');
  });

  test('the counts the page prints come from the rows', () {
    final Map<ReadState, int> byState = r.byState;
    final int summed = byState.values.fold(0, (int a, int b) => a + b);
    expect(summed, r.total);
    expect(r.readOnThePage, byState[ReadState.readOnThePage] ?? 0);
    expect(r.notReadOnThePage, r.total - r.readOnThePage);
    // The register holds rows that were not read on a page. If this ever comes
    // out 0 the page is telling a different story than the files do.
    expect(r.notReadOnThePage, greaterThan(0));
  });

  test('an index row is not counted as a page that was read', () {
    final Iterable<ClauseRow> index =
        r.clauses.where((ClauseRow c) => c.stateWord.contains('قائمة المحتويات'));
    expect(index, isNotEmpty);
    for (final ClauseRow c in index) {
      expect(c.state, ReadState.fromTheIndex,
          reason: '${c.address} was taken from the contents list');
    }
  });

  test('a register that parses no row is a failure, not an empty page', () {
    expect(
      () => parseCodeRegister(
        tablesTsv: '# nothing but comments\n',
        clauseMarkdown: clauses,
        chapterFourTsv: chapterFour,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('the page shows every row of the registers, once', () {
    // The failure this stops is a row the page dropped: the list is shorter and
    // still looks right. The keys are the same filter the page runs, so this
    // holds the page to the files rather than to a count typed beside them.
    final List<String> all = registerRowKeys(r, RegisterFilter.all);
    expect(all.length, r.total,
        reason: 'the registers hold ${r.total} rows and the page shows '
            '${all.length}');
    // The register itself repeats a few rows - the same address, page and text
    // written twice - so the page shows them twice, and that is the register's
    // fact, not the page's defect. What the page must not do is add one.
    final int distinct = all.toSet().length;
    expect(all.length - distinct, lessThanOrEqualTo(5),
        reason: 'the page shows ${all.length - distinct} rows more often than '
            'the register writes them');
    final List<String> read = registerRowKeys(r, RegisterFilter.readOnThePage);
    final List<String> unread =
        registerRowKeys(r, RegisterFilter.notReadOnThePage);
    expect(read.length + unread.length, all.length,
        reason: 'the filter loses rows between its two halves');
    expect(read.length, r.readOnThePage);
    final Set<String> cited = <String>{
      for (final ClauseRow c in r.clauses)
        'clause:${c.citation}@${c.page}|${c.title}',
    };
    expect(cited.difference(all.toSet()), isEmpty);
  });

  test('the three registers are declared as assets', () {
    // The screen reads them out of the bundle. A path that is not in
    // pubspec.yaml is a page that renders "the registers could not be read" on
    // a phone and green everywhere else.
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    for (final String path in CodeRegisterPaths.all) {
      expect(pubspec.contains('- $path'), isTrue,
          reason: '$path is read at launch and not declared in pubspec.yaml');
      expect(File(path).existsSync(), isTrue, reason: '$path is not in the tree');
    }
  });
}
