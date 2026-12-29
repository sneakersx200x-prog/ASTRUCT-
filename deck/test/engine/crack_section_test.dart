// The exposure section of Table 4-11 lives on the project, not on a beam.
//
// The crack-width limit is a property of the environment: two beams in one
// building are exposed the same way, so the value is read from one field. And
// absent is absent - the engine refuses the check and the card prints the
// reason, rather than a default of the lighter section standing in for a
// choice nobody made.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

void main() {
  test('the project holds the section, and the reader returns it', () {
    final p = Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
      'cover': <String, dynamic>{kCrackSectionKey: 'second'},
    });
    expect(projectExposureSection(p), ExposureSection.second);
    expect(projectExposureSection(p)!.wMaxMm, 0.20);
  });

  test('no section in the project is null, not a default', () {
    expect(projectExposureSection(Project(name: 'فيلا ٣')), isNull);
    expect(projectExposureSection(null), isNull);
  });

  test('a value the enum does not hold is null, not the nearest one', () {
    final p = Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
      'cover': <String, dynamic>{kCrackSectionKey: 'section two'},
    });
    expect(projectExposureSection(p), isNull);
  });
}
