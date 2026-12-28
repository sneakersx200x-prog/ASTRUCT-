# حالة كل عنوان بقت في docs/references/clause-state.tsv — أي صف هنا يخالفها قديم.
# The absent column: page-by-page status

Rule: no row stays in «غايب» without the page where it was looked for and not found.
Status words: **READ** = the number or the absence was read at native resolution; **GRID** = seen on a 900 px layout pass, native crop still owed; **TODO** = not looked at yet.

| number | status | page | what the page prints |
|---|---|---|---|
| `4-3-1-2-4` | READ | p.4-62 (PDF 142) | 4-3-1-2 «زيادة مقدار الترخيم مع الزمن / Long-term Deflection», Eq.[4-73], a table of time ratios (3 months 2.00%, 6 months 1.40%, 12 months 1.20%, 5 years 1.10%) and a graph. No numbered sub-clauses under it. Absent. |
| `4-3-2-3` | READ | p.4-66 (PDF 146) | Printed «٣-٢-٣-٤ أسس اختيار العوامل التي تؤثر على التحكم في التشخير» = 4-3-2-3, items أ and ١ under it. Present - move out of absent. |
| `8-3-4` | READ (heading) | p.8-3 (PDF 334) | «٤-٣-٨ القبول على أساس شهادة المنتج». Present - pending, body not read. |
| `8-4-7` | READ (heading) | p.8-6 (PDF 337) | «٨-٤-٧ أسياخ صلب التسليح وكابلات سبق الإجهاد». Present - pending. |
| `8-4-8` | READ (heading) | p.8-6 (PDF 337) | «٨-٤-٨ عدم المطابقة ورفض المواد». Present - pending. |
| `6-7-3-1` | GRID | p.6-73 (PDF 264) | «١-٣-٧-٦ تصميم الهامات الطويلة». Present - native crop owed. |
| `6-7-3-2` | GRID | p.6-73 (PDF 264) | «٢-٣-٧-٦ تصميم الهامات القصيرة». Present - native crop owed. |
| `6-6-2-4` | GRID | p.6-65 (PDF 256) | 6-6-2 «تصميم الوصولات» carries numbered points ١،٢،٣ and lettered items أ،ب،ج - no numbered sub-clauses. Likely absent; native crop owed. |
| `6-8-2-2-2-1` | GRID | p.6-83 (PDF 274) | 6-8-2-2-2 «كمرات الإطارات ذات المطلوبية المحدودة» carries lettered items أ..هـ and figure (6-30). No `-1` sub-clause. Likely absent; native crop owed. |
| `6-4-6-4` | TODO | p.6-50, p.6-51, p.6-52 (PDF 241-243) | p.6-50 prints 6-4-6-1 عام, 6-4-6-2 الطريقة التقريبية, 6-4-6-3 الطريقة الدقيقة. p.6-51 carries table (6-26) for the β factor and figures (6-25)/(6-26). p.6-52 continues 6-4-6-2 with Eqs [6-44], [6-45] and point ٣. No `-4` seen on the three pages; the clause continues. |
| `6-2-1-3-6` | TODO | p.6-7, p.6-8 (PDF 198, 199) | p.6-7 prints 6-2-1-3 with `-1 عام` (items ١،٢،٣) and `-2 السُمك الأدنى` (Eq.[6-56] t_min = a/35). p.6-8 prints `-3 طريقة مبسطة لحساب عزوم الانحناء` with Eqs [6-7-a]..[6-7-c], a table and Eq.[6-8]. `-4`, `-5`, `-6` not seen; the clause continues past p.6-8. |
| `6-2-8-6` | TODO | p.6-25 (PDF 216) | p.6-25 carries the tail of a 6-2-5-x clause: Eq.[6-19-a]/[6-19-b] and figure (6-16) «توزيع العزوم في البلاطات اللامركزية». No 6-2-8 heading. The 6-2 section runs past this page; the chapter-6 index stops listing at 6-2-5. |
| `2-3-4-4-2` | TODO | p.2-30, p.2-31 (PDF 58, 59) | Both pages carry only 2-3-4-2-x items: p.2-30 has 2-3-4-2 «اشتراطات تحسين تحمل الخرسانة مع الزمن» with its items; p.2-31 prints «١٠-٢-٤-٣-٢» = 2-3-4-2-10 and «١١-٢-٤-٣-٢» = 2-3-4-2-11. No 2-3-4-4 heading; the family continues past p.2-31. |
| `2-3-4-4-2-1` | TODO | p.2-30, p.2-31 (PDF 58, 59) | Same two pages, same result: no 2-3-4-4 heading on either. |
| `3-2-1-1-3` | **PRINTED** | p.3-3 (PDF 77) | «في العناصر المعرضة لأحمال حية بالإضافة إلى الأحمال الناشئة عن الضغوط الجانبية نتيجة للسوائل أو الأتربة يكون الحمل الأقصى U=1.40 D.L. + 1.60 (E+L.L.) Eq.[3-3]». Read ٢٨ ديسمبر ٢٠٢٦, footer «صفحة رقم: ٣-٣». Branch (ب) of 3-2-1-1 has six items, not one. Moved out of the absent column. |
| `3-2-2-6` | **printed-other** | — | not a missing clause: the print sets 6-2-2-3 with its groups reversed, so the page reads 3-2-2-6 (`ribbed_slab.dart:203`). State: `clause-state.tsv`. |
| `6-10-3` | TODO | p.6-100 (PDF 293) | p.6-100 prints «١٠-٦ تمثيل المنشآت الخرسانية باستخدام الحاسب الآلي» = 6-10, «١-١٠-٦ اعتبارات التمثيل» = 6-10-1, «١-١-١٠-٦» = 6-10-1-1 and «٢-١-١٠-٦ اعتبارات إنشائية» = 6-10-1-2. No 6-10-3 on the page; the clause continues past it. |
| `4-2-1-2-4` | CONTRADICTION | p.4-5 (PDF 85) | The register's own verified note says p.4-5 prints «4-2-1-2-4-ب» and «4-2-1-2-4-ج». The row is sitting in «غايب» anyway. Same defect as 6-8-1-3-1: a row left in the absent column after its page was read. |
| `6-16` | DECIDED | - | No provenance anywhere: no code cites it, no doc mentions it. Not a 203 clause. Moves to «رقم بلا مصدر في الكود». |

## Offset correction found on the way

PDF 291 is printed **p.6-98** (footer «٩٨-٦») and PDF 293 is printed **p.6-100**. The chapter-6 offset at its end is **+193**, not +191. The chapter-6 index row for 6-10 (page 6-100) is right; my first arithmetic from +191 was wrong, and the index was not at fault.

## Note for the remaining rows

The printed number repeats across pages. p.4-64 prints «١-٣-١-٣-٤» and «٢-٣-١-٣-٤», and p.4-66 prints «٢-٣-١-٣-٤» again under a different parent. Every remaining row has to be read with the level count taken on its own page, never from the printed shape.
