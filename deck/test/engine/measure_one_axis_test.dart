// Which axis feeds each element: the measurement behind the todo.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

void main() {
  test('one axis: section, w_kmax and table cover per element', () {
    final Project p = referenceProject();
    print('section unset: ${projectExposureSection(p)}');
    p.setValue('cover', 'crackSection', 'third');
    final ExposureSection? s = projectExposureSection(p);
    print('section set: ${s?.name} w_kmax=${s?.wMaxMm}');
    final CoverInputs c = coverInputs(ProjectInputs(project: p));
    for (final CoverField f in c.fields) {
      print('${f.key.padRight(8)} typed=${f.mm} durability=${f.durabilityMinimumMm} '
          'governs=${f.governingCoverMm}');
    }
  });
}
