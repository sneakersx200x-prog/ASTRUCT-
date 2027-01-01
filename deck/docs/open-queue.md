# What is left, and in what order

## The order, as of the head that carries the plan fixes

1. `panelled-dictionary` then `panelled-depth-basis` (the second edits the same
   lines as the first, so the order is not a preference).
2. `latin-refs-per-reference` then `latin-refs-isolated` (the second cannot see
   the lines without the first).
3. `the-wall-config-refusal-v2`.
4. `the-dictionary-isolates-what-it-brackets` - before applying, count the keys
   that changed and require zero: the dictionary's key IS the English sentence,
   so a character changed in a key cuts tr() off from every caller and turns
   every Arabic page English.
5. `0022` (end releases) then `0023` (C08 and C09) then `0024` (the seven closed
   forms and the STILL guard) then `0025` (every load perturbed, and the STILL
   list falls from 39 to 27 because twelve of the entries had stopped being
   true). Capabilities, so full review like 0021.
6. `fb` and `w`, the last two seismic steps.
7. A full CI run, and `suite_ceiling` rebuilt in the shape 0021 prints: every
   class named, the number and the words from the same lengths. Carry both
   numbers - 272 facts and 221 movement questions - not one: a single number
   hides that there are two questions.
8. Build 67.

## Rules that came out of this run

- A number written twice is two numbers the day someone edits one of them. One
  home, and a guard that fails when a second appears.
- A golden that fails because its file is missing is not a red test, it is a
  test that never ran. Generating the five missing plan goldens found two
  user-facing faults that the missing files had been hiding.
- A summary that says zero when it is not zero is worse than a red.
- A screen that writes to the project without moving the value revision leaves
  every other screen reading a building that no longer exists. The beam tap did
  exactly that: the project had the gap, the model did not.
- Any sweep over the dictionary proves it touched values only, by counting the
  keys before and after. One number, not a review by eye.


## Next: the five missing plan goldens

`plan_armed_360`, `plan_first_screen_360`, `drag_before_360`,
`beam_tool_removed_360`, `beam_tool_restored_360`, `beam_tool_undo_360`,
`column_removed_3d_360` are referenced by four tests and none of them is in the
repo: the tests fail with "Could not be compared against non-existent file",
which is a test that never measured anything, not a stale picture.

Done: plan_first_screen_360, plan_armed_360, drag_before_360, drag_after_360
and pen_badge_and_chip_360 are generated, looked at and committed. Generating
them found two real faults, both the same shape - the page doing nothing where
it should do something:

- The hand never reached the canvas, so a drag with the hand up drew a wall.
- DONE did not put the pen down, so a user who finished a wall and dragged to
  look around got a second wall. The drag test named it: the view did not move
  and W2 appeared in the project.

Still open: beam_tool_removed/restored/undo and column_removed_3d. Those tests
fail on the tap, not on the picture - 'the span is not in the project: the tap
did not reach it' - so the beam tool has the same kind of fault the hand had,
and it needs diagnosing, not regenerating.

Then a guard that walks every golden test in the repo and fails by name when its
file is missing.

## After that: 0022, member end releases

A real capability, not a fix: static condensation (`k_kk - k_kr inv(k_rr) k_rk`,
with fixed-end forces the same way), so a released member end carries exactly
zero moment because the member cannot take one - not because something was
zeroed afterwards. A bar with I = 0 is a legitimate truss member, not a small
stiffness. The guard raises by name on a missing member or a non-boolean
release.

Why it matters: with rigid joints the node carried 11.88 kNm in a bar that
cannot take moment, and the rigid-joint model understated the crown
displacement by 24 % (-2.195 against -2.871). The error was in the displacement
and the moments, which is where it stays hidden.

It takes C19 and leaves C08 and C09 - seventeen of nineteen.


## 0. The reference-harness chain: 0019, 0020, 0021 (do this first)

Three patches from the engine's author supersede parts of what is on the head
already. `0019` is the same tolerance move this branch made in `42dbc139c`, and
it also adds the `dupes` guard - the one that asks where a tolerance's document
is - which this branch does not have. `0020` makes the counter `len(fails)` with
an internal add-up check, and `0021` generates the summary label from the same
lengths and gives every tolerance above 1e-9 a named source.

They must go in that order: `0020` edits a line that `0019` writes, so it cannot
apply alone. The work is to take `0019` over `42dbc139c` (theirs has the source
guard, ours has the q() rewrite), then 0020, then 0021, and to run
`verify --selftest` after each - 272 is the number the author measured.


Written at the end of a run, because the order is part of the work and the next
agent does not have this one's memory.

## 1. The four seismic steps that still print Arabic on an English page

The page is `lib/screens/seismic/seismic_screen.dart`; the steps are built in
`lib/engine/design/seismic/seismic_engine.dart`. Each step needs a key, an
English twin (`textEn: enf(...)`), and the Arabic entry in `lib/l10n/l10n.dart`.
The ceiling in `test/l10n/engine_language_guard_test.dart` comes down in the
same commit, by the number the guard prints.

In this order, easiest first, and each one on its own commit:

1. `t1` — the period. Two branches: the code formula, or the analysis with a
   cap of 1.2 x (B-1).
2. `sd` — the displacement. One branch plus the floor note.
3. `fb` — the base shear. One sentence, one number.
4. `w` — the weight. The simplest of the four; left for last so a short run can
   still take three of them.

Done before this note: `theta` (it switched language mid-sentence at the band),
`zone`, `spectrum`, `distribution`, `foundation_r`.

## 2. The five plan goldens, and the order that keeps them honest

`plan_armed_shot`, `plan_drag_shot`, `plan_beam_tool_shot`, `member_section_shot`
and `plan_column_tool_shot` are red. They were red before the hand-tool fix too,
so regenerating now would bake two changes into one picture and nobody could say
which was which.

The order: run the four files on `bc23121125f3` (before the hand fix), look at
what moved there, then regenerate and check that the new difference is the pen
lifted and the hand working - nothing else. A golden regenerated without knowing
what moved is a picture that stops measuring.

## 3. A test that waits for a calculation that never arrives

In `flutter_test` the isolate's answer does not come back: waiting 15 s inside
`runAsync` left the reading null. So the final state is not measurable in a
test, and what a test measures is the first second - which is what the user
sees, but it is not the same claim. Every test that measures a time, or that
assumes a calculation finished after `pump`, has to say which state it measured
in.

## 4. One number written in two files

`test/reference/refdata.py` and `test/reference/structural-cases.json` both
carry a tolerance for each quantity. Measured at 49 quantities: one disagrees -
C11 `gravity_M_col_base_closed_form`, 0.005 in `refdata.py` and 0.01 in the
JSON. Done: `q()` reads the tolerance from the case file, and verify fails if
`refdata.py` writes one of its own.

## 5. A button that promises and does nothing

`lib/shell/top_bar.dart`: the bell is `onTap: () {}` and wears a red dot. A
button that takes a press and does nothing is the fault the export button was
removed for; the dot makes it worse, because it promises something.
