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

```
test/inputs_screen_test.dart:80  expected
test/inputs_screen_test.dart:101  a
test/inputs_screen_test.dart:104  b
test/inputs_screen_test.dart:105  a
test/screens/inputs_shot_test.dart:127  s
test/screens/member_section_shot_test.dart:122  node.id
test/screens/member_section_shot_test.dart:196  expected.plainName
test/screens/plan_editor_screen_test.dart:848  tr(key
test/screens/plan_editor_screen_test.dart:1203  expected
test/screens/results_bill_test.dart:185  figure
test/screens/seismic_card_test.dart:136  seismicGateRegister.first.printed
test/screens/seismic_screen_test.dart:148  report.gates.last.clause
test/screens/slab_screen_test.dart:60  before
test/screens/slab_screen_test.dart:64  after
test/screens/slab_screen_test.dart:65  before
test/screens/soil_section_test.dart:43  cell
test/ui_tap_path_test.dart:104  label
```

Two of these are this round's own: the section card's `node.id` and the
`expected.plainName` in the member-section shot both build a finder from a
member's name, which is a value the guard cannot read. They are registered here
rather than left to push the count, and the list is the count: the cap is this
block, so an entry that leaves the tree has to leave the file with it.
