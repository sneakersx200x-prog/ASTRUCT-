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

## 2. One number written in two files

`test/reference/refdata.py` and `test/reference/structural-cases.json` both
carry a tolerance for each quantity. Measured at 49 quantities: one disagrees -
C11 `gravity_M_col_base_closed_form`, 0.005 in `refdata.py` and 0.01 in the
JSON. The fix is not to pick a number: `refdata.py` reads the tolerance from the
JSON, and a guard fails if a tolerance is written in both files at all.

## 3. A button that promises and does nothing

`lib/shell/top_bar.dart`: the bell is `onTap: () {}` and wears a red dot. A
button that takes a press and does nothing is the fault the export button was
removed for; the dot makes it worse, because it promises something.
