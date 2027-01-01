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

/// `cover/crackSection`, holding an [ExposureSection] name.
const String kCrackSectionKey = 'crackSection';

/// The building's exposure section, read from the one key the crack check uses.
///
/// جدول (4-11) p.4-68 sorts the member by how exposed its tension face is,
/// جدول (4-12) p.4-69 gives w_kmax for that section, and جدول (4-13) p.4-72
/// reads the cover off the same section. A card that needs the section asks for
/// it by this name and reads it here, so the cover and the crack width cannot
/// be read off two different classes without the page saying so.
///
/// It is **not** `cover/exposure`. That key holds the durability class of
/// tables (2-21) to (2-23) - carbonation, chlorides, sea water - and the two
/// are different classifications of the code: one sorts a member by what
/// attacks it, the other by how exposed its tension face is. Reading one across
/// to the other is a conversion with no table behind it, which is why
/// `durability_table.dart`'s own header and `crack_width.dart` both refuse it.
/// Until a printed table that makes the conversion is transcribed here, this
/// function returns null for a project that has only the durability class: the
/// card refuses and names the class, and nothing is chosen for the engineer.
ExposureSection? projectExposureClass(Project? p) => projectExposureSection(p);

/// The project's exposure section, or null when it holds none.
ExposureSection? projectExposureSection(Project? p) {
  final String? v = p?.value<String>('cover', kCrackSectionKey);
  if (v == null || v.isEmpty) return null;
  for (final ExposureSection s in ExposureSection.values) {
    if (s.name == v) return s;
  }
  return null;
}
