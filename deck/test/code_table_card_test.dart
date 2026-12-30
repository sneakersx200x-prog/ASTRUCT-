// The code-tables card: the table is the content, one line says what it settles,
// and the reading is small under it.
//
// The fixture below is a test fixture and says so: it is three columns and two
// rows of obviously made-up cells, and it exists to prove the card lays a table
// out, not to stand for any table in the code.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/code_tables.dart';
import 'package:astruct/widgets/code_table_card.dart';

const CodeTable _fixture = CodeTable(
  number: 'T-1',
  printed: 'T-1',
  page: '9-9',
  clause: '9-9-9',
  purpose: 'a fixture, not a table of the code',
  columns: <CodeTableColumn>[
    CodeTableColumn(label: 'first'),
    CodeTableColumn(label: 'second', unit: 'mm'),
    CodeTableColumn(label: 'third'),
  ],
  rows: <List<String>>[
    <String>['a1', '11', 'c1'],
    <String>['a2', '', 'c2'],
  ],
  state: 'read on the page',
  readOn: '1 Jan',
  dpi: 300,
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  ));
}

void main() {
  testWidgets('the card draws the cells, and one line of purpose above them',
      (WidgetTester tester) async {
    await _pump(tester, const CodeTableCard(table: _fixture));
    for (final String cell in <String>['a1', '11', 'c1', 'a2', 'c2']) {
      expect(find.text(cell), findsOneWidget, reason: 'cell $cell');
    }
    expect(find.text('a fixture, not a table of the code'), findsOneWidget);
    expect(find.text('second (mm)'), findsOneWidget);
    // An empty cell stays empty: no zero, no dash, nothing invented.
    expect(find.text('0'), findsNothing);
    expect(find.text('—'), findsNothing);
  });

  testWidgets('a table with no cells says so instead of drawing a frame',
      (WidgetTester tester) async {
    const CodeTable empty = CodeTable(
      number: 'T-2',
      printed: 'T-2',
      page: '9-9',
      clause: '',
      purpose: 'a fixture with no cells',
      columns: <CodeTableColumn>[],
      rows: <List<String>>[],
    );
    await _pump(tester, const CodeTableCard(table: empty));
    expect(find.textContaining('not loaded'), findsOneWidget);
  });

  testWidgets('a blank cell and a dash the print sets are two different facts',
      (WidgetTester tester) async {
    // "" is a place the paper leaves blank; "—" is a combination the table does
    // not cover. Rendering them the same would turn the second into the first.
    const CodeTable mixed = CodeTable(
      number: 'T-3',
      printed: 'T-3',
      page: '9-9',
      clause: '',
      purpose: 'a fixture with one blank cell and one dash',
      columns: <CodeTableColumn>[
        CodeTableColumn(label: 'first'),
        CodeTableColumn(label: 'second'),
      ],
      rows: <List<String>>[
        <String>['a1', '—'],
        <String>['a2', ''],
      ],
    );
    await _pump(tester, const CodeTableCard(table: mixed));
    expect(find.text('—'), findsOneWidget, reason: 'the dash is printed');
    // The blank cell is the empty string, which draws nothing: no dash and no
    // zero in its place.
    expect(find.text('0'), findsNothing);
    expect(
      tester.widgetList<Text>(find.text('')).length,
      greaterThanOrEqualTo(1),
      reason: 'the blank cell is there, and it is empty',
    );
  });
}
