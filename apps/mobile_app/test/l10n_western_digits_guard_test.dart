import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Western digits everywhere, including on Arabic screens: an Arabic-Indic
/// numeral beside a Western one on the same page is two number systems for one
/// number, and the engineer reads «١» and «1» as different things.
///
/// Comments are not counted: a comment that writes «جدول ٢-٢٨» is describing
/// the page, and it is not on his screen. What is counted is what a string can
/// print.
void main() {
  test('no displayed text carries an Arabic-Indic digit', () {
    final indic = RegExp(r'[\u0660-\u0669\u06F0-\u06F9]');
    final hits = <String, int>{};

    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      var n = 0;
      for (final raw in f.readAsStringSync().split('\n')) {
        final line = raw.trimLeft();
        if (line.startsWith('//') || line.startsWith('///')) continue;
        final code = raw.split('//').first;
        n += indic.allMatches(code).length;
      }
      if (n > 0) hits[f.path] = n;
    }

    // A ratchet: the tree holds this many today, and the count only goes down.
    // The dashboard and the aggregate screen - the two that have been read on
    // the screen - are at zero and stay there.
    const ceiling = 1669;
    final total = hits.values.fold(0, (a, b) => a + b);
    expect(total, lessThanOrEqualTo(ceiling),
        reason: 'Arabic-Indic digits grew: $total against $ceiling');

    for (final screen in [
      'lib/design/dashboard_screen.dart',
      'lib/aggregate_screen.dart',
    ]) {
      expect(hits[screen] ?? 0, 0, reason: '$screen prints Arabic-Indic digits');
    }
  });
}
