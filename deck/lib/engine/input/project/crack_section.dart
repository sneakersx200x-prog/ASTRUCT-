// The exposure section of Table 4-11, as the project holds it.
//
// The crack-width limit w_kmax belongs to the environment the member stands in,
// not to one beam: two beams in one building are exposed the same way. So the
// choice is one field on the project's cover module and every element reads it.
// A dropdown on each beam's screen would hold the same value in two places, and
// the two drift.
//
// It is NOT the carbonation exposure class the cover card carries
// (`cover/exposure`), and it is not read from a cover thickness: the two are
// different classifications of the code, and a conversion between them is an
// engineering decision with a reference behind it, not an inference made here.
//
// Absent is absent. No section means the engine refuses the crack check and the
// card prints the reason; nothing fills a default in.

import '../tools/crack_width.dart';
import 'project.dart';
import '../../../engine/input/project/storage_keys.dart';

/// `cover/crackSection`, holding an [ExposureSection] name.
const String kCrackSectionKey = 'crackSection';

/// The project's exposure section, or null when it holds none.
ExposureSection? projectExposureSection(Project? p) {
  final String? v = p?.get<String>(StorageKey.coverCrackSection);
  if (v == null || v.isEmpty) return null;
  for (final ExposureSection s in ExposureSection.values) {
    if (s.name == v) return s;
  }
  return null;
}
