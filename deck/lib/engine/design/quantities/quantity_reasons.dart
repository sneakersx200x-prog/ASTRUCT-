// Why a quantity has no number: one id per state, one sentence per id.
//
// The user met one state written two ways - the bill said the stair's bay was
// not marked, the quantities card said the stair had no quantity - and read
// them as two different facts. They were one fact, written twice, by two
// readers that each chose their own words.
//
// So the words stop being chosen at the reader. A part that has no number
// carries a reason ID, and the sentence is the dictionary's entry for that ID.
// A reader that wants to say something about a part says the part's sentence;
// it does not write its own.
//
// Two kinds of reason live here:
//
//   fixed    the sentence is the same everywhere and lives in the dictionary.
//   dynamic  the state has a number in it ("the opening is 3600, the stair
//            needs 4200"), so the engine supplies the finished sentence and the
//            id only names the state. A reader must still print the engine's
//            sentence, never one of its own.

/// One state a quantity can be in, and the id every reader names it by.
class QuantityReason {
  const QuantityReason(this.id, {this.text});

  /// Stable, dotted, lower case: `stair.no_cell_marked`. A reader, a test and a
  /// screen all name the same state by this string.
  final String id;

  /// The sentence, when it is the same everywhere. Null when the engine builds
  /// it from the project's own numbers, and the id names the state alone.
  final String? text;
}

/// The states this engine can report today.
///
/// A new reason is added here before it is used, so the list is the vocabulary
/// and not a description of it.
const List<QuantityReason> kQuantityReasons = <QuantityReason>[
  // Dynamic: the takeoff's own sentence names the opening and where it is.
  QuantityReason('masonry.opening_outside'),
  QuantityReason(
    'concrete.nothing_measured',
    text: 'no member of this building is measured yet, so the total is over '
        'nothing',
  ),
  QuantityReason(
    'steel.nothing_weighed',
    text: 'no member of this building is weighed yet, so the total is over '
        'nothing',
  ),
  QuantityReason(
    'footings.not_designed',
    text: 'no footing has been designed: the columns it stands on have no '
        'design yet, or the bearing pressure is not entered',
  ),
  // Dynamic: the footing design's own refusal, in its own words.
  QuantityReason('footings.refused'),
  QuantityReason(
    'blinding.not_designed',
    text: 'no footing has been designed, so there is no blinding under one',
  ),
  QuantityReason(
    'columns.not_designed',
    text: 'no column has been designed: the project has no grades, or the '
        'frame did not reach a column',
  ),
  QuantityReason(
    'slab.no_thickness',
    text: 'the slab thickness is not set',
  ),
  QuantityReason(
    'slab.no_area',
    text: 'the plan has no area yet',
  ),
  QuantityReason(
    'beams.no_line',
    text: 'the model has no beam line',
  ),
  // Dynamic: it names how many lines are unsized and which.
  QuantityReason('beams.no_section'),
  QuantityReason(
    'tie_beams.not_designed',
    text: 'no tie-beam design has run for this project',
  ),
  QuantityReason(
    'tie_beams.no_run',
    text: 'the design produced no run: no two footings face each other closely '
        'enough for a tie between them',
  ),
  QuantityReason(
    'pile_cap.not_set',
    text: 'the project has set no cap, so no concrete is counted for one',
  ),
  // Not a gap: the building has no cap to measure. The bill said "not
  // computed" on a building whose foundation is spread footings, and a reader
  // goes looking for a number that was never meant to exist.
  QuantityReason(
    'pile_cap.not_in_building',
    text: 'the foundation here is the footings on the Footings page: this '
        'building has no pile cap',
  ),
  QuantityReason('stair.no_cell_marked'),
  // Dynamic: the stair's own solver says what refused it, with the numbers.
  QuantityReason('stair.does_not_fit'),
  QuantityReason('stair.no_grades'),
  QuantityReason('stair.no_schedule'),
  // The what-if lines beside the concrete: a lever whose step could not be
  // measured says which input it waits for, in its own source sentence.
  QuantityReason('sensitivity.not_computed'),
  QuantityReason(
    'steel.family_not_designed',
    text: 'nothing of this family has been designed, so it carries no steel',
  ),
  QuantityReason(
    'steel.no_allowance',
    text: 'nothing measured, so there is no allowance to add',
  ),
  // Dynamic: the comparison line carries the engine's own sentence.
  QuantityReason('steel.gap'),
  QuantityReason(
    'formwork.footings_not_designed',
    text: 'no footing has been designed, so it has no sides to form',
  ),
  QuantityReason(
    'formwork.pile_cap_not_set',
    text: 'the project has set no cap, so no formwork is counted for one',
  ),
  // Dynamic: refused and never-run are two sentences.
  QuantityReason('formwork.tie_beams'),
  QuantityReason(
    'earthwork.no_footing',
    text: 'no footing has been designed, so nothing is excavated for one',
  ),
  QuantityReason(
    'earthwork.no_backfill',
    text: 'no footing has been designed, so there is no pit to backfill',
  ),
  QuantityReason(
    'setting_out.no_footing',
    text: 'no footing has been designed, so it has no plan area',
  ),
];


/// The reason with this id, or null when the vocabulary does not hold it.
QuantityReason? quantityReasonById(String? id) {
  if (id == null) return null;
  for (final QuantityReason r in kQuantityReasons) {
    if (r.id == id) return r;
  }
  return null;
}
