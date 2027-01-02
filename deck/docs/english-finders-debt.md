# The finders the English-finder guard cannot read

`test/l10n/english_finder_on_arabic_screen_test.dart` refuses a test that matches
an English dictionary key on an Arabic screen, because that pins the defect the
test was written to catch. It reads literals, and it reads a finder that goes
through `ar()`, `tr()` or `trf()`: the argument there is a dictionary key, so the
guard checks it against the map, and a key that is missing - one the dictionary
falls back to English for - is an offence.

What is left is a finder built from a variable: `find.text(name)`,
`find.textContaining(figure)`. The guard cannot decide those from the source, so
it counts them here by name instead of waving them through. The count is the
length of the list below, and the guard reads that list: a new finder that is not
written here fails the guard, and one that leaves the tree has to leave this file
too.

The list was 58 when the guard only read literals. Reading the wrapped finders
took 42 out of it - they were dictionary lookups, correct on an Arabic page - and
one negative assertion stayed allowed. Fifteen are left, every one of them a
variable holding a number, a clause id or a label built elsewhere; each line
below carries the argument as written, so the list is names and not a figure.

## The list

Every line is a finder the guard cannot decide, with what the variable holds and
why the source cannot answer it. The list is the count: the guard reads this
block, so the cap is the length of this block and nothing else.

A line may only be added with its reason. The cap comes down with every batch
that takes one of these out of the tree, and it never goes up: a batch that adds
a finder instead of writing it as a literal or through the dictionary is
refused, not registered.

```
test/plan_editor/plan_counter_legible_test.dart:115  walls  - the loop variable over the walls the test drew
test/plan_editor/plan_counter_legible_test.dart:118  walls  - the loop variable over the walls the test drew
test/plan_editor/plan_counter_legible_test.dart:138  walls  - the loop variable over the walls the test drew
test/plan_editor/plan_counter_legible_test.dart:140  walls  - the loop variable over the walls the test drew
test/plan_editor/plan_counter_legible_test.dart:142  walls  - the loop variable over the walls the test drew
test/plan_editor/plan_item_against_wall_test.dart:80  tr(name  - the name a loop over the library items hands it
test/plan_editor/plan_item_against_wall_test.dart:103  tr(item  - the item a loop over the library items hands it
test/plan_editor/plan_library_place_test.dart:81  tr(item  - the item a loop over the library items hands it
test/plan_editor/plan_measure_drag_test.dart:81  tr(item  - the item a loop over the library items hands it
test/plan_editor/plan_measure_drag_test.dart:104  tr(name  - the name a loop over the library items hands it
test/plan_editor/plan_measure_erase_test.dart:96  tr(name  - the name a loop over the library items hands it
test/plan_editor/plan_measure_free_test.dart:80  tr(name  - the name a loop over the library items hands it
test/plan_editor/plan_measure_saved_test.dart:80  tr(name  - the name a loop over the library items hands it
test/screens/combined_footing_screen_test.dart:185  expected  - a value the test computes and compares
test/screens/combined_footing_screen_test.dart:301  lengthRow(before  - a helper that builds the row text from the field's before value
test/screens/combined_footing_screen_test.dart:314  lengthRow(after  - a helper that builds the row text from the field's after value
test/screens/combined_footing_screen_test.dart:317  lengthRow(before  - a helper that builds the row text from the field's before value
test/screens/durability_condition_row_test.dart:153  item  - the row item a loop hands it
test/screens/durability_condition_row_test.dart:154  item  - the row item a loop hands it
test/screens/home_launcher_test.dart:65  item.ar  - the Arabic name read from the nav item's own record
test/screens/home_launcher_test.dart:69  Nav.byId('columns'  - a nav id, not a text the dictionary holds
test/screens/inputs_shot_test.dart:127  s  - a state the test built
test/screens/member_section_shot_test.dart:131  node.id  - a member's id read from the model
test/screens/member_section_shot_test.dart:205  expected.plainName  - a member's plain name read from the model
test/screens/plan_editor_screen_test.dart:916  tr(key  - a loop over dictionary keys
test/screens/plan_editor_screen_test.dart:1290  expected  - a value the test computes and compares
test/screens/portal_joint_card_title_test.dart:105  expected  - a value the test computes and compares
test/screens/results_bill_test.dart:185  figure  - a figure read from the bill
test/screens/seismic_card_test.dart:136  seismicGateRegister.first.printed  - the printed text a gate in the register holds
test/screens/seismic_screen_test.dart:166  report.gates.last.clause  - the clause string the report model holds
test/screens/seismic_steps_printed_test.dart:154  st.textIn(arabic: true  - a helper that reads a printed step in Arabic
test/screens/seismic_steps_printed_test.dart:172  claims.first.textIn(arabic: true  - a helper that reads the first claim's printed text in Arabic
test/screens/slab_screen_test.dart:78  before  - a field's before value
test/screens/slab_screen_test.dart:86  after  - a field's after value
test/screens/soil_section_test.dart:46  cell  - a cell of the table the test walks
test/ui_tap_path_test.dart:152  label  - the label of the row the test taps
```

Ten left this list this round by becoming what they already meant: the two plan
sentences (`tr(kNoRows)`, `tr(kPenDown)`) and the beam card's three
`translations[...]` lookups are dictionary keys, so they are written as
`tr('...')` and the guard decides them; the durability row's label is a literal
and is written as one. They were debt the guard could not read, not debt that
had to stay.

The rest are loop variables, ids and values a test reads back from the model. A
finder built from one of those is a finder over a value, not over a sentence,
and writing it as a literal would mean copying the value into the test and
letting the two drift.
