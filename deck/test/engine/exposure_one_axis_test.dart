// One axis: table 4-11's section feeds every chapter-4 rule, and the chapter-2
// environment class feeds none of them.
//
// The app carried two four-valued axes, and equal counts let the wrong one pass:
// ExposureSection (1..4, table 4-11) and ExposureClass (carbonation, chlorides,
// sea water, sulphates, tables 2-21 to 2-24). A chapter-4 rule fed by the
// chapter-2 axis answers a question the code does not ask.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;
import 'package:astruct/engine/input/project/project.dart';

void main() {
  test('the environment class does not become an exposure section', () {
    final Project p = Project(name: 't');
    // The chapter-2 choice, set on its own: sea water is an environment, not a
    // section of table 4-11, and the app does not translate one into the other.
    p.setValue('cover', 'exposure', 'seawater');
    expect(projectExposureSection(p), isNull);

    p.setValue('cover', 'crackSection', 'third');
    expect(projectExposureSection(p), ExposureSection.third);
  });

  test('no chapter-4 rule reads the chapter-2 class', () {
    // The files that carry chapter-4 rules: the cover table (4-13), the crack
    // width limit (4-12) and the beam's crack check. A name of ExposureClass in
    // any of them is the wrong axis reaching a chapter-4 answer.
    const List<String> chapter4 = <String>[
      'lib/engine/input/covers/cover_table.dart',
      'lib/engine/input/tools/crack_width.dart',
      'lib/engine/design/beam/beam_crack.dart',
    ];
    for (final String path in chapter4) {
      // Comments that say the class is not used here are the rule's own record,
      // not a use of it: the check reads code lines only.
      final String code = <String>[
        for (final String line in File(path).readAsLinesSync())
          if (!line.trimLeft().startsWith('//')) line,
      ].join('\n');
      expect(code.contains('ExposureClass'), isFalse,
          reason: '$path reads the chapter-2 class');
    }
  });
}
