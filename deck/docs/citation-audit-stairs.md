# The stair's citations, checked against the code's own index

Written 2026-12-27 for the stair screen, now `lib/engine/design/stair/` in the
deck (`stair_detailing.dart` and the modules it reads). Every row below cites a clause in the app. Each citation was
checked against the indexes the repository already holds — `docs/clause-index-ch4.tsv`
and `docs/clause-index-ch6.tsv`, both read from the code's own contents list — and
against `docs/clause-readings.md` and `docs/references/ecp203-readings.md` for
whether the page itself was opened.

**Updated the same night:** the pages were then opened, and the five steel rows
now cite `6-2-1-2-3` — the one-way slab clause — with the items they actually
use. What the pages print, and what the engine does with each item, is recorded
in `docs/clause-readings.md` §«6-2-1-2-3».

## Fixed: the wrong clause family, and one wrong clause

| row | it cited | what the index says that clause is | what it cites now |
| --- | --- | --- | --- |
| Main steel provided, main bar spacing, hogging steel, distribution steel | `6-2-1-3` items 4, 5, 7 | **6-2-1-3 = «البلاطات المصمتة المستطيلة ذات الاتجاهين»**, two-way solid slabs, p.6-7 (PDF 198), items printed as أ، ب، ج، د | **6-2-1-2-3**, the reinforcement of **one-way** solid slabs, printed 6-6 and 6-7 (PDF 197, 198) |
| Shear in the flight | `4-2-3-2` on printed 4-25 | **4-2-3-2 = p.4-43, «إجهادات القص الاعتبارية الناتجة عن عزوم لي»** — shear from torsion | **corrected 2026-12-27**: the capacity is Eq [4-29] of **4-2-2-1-3, p.4-19**, and the concrete-alone rule for a slab is **4-2-2-2 «البلاطات والقواعد», p.4-25**, both read |
| Crack width | `4-3-3` | **there is no 4-3-3 in chapter 4** — the cracking limit states are **4-3-2**, p.4-66 onwards | **corrected 2026-12-27**: **4-3-2-2, p.4-67**, Eqs [4-83] to [4-85], with table 4-11 (4-68) and table 4-12 (4-69), all read |
| Section capacity in bending | "the quadratic of 4-1 on printed 4-4" | p.4-4 is **4-2-1-2 «القطاعات المعرضة لعزوم انحناء»**, and its first sub-clause **4-2-1-2-1** prints **Eq [4-1]** | **corrected 2026-12-27**: cites 4-2-1-2-1, Eq [4-1], p.4-4, and says the limit it compares against is the module's arithmetic on that equation |

A stair flight is a **one-way** member. Four of its steel rows were judged
against the **two-way** slab clause, one cited a clause number that does not
exist, and one cited the torsion clause for a shear check.

## Two badges that did not match their evidence

| row | was | why | is |
| --- | --- | --- | --- |
| Rise from the risers | CODE-VERIFIED | art. 100 of 119/2008, the same secondary-copy source the geometry rows refuse the badge for | ARITHMETIC ONLY |
| Deflection, lap splices staggered | METHOD | table 4-10 and item ب of 4-2-5-4-1 are read at their pages and recorded | CODE-VERIFIED |
| Main bar spacing, distribution steel, crank fits | METHOD | items 4 and 7 of 6-2-1-2-3 and the bend rule on printed 4-52 are now read | CODE-VERIFIED |

## What the engine does with each limit, and where it was wrong

| limit | the page | the engine | verdict |
| --- | --- | --- | --- |
| minimum steel, item 1 | 0.6/f_y A_c, and not less than 0.25 % mild, 0.15 % at f_cu ≤ 30, 0.18 % at ≥ 40, linear between | `max(0.6/f_y A_c, slabMinPct A_c)`, linear between 30 and 40 | matches |
| main bar spacing, item 4 | not more than 200 mm in the moment regions | capped at 200 mm | matches |
| bottom bars at supports, item 5 | not less than a third of the midspan positive steel | `bottomAtSupports = As/3`, carried to the schedule and the DXF | matches, and a check row now prints both areas (2026-12-27) |
| distribution steel, item 7 | not less than a fifth of the main steel, and not fewer than four bars a metre | a fifth, floored at five bars a metre (module, stricter, named) | matches and is stricter |
| top mesh, item 9 | above 160 mm: 20 % in each direction, floor 5 Ø8 a metre | `t > 160 ? max(0.2 As, 5 Ø8)` | matches |
| smallest main bar, item 8 | 6 mm straight, **8 mm bent** | nothing | **was missing**: a new row refuses a cranked bar under 8 mm |
| top steel over a support | item 5 is about **bottom** bars | a third of the main steel, cited to item 5 | **wrong citation**: the third is the app's choice, and the source now says so |

## One row to check, not to change

The deflection row also cites «the waiver stated in 6-2-1-2-1 item 1 on printed
6-4». The index gives 6-2-1-2-1 as «السمك الأدنى» at p.6-4, and the clause that
actually exempts a member from a deflection calculation is **4-3-1-3 «نسبة البحر
الخالص إلى العمق الكلي ما لم يتم حساب الترخيم» at p.4-64**. Both may be true — a
minimum-thickness clause can repeat the waiver — but only the page says which.

## Closed on 2026-12-27, by reading the pages

The three citations above marked «not yet corrected» were corrected after the
pages were opened, not by swapping a number:

| row | now cites | the page that was read |
| --- | --- | --- |
| Shear in the flight | 4-2-2-1-3 Eq [4-29] for the capacity; 4-2-2-2 for the concrete-alone rule; fig (4-9) for the critical section | printed 4-19, 4-25 and 4-20 (PDF 99, 105, 100) |
| Crack width | 4-3-2-2, Eqs [4-83], [4-84], [4-85]; tables 4-11 and 4-12 | printed 4-66 to 4-70 (PDF 146 to 150) |
| Section capacity in bending | 4-2-1-2-1, Eq [4-1] | printed 4-4 (PDF 84) |

Two more things changed on the strength of those pages, and neither is a number:
the shear module's figure was fig (4-6) in its header and in both language
versions of its four assumptions, and the figure printed on p.4-20 is **fig
(4-9)**; and the main steel row, which said it was not CODE because 4-2-1-2 had
not been read, is now CODE-VERIFIED, because the equation its area comes from is
read and recorded.

**The print's own defect.** p.4-70 caps f_s at «القيمة المعطاة في جدول (٤-١١)»,
and table 4-11 is the exposure classification, not a stress table. No stress cap
is applied; the sentence is carried as an open note on the crack result.
