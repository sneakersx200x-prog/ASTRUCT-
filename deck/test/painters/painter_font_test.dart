import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every word a painter draws names its font.
///
/// A `TextPainter` inside a `CustomPainter` has no theme: with no `fontFamily`
/// it is laid out in the test font, which draws every glyph as a solid box. The
/// picture then looks right in a golden to whoever generated it on a machine
/// where the fallback happened to resolve, and wrong on the reader's screen.
/// Looking at the image does not catch it - this does.
void main() {
  test('a painter that draws text names its font', () {
    final offenders = <String>[];
    for (final f in Directory('lib/painters')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final source = f.readAsStringSync();
      if (!source.contains('TextPainter')) continue;
      if (!source.contains('TextStyle(')) continue;
      // The style that carries the family, or a named constant that does.
      if (source.contains('fontFamily')) continue;
      offenders.add(f.path);
    }
    expect(offenders, isEmpty,
        reason: 'these painters draw text with no font family, so the words '
            'render as boxes: ${offenders.join(', ')}');
  });
}
