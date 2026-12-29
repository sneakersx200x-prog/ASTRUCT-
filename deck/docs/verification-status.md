# Verification status

One row per engine. The columns are the ones §10 of the verification pattern
asks for, and a row that is missing is an engine nobody has checked.

| engine | cases | level | external reference | REVIEW | last verified |
| --- | --- | --- | --- | --- | --- |
| `lib/engine/section` | 10 in `test/engine/section/cases.json` + 21 named tests of the specification's §10 + 15 contract tests | 2 (closed form) and 1 (identity) | no - a section is geometry, and the specification's §6 table is a closed-form derivation, not a code clause | none: no code value is used anywhere in the engine | 2026-12-28, `flutter test test/engine/section`, 115 tests, 0 failed; `flutter analyze` clean |

## What the section row does not cover

- **`zyMm3`, the plastic modulus about the vertical axis.** It is computed by the
  same bisection as `zxMm3`, and it is exercised by the cases that read it, but
  the specification's §6 table prints no closed-form value for it, so it is
  computed and not verified against a number. Saying "verified" about it would
  be a claim with nothing behind it.
- **The reinforced-concrete files** (`rc_section.dart`, `moment_curvature.dart`)
  in the same directory. They have their own tests, against the closed forms of
  the cracked section and the ultimate moment, but they are not part of this
  table's case file: their coefficients are supplied by the code layer, and a
  case for them needs the clause and the page that produce those coefficients.
  Until then they are **partly verified**.

## The checks the results screen prints

`test/engine/checks_for_model_test.dart` prints `CHECKS total` for the reference
building. On `ac7c482f0` it read **48** (36 computed, 12 not computed); with the
slab 6-2-1-2-3 bundle on `2279f6838` — item 9, the top mesh as a check; item 5,
the bottom steel at the supports; item 3, the curtailment permitted by three
conditions — it reads **78** (66 computed, the same 12 not computed). The thirty
new checks are the six slabs that joined the list: `elements` went from 12 to 18.
