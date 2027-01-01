# What is left, and in what order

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
