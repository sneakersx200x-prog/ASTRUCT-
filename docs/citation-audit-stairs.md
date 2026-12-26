# The stair's citations, checked against the code's own index

Written 2026-12-27 for the stair screen (`lib/stair_detailing.dart` and the
modules it reads). Every row below cites a clause in the app. Each citation was
checked against the indexes the repository already holds — `docs/clause-index-ch4.tsv`
and `docs/clause-index-ch6.tsv`, both read from the code's own contents list — and
against `docs/clause-readings.md` and `docs/references/ecp203-readings.md` for
whether the page itself was opened.

Nothing here is changed in the code yet: a citation is corrected by opening the
right page and reading it, not by swapping a number.

## Wrong clause, and it changes what the row stands on

| row | the app cites | what the index says that clause is | where the rule actually lives |
| --- | --- | --- | --- |
| Main steel provided, main bar spacing, hogging steel, distribution steel, minimum steel in the flight | `6-2-1-3` (items 4, 5, 7) | **6-2-1-3 = «البلاطات المصمتة المستطيلة ذات الاتجاهين»**, two-way solid slabs, p.6-7 (PDF 198). Its items print as أ، ب، ج، د — not 4, 5, 7 | **6-2-1-2-3 «التسليح»**, the reinforcement of **one-way** solid slabs, p.6-6 — recorded in `docs/clause-readings.md` |
| Shear in the flight | `4-2-3-2` on printed 4-25, and Eq [4-29] on 4-19 | **4-2-3-2 = p.4-43, «إجهادات القص الاعتبارية الناتجة عن عزوم لي»** — shear stresses from torsion | **4-2-2-1-3, p.4-19, «القيمة الاعتبارية لمقاومة الخرسانة القصوى لإجهاد القص», Table 4-4, Eq [4-29]** — the equation the row already uses |
| Crack width | `4-3-3` (printed 4-66 to 4-70), Eqs [4-83], [4-84], [4-85], tables 4-11 and 4-12 | **there is no 4-3-3 in chapter 4** — the index runs 4-3-1, 4-3-2, 4-3-2-1 … 4-3-2-7, and the cracking limit states are **4-3-2** (p.4-66 onwards) | 4-3-2-2 «استيفاء حالة حد التشخير» and its neighbours, p.4-66 to 4-73 |
| Section capacity in bending | "the quadratic of 4-1 on printed 4-4" | p.4-4 is **4-2-1-2 «القطاعات المعرضة لعزوم انحناء»**, sections under bending; 4-1 is only the chapter's general considerations at p.4-1 | 4-2-1-2, p.4-4 |

A stair flight is a **one-way** member. Four of its five steel rows are judged
against the **two-way** slab clause, and one cites a clause number that does not
exist.

## Citations that hold

| row | citation | evidence |
| --- | --- | --- |
| Landing bars anchored into their support, anchorage into the landing, anchorage in the drop | Eq 4-66, p.4-50, item ج p.4-51, table 4-7 p.4-52 | 4-2-5-1 «طول التماسك» is p.4-50 in the index, and `docs/clause-readings.md` records the ج item at p.4-51 |
| Lap splices staggered | 4-2-5-4-1 item ب, printed 4-57 and 4-58 | index: 4-2-5-4-1 = p.4-57; `docs/references/ecp203-readings.md` §4-2-5-4-1 quotes it |
| Deflection | table 4-10 and Eq [4-81], printed 4-65 | `docs/clause-readings.md` records the table's row values at ص.٤-٦٥ (PDF 145) |
| Crank fits inside the waist | printed 4-52 | p.4-52 sits inside 4-2-5-1, which runs from p.4-50 to 4-53 |
| Riser, going, risers in a flight, clear height | art. 100 of 119/2008 (secondary copy) | not the 2025 print: ARITHMETIC ONLY, and the row says why |
| Comfort relation, riser minimum, going maximum | practice | no clause claims to exist |
| Beam at the landing level | reference pp.200, 202 | practice: the 2025 print has no stair chapter |

## One row to check, not to change

The deflection row also cites «the waiver stated in 6-2-1-2-1 item 1 on printed
6-4». The index gives 6-2-1-2-1 as «السمك الأدنى» at p.6-4, and the clause that
actually exempts a member from a deflection calculation is **4-3-1-3 «نسبة البحر
الخالص إلى العمق الكلي ما لم يتم حساب الترخيم» at p.4-64**. Both may be true — a
minimum-thickness clause can repeat the waiver — but only the page says which.
