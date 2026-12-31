// A model key in the page's words.
//
// The gap is the answer, and a key an engineer has to look up is not an answer:
// each one is the field's own name on the sheet that writes it. `slabThicknessM`
// on the beams card was the key itself, printed because the card translated the
// list with `tr`, and `tr` falls back to its argument when the dictionary has no
// entry for a key.
//
// It lives here, not on one screen, because five screens print the same gap
// list: the verification page, the beams card, the project data page, the
// footings page, the columns page and the projects list. A map that each of them
// keeps its own copy of is a map four of them will not have.
import '../l10n/l10n.dart';

String gapName(String key) => tr(switch (key) {
  'floors' => 'the number of storeys',
  'storeyHeights' => 'the storey heights',
  'columnSideM' => 'the column side',
  'beamWidthM' => 'the beam width',
  'slabThicknessM' => 'the slab thickness',
  'xSpans' => 'the spans in X',
  'ySpans' => 'the spans in Y',
  'project' => 'a project',
  // The grades are a gap of the design block, not of the geometry: a project
  // whose grid is entered and whose f_cu is not designs nothing, and the
  // beams page that reads this list printed no lines and no reason.
  'f_cu' => 'the concrete grade f_cu',
  'f_y' => 'the steel grade f_y',
  // No default of `key`: a key with no words here is a key nobody has written
  // words for yet, and `rawKeyGuard` fails on it rather than letting an
  // identifier reach the screen.
  _ => key,
});
