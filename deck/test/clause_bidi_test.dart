import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/results/bidi.dart';

void main() {
  test('a clause number keeps its digits in order inside Arabic', () {
    const String arabic =
        'مش محسوب: الحمل المحوري والحمل الأفقي (بالجساءة)، مع التواء 7-3-2-3-8 ص.138';
    final String out = isolateClauseNumbers(arabic);
    expect(out.contains('\u20667-3-2-3-8\u2069'), isTrue,
        reason: 'the clause must be one isolated left-to-right run');
    expect(out.contains('7-3-2-3-8'), isTrue);
    // Nothing else in the sentence is touched.
    expect(out.replaceAll('\u2066', '').replaceAll('\u2069', ''), arabic);
  });

  test('a single number is left alone, a range of pages is not', () {
    expect(isolateClauseNumbers('ص.138'), 'ص.138');
    expect(isolateClauseNumbers('ص.138-139'), 'ص.\u2066138-139\u2069');
  });

  testWidgets('a run without marks is drawn right to left, and with them in order',
      (WidgetTester t) async {
    // The measurement the fix rests on: where each digit of `8-7-3-2-3` lands
    // on the line. Without the marks the boxes run right to left, so a reader
    // sees the number backwards; with them the boxes run in the order it was
    // written. A test that only checked the characters were present would pass
    // on the broken line.
    List<double> lefts(String s) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: s, style: const TextStyle(fontSize: 26)),
        textDirection: TextDirection.rtl,
      )..layout();
      final int start = s.indexOf('8-7-3-2-3');
      return <double>[
        for (int i = start; i < start + 7; i++)
          tp
              .getBoxesForSelection(
                  TextSelection(baseOffset: i, extentOffset: i + 1))
              .first
              .left,
      ];
    }

    const String bare = 'الحمل الأفقي (بالجساءة، 8-7-3-2-3 ص137)';
    final List<double> drawn = lefts(bare);
    expect(drawn[0] > drawn[2], isTrue,
        reason: 'without the marks the digits are drawn right to left');

    final List<double> kept = lefts(isolateClauseNumbers(bare));
    expect(kept[0] < kept[2], isTrue,
        reason: 'with the marks the digits keep the order they were written');
  });
}
