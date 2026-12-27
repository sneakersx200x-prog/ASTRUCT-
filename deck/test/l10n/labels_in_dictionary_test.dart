// Every English label a screen prints through tr() has to be a key in the
// dictionary. A missing one does not come out blank: it comes out English
// inside an Arabic paragraph, where the bidi order reverses its words, so
// «Bottom, short span» printed as «span short Bottom,» on the slab screen for
// every bay of every project.
//
// The scan reads the source, not a rendered widget, because the labels reach
// tr() through a variable - `tr(l.label)` - and a literal-only scan is exactly
// how these seven slipped through.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart';

/// Every label literal a `SlabField` declares, and every row label a
/// `_BayLine` is built with, in the slab screen.
Set<String> _slabLabels() {
  final String src = File('lib/screens/slab/slab_screen.dart').readAsStringSync();
  final Set<String> out = <String>{};
  for (final RegExp m in <RegExp>[
    RegExp(r"SlabField\('[^']*',\s*'((?:[^'\\]|\\.)*)'"),
    RegExp(r"_BayLine\([^,]+, '((?:[^'\\]|\\.)*)'"),
    RegExp(r"reason: '((?:[^'\\]|\\.)*)'"),
  ]) {
    for (final RegExpMatch x in m.allMatches(src)) {
      final String label = x.group(1)!;
      if (label.isEmpty) continue;
      out.add(label);
    }
  }
  return out;
}

void main() {
  test('every slab-screen label has an Arabic key', () {
    final Set<String> labels = _slabLabels();
    expect(labels.length, greaterThan(10),
        reason: 'the scan must find the labels it is checking');
    final List<String> missing = <String>[
      for (final String l in labels)
        if (!hasArabic(l)) l,
    ];
    expect(missing, isEmpty,
        reason: 'these print in English inside an Arabic page, and the bidi '
            'order reverses their words:\n${missing.join('\n')}');
  });

  test('the seven bay labels are in the dictionary', () {
    // Named one by one, so a rename in the screen cannot pass by matching
    // nothing.
    const List<String> bay = <String>[
      'Bottom, short span',
      'Top, short span',
      'Bottom, long span',
      'Top, long span',
      'Minimum per metre',
      'Anchorage, bottom',
      'Anchorage, top',
    ];
    for (final String l in bay) {
      expect(hasArabic(l), isTrue, reason: l);
    }
  });
}
