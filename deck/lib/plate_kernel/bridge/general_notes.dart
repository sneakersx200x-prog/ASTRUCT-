/// The general notes the set prints on S-01, composed once.
///
/// The measuring tool built them at its own call site and the app built none at
/// all, so the one sheet every reader opens first was missing from the pack.
/// The notes are the project's own numbers - the grades it was designed on -
/// plus the two rules that keep a printed sheet honest: the drawing is not to
/// scale, and the marks are the schedule's marks.
library;

import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../src/paper.dart' show PlateLanguage;

/// The general notes for [project], in the sheet's own language.
List<String> generalNotesFor(
  Project project, {
  PlateLanguage language = PlateLanguage.english,
}) {
  final Object? fcu = project.value<num>('slab', 'fcu');
  final Object? fy = project.value<num>('slab', 'fy');
  String say(String en) => language == PlateLanguage.arabic ? tr(en) : en;
  return <String>[
    say('All dimensions are in millimetres unless a note says otherwise.'),
    if (fcu != null) say('Concrete: fcu = $fcu MPa.'),
    if (fy != null) say('Reinforcement: fy = $fy MPa.'),
    say('Do not scale from the drawing: every dimension printed is the '
        'dimension the design used.'),
    say('Bar marks on the drawings are the marks of the general bar schedule.'),
  ];
}
