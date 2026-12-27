import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/painters/text_direction.dart';

/// The direction a painter lays a run of text out in.
///
/// Every painter used to force left to right, which is right for `Ø16 @ 200`
/// and wrong for a word in Arabic: the glyphs of a shaped word were placed left
/// to right, so the word printed backwards. The direction belongs to the text.
void main() {
  test('an Arabic run is laid out right to left', () {
    expect(directionOf('الغطاء 25'), TextDirection.rtl);
    expect(directionOf('حديد علوي'), TextDirection.rtl);
  });

  test('a Latin run is laid out left to right', () {
    expect(directionOf('Ø16 @ 200 c/c'), TextDirection.ltr);
    expect(directionOf('300 x 600'), TextDirection.ltr);
    // Numbers and symbols carry no direction of their own: a run of them is
    // left to right, which is what a dimension needs.
    expect(directionOf('25'), TextDirection.ltr);
  });

  test('the first strong character decides, as it does for a paragraph', () {
    // A digit is not a strong character: `300 مم` is Arabic, and lays out
    // right to left with the number keeping its own order inside the run.
    expect(directionOf('300 مم'), TextDirection.rtl);
    expect(directionOf('mm 300'), TextDirection.ltr);
  });
}
