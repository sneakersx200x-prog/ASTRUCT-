// The rule that decides what counts as prose, held to the six paragraphs the
// census found on 31 December.
//
// Three of them are sentences in English on an Arabic page, and three are Latin
// by nature - a reference list, a formula with its references, and a row of
// counts. A rule that cannot tell them apart either reports three defects that
// are not there or misses three that are.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'arabic_page_guard.dart';

/// Puts one paragraph on screen and reads it back through the guard, which is
/// the only path that matters: the guard reads what was laid out.
Future<List<String>> _read(WidgetTester tester, String paragraph) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 360, child: Text(paragraph)),
      ),
    ),
  );
  await tester.pump();
  return englishParagraphsOn(tester);
}

void main() {
  const List<String> prose = <String>[
    'one verdict for every row it is checked on',
    'the width of a tie is not less than 1/20 of its clear span, subject to the '
        'slenderness limit of 6-7-1-3, and it need not exceed 450 mm. The design '
        'takes the smaller of the two',
    'the row-by-row arrangement of the bars is not computed in the engine yet: '
        'the schedule prints each bar as text, and the clear spacing is a '
        'distance between rows',
  ];
  const List<String> latinByNature = <String>[
    'ECP 201-2012 · tables (7-1) (7-2) (7-3) (8-2-b)',
    'f_ct = f_ct(N)+f_ct(M) <= f_ctr/(eta1 eta), Eq [4-88]; t_v = 919 mm, eta = '
        '1.4 from Table (4-16), p.4-75',
    '42 of 76 · 11 need an input · 23 not applicable',
  ];

  for (final String p in prose) {
    testWidgets('prose in the wrong language is reported: ${p.substring(0, 24)}',
        (WidgetTester tester) async {
      expect(await _read(tester, p), <String>[p]);
    });
  }

  for (final String p in latinByNature) {
    testWidgets('Latin by nature is not a defect: ${p.substring(0, 24)}',
        (WidgetTester tester) async {
      expect(await _read(tester, p), isEmpty);
    });
  }

  testWidgets('an Arabic paragraph is never reported', (WidgetTester tester) async {
    expect(
      await _read(tester, 'الحوائط مش محسوبة: الغطاء مش مدخل، والصف بيسمّي اللي ناقص'),
      isEmpty,
    );
  });
}
