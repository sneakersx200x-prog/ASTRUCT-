import 'package:astruct/report/arabic_shape.dart';
import 'package:flutter_test/flutter_test.dart';

/// The writer wraps left to right. These hold the two things that cost the
/// reader: the order of the lines, and a number cut in half.
void main() {
  double width(String line) => line.length * 10.0;

  test('the lines come out in reading order, first sentence first', () {
    final List<String> lines = wrapArabic(
      'أول جملة في الفقرة. الجملة الثانية أقصر. والثالثة تختم الكلام.',
      maxWidth: 200,
      widthOf: width,
      shape: false,
    );
    expect(lines.length, greaterThan(1));
    expect(lines.first.startsWith('أول'), isTrue, reason: lines.join(' | '));
  });

  test('a number is never broken across two lines', () {
    final List<String> lines = wrapArabic(
      'الحد الأدنى للتسليح 549 mm²/m في الاتجاه القصير من البلاطة',
      maxWidth: 120,
      widthOf: width,
      shape: false,
    );
    expect(lines.any((l) => l.contains('549 mm²/m')), isTrue,
        reason: lines.join(' | '));
    for (final l in lines) {
      expect(l.contains('549') == l.contains('mm²/m'), isTrue,
          reason: 'the number and its unit split: ${lines.join(' | ')}');
    }
  });

  test('each line is shaped on its own, not the paragraph as a whole', () {
    final List<String> lines = wrapArabic(
      'البلاطة المستمرة على ثلاث بحور تحتاج تسليحا سفليا في البحر الأوسط',
      maxWidth: 200,
      widthOf: width,
    );
    for (final l in lines) {
      expect(l.runes.any((c) => c >= 0xFE70 && c <= 0xFEFF), isTrue,
          reason: 'a line came out unshaped: $l');
    }
  });

  test('the same sentence at two widths, and neither one cuts a word', () {
    const String sentence =
        'التسليح السفلي المطلوب As+ في الاتجاه القصير 549 mm²/m لكل متر عرض';
    for (final double w in <double>[180, 420]) {
      final List<String> lines =
          wrapArabic(sentence, maxWidth: w, widthOf: width, shape: false);
      for (final String l in lines) {
        expect(sentence.contains(l), isTrue, reason: 'a line is not a slice: $l');
        expect(l.contains('549') == l.contains('mm²/m'), isTrue,
            reason: 'the number and its unit split at width $w: $l');
      }
      expect(lines.join(' ').replaceAll(' ', ''), sentence.replaceAll(' ', ''),
          reason: 'a word went missing at width $w');
    }
  });
}
