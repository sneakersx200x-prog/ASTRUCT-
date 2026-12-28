<<<<<<< HEAD
// A Latin identifier in an Arabic line, held to its own order **in the string
// the widget is handed** - not in the paint.
//
// The distinction is the point: ltrRefs used to hand the widget the right
// characters and the page still drew uCol_Q, because the reordering happened at
// layout. So this file guards the text, and the painted order was read off a
// rendered picture by eye (frame-labels-zoom.png). A green here does not mean
// the page looks right; it means the page was given a string it cannot
// reorder. Do not read it as the other thing.
=======
// A Latin identifier in an Arabic line, held to its own order.
>>>>>>> ee78fbfb (seismic: one heading row for the storeys, a zero that is not a measurement, and an identifier that keeps its order)
//
// `Q_uCol` printed as `uCol_Q` on the portal frame page, and the cause was not
// the page: `ltrRefs` isolates each Latin run it finds, and its run stopped at
// the underscore. `Q` and `uCol` became two isolates with a neutral between
// them, a right-to-left paragraph placed the halves the other way round, and the
// reader saw a symbol that is not the symbol. Every identifier in this app
// carries an underscore - f_cu, f_y, b_j, A_s, Q_ujh, d_e - so the run was
// reversing all of them.
//
// The order a glyph is painted in cannot be read back from a widget test; what
// can be read back is the string the widget is handed, and that is where the
// defect lives: if the identifier is inside one isolate, the paragraph has
// nothing to reorder. Both halves are checked here - the string's characters in
// their order, and the isolate that keeps them in it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

/// True when [needle] sits inside one isolate pair (U+2066 ... U+2069) and
/// nothing else does.
bool _isolatedWhole(String haystack, String needle) {
  final int at = haystack.indexOf(needle);
  if (at < 0) return false;
  final int open = haystack.lastIndexOf('\u2066', at);
  final int close = haystack.indexOf('\u2069', at);
  if (open < 0 || close < 0) return false;
  // The isolate that holds the needle must hold all of it.
  return haystack.indexOf('\u2069', at) >= at + needle.length - 1 &&
      haystack.indexOf('\u2066', at + 1) < 0;
}

void main() {
  setUp(() => useLanguageForSession('ar'));

  test('an identifier with an underscore keeps its characters in order', () {
    const String sentence = 'قص العمود Q_uCol';
    final String out = ltrRefs(sentence);
    expect(out.contains('Q_uCol'), isTrue,
        reason: 'the identifier is not in the line at all: $out');
    expect(_isolatedWhole(out, 'Q_uCol'), isTrue,
        reason: 'Q_uCol is not held in one isolate, so the paragraph is free '
            'to place the halves the other way round: $out');
  });

  test('an expression on both sides of an equals sign stays one run', () {
    const String sentence = 'A_j = b_j·c2';
    final String out = ltrLine(sentence);
    expect(_isolatedWhole(out, 'A_j = b_j·c2'), isTrue,
        reason: 'the two sides of the equals sign are isolated apart, so the '
            'paragraph prints them backwards: $out');
  });

  testWidgets('a Text handed an identifier carries it in order', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: MaterialApp(
          home: Scaffold(body: Text(ltrRefs('قص العمود Q_uCol'))),
        ),
      ),
    );
    final Text text = tester.widget<Text>(find.byType(Text).first);
    expect(text.data, contains('Q_uCol'),
        reason: 'the string the widget was handed does not carry the '
            'identifier in its own order: ${text.data}');
    expect(text.data, contains('\u2066Q_uCol\u2069'),
        reason: 'the identifier is not isolated in the string the widget '
            'was handed: ${text.data}');
  });
}
