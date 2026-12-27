import 'package:astruct/report/arabic_shape.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the sheet must never print: a unit broken in half, or a clause number
/// the reader has to guess at. The gate is green either way - these are the
/// eyes the gate does not have.
void main() {
  test('a unit with a superscript stays one object', () {
    final String out = shapeArabic('m² و 25 kN/m³');
    // Both halves of each unit are still next to each other, in order.
    expect(out.contains('²m'), isFalse, reason: 'm² came apart: $out');
    expect(out.contains('³25'), isFalse, reason: 'the ³ jumped onto the 25: $out');
    expect(out.contains('m²'), isTrue, reason: 'm² is not whole: $out');
    expect(out.contains('kN/m³'), isTrue, reason: 'kN/m³ is not whole: $out');
  });

  test('a clause number keeps its digits and its parentheses', () {
    final String out = shapeArabic('بند (6-1) من الكود');
    expect(out.contains('6-1'), isTrue, reason: 'the clause number changed: $out');
    // The opening parenthesis sits to the right of the closing one in the
    // visual string, which is where an RTL reader looks for it.
    expect(out.indexOf(')'), lessThan(out.indexOf('(')), reason: out);
  });

  test('a comparison sign holds on to its number', () {
    final String out = shapeArabic('≤ 25 ملم');
    final int sign = out.indexOf('≤');
    final int two = out.indexOf('2');
    expect((sign - two).abs(), 2, reason: 'the sign left its number: $out');
  });

  test('an identifier keeps its underscore', () {
    final String out = shapeArabic('t_c للحد الأدنى');
    expect(out.contains('t_c'), isTrue, reason: out);
  });
}
