# What `deck/crack-width` adds that `deck-main` does not have

Written to be ported **one feature at a time, onto `deck-main`**, not merged as a
branch. Every row is a thing that exists on `deck/crack-width` (tip `c65da6f3`)
and does not exist on `deck-main` (`6c01533c`), with the test that would go red
if the port dropped it.

**Most of these rows are replacements, not additions.** This branch's revision
of the flat slab is the **newer** one, not an extra layer on top of `deck-main`:
`flat_slab.dart` is 1,420 lines against their 1,367, its `FlatSlabInput` carries
all 31 of their fields plus `steelClass`, and the lines that exist only on
`deck-main` are the **older** form of lines this branch replaced - the
pre-unification minimum steel (`rhoSFor(fy, fcu) * 1000 * thicknessMm`,
`0.0015 * 1000 * thicknessMm`, `0.6 * 1000 * thicknessMm / fy`) and the old
dictionary import. So the port is "this revision takes their place", and the
test is that the numbers on the page do not move.

The author column is the git author of the file on this branch, and it is
`agent`/`Instinct Agent`/`integrator` for most of them: the branch is a shared
lineage, not one person's. Rows marked **not mine** are other agents' work that
came onto this branch and is not on `deck-main` - they need an owner before
they are ported.

## Port first: the two that collide

| # | feature | file | what it does | test that guards it |
| --- | --- | --- | --- | --- |
| 1 | slab minimum steel, one function | `lib/engine/input/tools/k_limits.dart` (`SlabSteelClass`, `slabSteelClassForFy`, `minimumSlabSteelPerMeterMm2`) | cl. 6-2-1-2-3: `0.6·Ac/f_y`, 0.25 % mild, 0.15 %/0.18 % deformed, straight line between; a grade the clause does not sort is refused, not given the smaller floor | `test/engine/slab_min_steel_test.dart` |
| 2 | the steel class is the engineer's | `lib/engine/design/slab/flat_slab.dart` (`FlatSlabInput.steelClass`), `lib/screens/flat_slab_screen.dart` (dropdown, derived default, REVIEW when the grade has no class) | the floor depends on a class, and the class is a field, not a guess: null is "the engineer has not chosen", and the row says the class is the grade's, not his | `test/engine/slab_min_steel_test.dart`, `test/screens/flat_slab_screen_test.dart` |

**These two are the collision.** `deck-main` already has its own minimum-steel
rule: `slabMinSteelRatio({fcu, fy})` in `lib/engine/design/slab/slab_two_way.dart:656`,
with `test/engine/slab_min_steel_ratio_test.dart` and
`test/engine/min_steel_agreement_test.dart` behind it. It reads the same rule and
cites it as **6-2-1-2-6**; this branch cites **6-2-1-2-3**.

**Resolved against the printed page: this branch is right.** Page 6-6 of ECP
203/2025 (footer «صفحة رقم ٦-٦») carries the heading printed «٣-٢-١-٢-٦ التسليح»
- and this edition prints its clause numbers reversed, the same way «٣-٦» on the
thickness table means 6-3 - so the address is **6-2-1-2-3**, item ١, on the page:

> يجب ألا تقل نسبة التسليح في الاتجاه الرئيسي عن 0.6/f_y من مساحة القطاع
> الخرساني الفعلي (A_c) ولا يقل عن التالي: … في حالة إستخدام الصلب الطري
> العادي لا تقل نسبة التسليح عن 0.25% … وفي حالة الصلب ذو النتوءات عالي
> المقاومة: 0.15% في حالة f_cu ≤ 30 N/mm² و0.18% في حالة f_cu ≥ 40 N/mm²

and page 6-7 continues it: «تؤخذ النسبة من العلاقة الخطية … في حالة
30 < f_cu < 40 N/mm²» - the straight line this branch interpolates. There is one
rule on these pages, not two: the neighbouring sub-clauses are two-way slabs and
minimum thickness, different subjects.

So: port this branch's one function, delete `slabMinSteelRatio`, and fix the
address where it is cited.

## The rest, no collision

| # | feature | file | what it does | test that guards it |
| --- | --- | --- | --- | --- |
| 3 | the rib and the topping are checks | `lib/engine/design/slab/ribbed_slab.dart` (`ribbedSteelChecks`) | the rib steel and the topping mesh stop being fields nobody reads: two `Check` rows, each with its clause | `test/engine/ribbed_steel_checks_test.dart` |
| 4 | a row that is not computed carries no numbers | `lib/engine/design/slab/flat_slab.dart`, `lib/screens/flat_slab_screen.dart` | "not computed" and "failed" are different states with different causes, and a not-computed row prints no demand and no capacity | `test/engine/flat_slab_test.dart`, `test/screens/flat_slab_screen_test.dart` |
| 5 | the flat slab's two sheets | `lib/report/flat_slab_report.dart`, `lib/report/report_build.dart` (`ReportBuild.flatSlabSheet`) | the flat slab builds its own sheet (`NOT FOR ISSUE`, the drawing fills its box, the column passes through the slab) instead of borrowing the solid slab's | `test/report/flat_slab_report_pdf_test.dart` |
| 6 | the flat slab's DXF | `lib/dxf/flat_slab_dxf.dart` | 1:1, the two groups of top steel on their own layers, and the sentence that says the length is not the clause's | `test/dxf/flat_slab_dxf_test.dart`, `test/dxf/dxf_units_test.dart` |
| 7 | the flat slab's thickness table | `lib/engine/design/slab/flat_slab.dart` (`flatSlabThicknessDivisor`) | the divisor the table prints, and the refusal when the page has no row for the case | `test/engine/flat_slab_thickness_table_test.dart` |
| 8 | the pile cap's crack row, through the shared module | `lib/engine/design/foundation/pile_cap_engine.dart` | the cap stops carrying its own copy of the crack width: four copies removed, the bisection inverse, `exposureWmaxMm` nullable, the row in its three states | `test/pile_cap_parity_test.dart` |
| 9 | the pile cap page | `lib/screens/pile_cap_screen.dart` | inputs, the checks, the crack row; the verdict is the engine's, not the screen's | `test/screens/pile_cap_screen_shot_test.dart`, `test/pile_cap_parity_test.dart` |
| 10 | an empty page says what it waits for | `lib/data/module_status.dart`, `lib/screens/placeholder_screen.dart` | one sentence per empty module: what is in the repo, what is missing, and the repo paths the sentence rests on | `test/screens/module_status_test.dart` |

## Not mine - needs an owner before porting

| # | feature | file | note |
| --- | --- | --- | --- |
| 11 | the dashboard's cards | `lib/screens/dashboard/{checks,donut,elevation,indicators,plan}_card.dart`, `lib/data/mock_data.dart` | in this branch's lineage, not on `deck-main`; author `agent`/`Instinct Agent`. `deck-main` keeps its dashboard in one file, so this is a different shape, not a later revision |
| 12 | the Arabic guard | `test/l10n/arabic_text_guard_test.dart`, `test/l10n/arabic_baseline.txt` | guards Arabic typed outside the dictionary; `deck-main` moved the dictionary, so the baseline must be rebuilt there, not copied |

## What the port must end with

1. `git grep -c 'engine/input/text/l10n'` = **0**.
2. `git ls-tree -r --name-only HEAD | grep 'l10n\.dart$'` = exactly
   `deck/lib/l10n/l10n.dart` and `deck/lib/report/doc_l10n.dart`.
3. One minimum-steel function in the tree, not two.
4. `deck/tool/check.sh` green **on `deck-main`**, not on a branch.
