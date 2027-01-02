# The finders the English-finder guard cannot read

`test/l10n/english_finder_on_arabic_screen_test.dart` refuses a test that matches
an English dictionary key on an Arabic screen, because that pins the defect the
test was written to catch. It reads literals, it reads a finder that goes through
`ar()`, `tr()` or `trf()` when the argument is a literal, and it resolves
`tr(NAME)` when `NAME` is a `const String` declared in the same file: a named key
is the same sentence as the literal it was declared with, and a guard that could
not see that pushed people to repeat the literal at the call site.

What is left is a finder built from a variable: `find.text(name)`,
`find.textContaining(figure)`. The guard cannot decide those from the source, so
it counts them here by name instead of waving them through. The count is the
length of the list below, and the guard reads that list: a new finder that is not
written here fails the guard, and one that leaves the tree has to leave this file
too.

Every line below was proved to exist on `462ca22a1`: the file is read from that
commit and the argument is found at that line, so none of them was introduced by
the batch that wrote this list. They are old debt, registered rather than fixed.

A line may only be added with its reason. The cap comes down with every batch
that takes one of these out of the tree, and it never goes up.

## The list

```
test/plan_editor/plan_counter_legible_test.dart:115  walls  - the loop variable over the walls the test drew
test/plan_editor/plan_counter_legible_test.dart:118  walls  - the loop variable over the walls the test drew
test/plan_editor/plan_counter_legible_test.dart:138  walls  - the loop variable over the walls the test drew
test/plan_editor/plan_counter_legible_test.dart:140  walls  - the loop variable over the walls the test drew
test/plan_editor/plan_counter_legible_test.dart:142  walls  - the loop variable over the walls the test drew
test/screens/beams_bearing_lateral_test.dart:77  translations['Lateral stability']!  - a dictionary lookup the guard does not read as one
test/screens/beams_bearing_lateral_test.dart:78  translations['Bearing at the support']!  - a dictionary lookup the guard does not read as one
test/screens/beams_bearing_lateral_test.dart:79  translations['Governing']!  - a dictionary lookup the guard does not read as one
test/screens/combined_footing_screen_test.dart:185  expected  - a value the test computes and compares
test/screens/combined_footing_screen_test.dart:301  lengthRow(before  - a helper that builds the row text from the field's before value
test/screens/combined_footing_screen_test.dart:314  lengthRow(after  - a helper that builds the row text from the field's after value
test/screens/combined_footing_screen_test.dart:317  lengthRow(before  - a helper that builds the row text from the field's before value
test/screens/durability_condition_row_test.dart:163  item  - the row item a loop hands it
test/screens/durability_condition_row_test.dart:164  item  - the row item a loop hands it
test/screens/home_launcher_test.dart:65  item.ar  - the Arabic name read from the nav item's own record
test/screens/home_launcher_test.dart:69  Nav.byId('columns'  - a nav id, not a text the dictionary holds
test/screens/inputs_shot_test.dart:127  s  - a state the test built
test/screens/member_section_shot_test.dart:131  node.id  - a member's id read from the model
test/screens/member_section_shot_test.dart:205  expected.plainName  - a member's plain name read from the model
test/screens/plan_editor_screen_test.dart:1292  expected  - a value the test computes and compares
test/screens/portal_joint_card_title_test.dart:105  expected  - a value the test computes and compares
test/screens/results_bill_test.dart:185  figure  - a figure read from the bill
test/screens/seismic_card_test.dart:136  seismicGateRegister.first.printed  - the printed text a gate in the register holds
test/screens/seismic_screen_test.dart:166  report.gates.last.clause  - the clause string the report model holds
test/screens/seismic_steps_printed_test.dart:153  st.textIn(arabic: true  - a helper that reads a printed step in Arabic
test/screens/seismic_steps_printed_test.dart:171  claims.first.textIn(arabic: true  - a helper that reads the first claim's printed text in Arabic
test/screens/slab_screen_test.dart:78  before  - a field's before value
test/screens/slab_screen_test.dart:86  after  - a field's after value
test/screens/soil_section_test.dart:46  cell  - a cell of the table the test walks
test/ui_tap_path_test.dart:152  label  - the label of the row the test taps
```

The loop variables, ids and values a test reads back from the model are a finder
over a value, not over a sentence: writing them as literals would mean copying
the value into the test and letting the two drift. The nine that hand `tr()` a
key built at run time - `tr(name)`, `tr(item)`, `tr(key)` in `test/plan_editor/`
and `plan_editor_screen_test.dart` - are the dangerous ones: `tr` falls back to
the key it was given, so a key the dictionary does not hold makes the test look
for the English word on an Arabic screen and pass. They are the drawing agent's
batch, not this list's.
