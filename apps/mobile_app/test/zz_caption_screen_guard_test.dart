// A screen's caption is about its own screen.
//
// The combined footing sheet carried a sentence about tapping a column on the
// plan - the layout screen's sentence, under a footing's numbers. A reader takes
// a sentence under a number as the explanation of that number, so a caption from
// the wrong screen is not a typo: it teaches the wrong thing about the design.
//
// The rule here is on phrases that belong to one screen and no other. A file
// that contains a phrase it does not own fails by name, and the phrase is listed
// with its owner so the message says where the words came from.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A phrase that belongs to one screen, and the file that owns it.
const Map<String, String> _owned = {
  'Tap a column for what it carries': 'layout_screen.dart',
  'The effective span is shorter by half a beam': 'layout_screen.dart',
  'the plot is taken as level': 'layout_screen.dart',
  'the two bearing pressures, from the soil report': 'combined_footing_screen.dart',
  'the largest of the four sections at d from the faces':
      'combined_footing_screen.dart',
};

void main() {
  test('a caption belongs to its own screen', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final name = f.uri.pathSegments.last;
      final s = f.readAsStringSync();
      for (final e in _owned.entries) {
        if (!s.contains(e.key)) continue;
        if (name == e.value) continue;
        // The language table holds every screen's words by design; it is the
        // one file allowed to carry them all.
        if (name == 'l10n.dart' || name == 'doc_l10n.dart') continue;
        offenders.add('$name carries "${e.key}" which belongs to ${e.value}');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'A screen is printing another screen\'s sentence. A reader takes a '
          'caption under a number as the explanation of that number. '
          '${offenders.join(' | ')}',
    );
  });
}
