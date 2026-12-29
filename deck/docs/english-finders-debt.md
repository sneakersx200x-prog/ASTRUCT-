# The finders the English-finder guard cannot read

`test/l10n/english_finder_on_arabic_screen_test.dart` refuses a test that matches
an English dictionary key on an Arabic screen, because that pins the defect the
test was written to catch. It reads literals. A finder built from a variable -
`find.text(name)`, `find.widgetWithText(Card, label)` - is one it cannot decide,
and it counts those separately instead of waving them through.

The count is the length of the list below, and the guard reads that list: a new
finder that is not written here fails the guard, and one that leaves the tree
has to leave this file too. It was 43 until the building and checks patches
added five more finders built from variables; the five are named below with
the rest.

A guard that examines a hundred and leaves forty-three outside its reach is a
guard over the hundred, not over a hundred and forty-three. The number is kept
here with its lines so it is a list of work and not a figure nobody can act on.
Each line below is one finder built from a variable inside a file that runs an
Arabic screen; the day one of them is written as a literal, the count drops and
the cap drops with it.

```
test/inputs_screen_test.dart:80
test/inputs_screen_test.dart:101
test/inputs_screen_test.dart:104
test/inputs_screen_test.dart:105
test/screens/inputs_shot_test.dart:127
test/screens/model_3d_screen_test.dart:99
test/screens/model_3d_screen_test.dart:124
test/screens/plan_editor_screen_test.dart:294
test/screens/plan_editor_screen_test.dart:363
test/screens/plan_editor_screen_test.dart:415
test/screens/plan_editor_screen_test.dart:548
test/screens/plan_editor_screen_test.dart:623
test/screens/plan_editor_screen_test.dart:701
test/screens/plan_editor_screen_test.dart:717
test/screens/plan_editor_screen_test.dart:757
test/screens/plan_editor_screen_test.dart:817
test/screens/plan_editor_screen_test.dart:904
test/screens/plan_editor_screen_test.dart:1024
test/screens/plan_editor_screen_test.dart:1064
test/screens/plan_editor_screen_test.dart:1124
test/screens/plan_editor_screen_test.dart:1129
test/screens/plan_editor_screen_test.dart:1163
test/screens/plan_editor_shot_test.dart:221
test/screens/plan_editor_shot_test.dart:265
test/screens/plan_editor_shot_test.dart:298
test/screens/plan_editor_shot_test.dart:406
test/screens/results_bill_test.dart:185
test/screens/results_bill_test.dart:260
test/screens/results_bill_test.dart:262
test/screens/results_blocker_test.dart:195
test/screens/results_blocker_test.dart:200
test/screens/results_blocker_test.dart:228
test/screens/results_blocker_test.dart:240
test/screens/seismic_card_test.dart:136
test/screens/seismic_footing_clause_test.dart:167
test/screens/seismic_screen_test.dart:143
test/screens/slab_screen_test.dart:60
test/screens/slab_screen_test.dart:64
test/screens/slab_screen_test.dart:65
test/screens/soil_section_test.dart:43
test/screens/stair_screen_test.dart:168
test/shell/boq_opens_test.dart:152
test/shell/boq_opens_test.dart:153
```

The guard prints this same list on every run, so the file and the run cannot
drift apart without the diff showing it.

## The list

test/inputs_screen_test.dart:80
test/inputs_screen_test.dart:101
test/inputs_screen_test.dart:104
test/inputs_screen_test.dart:105
test/screens/model_3d_screen_test.dart:99
test/screens/model_3d_screen_test.dart:124
test/screens/slab_screen_test.dart:60
test/screens/slab_screen_test.dart:64
test/screens/slab_screen_test.dart:65
test/screens/plan_editor_screen_test.dart:294
test/screens/plan_editor_screen_test.dart:363
test/screens/plan_editor_screen_test.dart:415
test/screens/plan_editor_screen_test.dart:548
test/screens/plan_editor_screen_test.dart:623
test/screens/plan_editor_screen_test.dart:701
test/screens/plan_editor_screen_test.dart:717
test/screens/plan_editor_screen_test.dart:757
test/screens/plan_editor_screen_test.dart:817
test/screens/plan_editor_screen_test.dart:904
test/screens/plan_editor_screen_test.dart:1024
test/screens/plan_editor_screen_test.dart:1064
test/screens/plan_editor_screen_test.dart:1124
test/screens/plan_editor_screen_test.dart:1129
test/screens/plan_editor_screen_test.dart:1163
test/screens/results_bill_test.dart:185
test/screens/results_bill_test.dart:260
test/screens/results_bill_test.dart:262
test/screens/stair_screen_test.dart:168
test/screens/plan_editor_shot_test.dart:221
test/screens/plan_editor_shot_test.dart:265
test/screens/plan_editor_shot_test.dart:298
test/screens/plan_editor_shot_test.dart:406
test/screens/seismic_card_test.dart:136
test/screens/soil_section_test.dart:43
test/screens/results_blocker_test.dart:195
test/screens/results_blocker_test.dart:200
test/screens/results_blocker_test.dart:228
test/screens/results_blocker_test.dart:240
test/screens/seismic_screen_test.dart:148
test/screens/inputs_shot_test.dart:127
test/journey_shot_test.dart:100
test/journey_shot_test.dart:106
test/journey_shot_test.dart:110
test/journey_shot_test.dart:234
test/journey_shot_test.dart:235
test/journey_shot_test.dart:236
test/shell/boq_opens_test.dart:152
test/shell/boq_opens_test.dart:153
