<!-- مصدر الأرقام: كل رقم في سلسلة الأحمال، من فين، وهل الكود بيقوله فعلاً. -->
# Loads: a source for every number

The chain in `deck/lib/engine/design/loads/loads_engine.dart` and the sheet's `Loads` tab, one row per
number: what it is, where it comes from, and whether the code actually says it.

Sources read, with pages:

- **ECP 203/2025**: الباب الثالث «اعتبارات عامة في تصميم القطاعات» — بند 2-1-1-3 «تحديد الأمان عند
  استعمال طريقة حالات الحدود», فقرة ب، ص.3-2 و ص.3-3 (فقرات ١ إلى ٤، المعادلات [3-1] إلى [3-5]).
- **ECP 201/2011** (decree 263/2011): الباب الثالث «الأحمال الدائمة» — بند 1-3 ص.15, بند 2-3 ص.15,
  بند 3-3 ص.16; جدول (1-3) «الأوزان الفعلية للمواد المختلفة» ص.17–23; الباب الرابع — بند 1-4 ص.30,
  جدول (4-1) ص.31–32.

## A. Loading factors

| Number | Value | Source | Verdict |
|---|---|---|---|
| `kGammaDead` (`loads_engine.dart:18`) | 1.4 | ECP 203/2025 بند 2-1-1-3-ب-1، Eq [3-1]، ص.3-2: «U=1.40 D.L + 1.60 L.L» | matches the code |
| `kGammaLive` (`:19`) | 1.6 | same clause, same equation | matches the code |
| **second combination** | **absent, and allowed to be absent** | ECP 203/2025 بند 2-1-1-3-ب-2، Eq [3-2]، ص.3-2: «في حالة ما إذا كان الحمل الحي لا يزيد على ٧٥ % من قيمة الأحمال الدائمة يمكن أخذ قيمة الأحمال القصوى U=1.50 (D.L. + L.L.)» | **an option, not a requirement.** Clause 1 says «يؤخذ الحمل الأقصى» (shall be taken); clause 2 says «يمكن أخذ» (may be taken). So a design on [3-1] alone is inside the code. Because clause 2's own condition (L ≤ 0.75 D) implies D > L, and 1.5(D+L) − (1.4D+1.6L) = 0.1(D−L), the option is always the higher of the two where it is permitted: with the sheet's numbers 13.3425 vs 12.853 (+0.4895, +3.81%); on the roof 11.85 vs 11.46 (+3.40%). `loads_engine.dart:185-186` computes [3-1] only, which is compliant. |
| larger-of rule (wind/seismic) | — | ECP 203/2025 بند 2-1-1-3-ب-4، ص.3-3: «في حالة وجود أحمال ناشئة عن ضغط الرياح W.L. أو أحمال ناشئة عن زلازل S يؤخذ الحمل الأقصى من أي المعادلتين التاليتين [3-4] [3-5]» ويشترط «ألا تقل قيمة U عن القيمة المعطاة بالمعادلة (1-3)» | the only "take the larger" instruction in the clause, and it names [3-1] as the floor. It does not reach [3-2]. The app has no wind or seismic load at all |

## B. Material weights and finishes

| Number | Value | Source | Verdict |
|---|---|---|---|
| `concreteKnm3` (`load_chain.dart:694`, `building_chain.dart:78`) | 25 kN/m³ | جدول (1-3) ص.17: «خرسانة مسلحة بركام سليسى ٢٥ (٢٥٠٠)»، ودولوميت ٢٥ (٢٥٠٠)؛ العادية ٢٢ (٢٢٠٠) | matches the code |
| mortar weight | 21 | جدول (1-3) ص.20: «مونة الأسمنت ٢١» | matches the code |
| plaster weight (`Tables!C80`) | 20 | جدول (1-3) ص.20: مونة الأسمنت ٢١ | project specification, 1 kN/m³ under the table and conservative |
| sand weight | 17 | جدول (1-3) ص.17 gives رمل ١٥; the only ١٧ is «مونة البيتومين بالرمل ١٧» ص.20 | **project specification, not a code error.** 2 kN/m³ above the table's sand row; the table is a minimum (بند 1-3 ص.15) |
| tile weight | 23 | جدول (1-3) ص.21–22: بلاط أسمنتي ٢٤، موزاييك ٢٢، جرانيت/رخام ٢٨ | **project specification, not a code error.** Not a table row; بند 1-3 ص.15 says the table is a *minimum* and a heavier actual weight must be used |
| partitions `part_dl` | 1.0 kN/m² | ECP 201 بند 3-3 ص.16: «إذا لم يتم تحديد مواقع القواطع على الرسومات تصمم البلاطات والكمرات وغيرها من عناصر الهيكل الحامل لمقاومة أحمال مكافئة منتظمة التوزيع (كن/م²) وتحسب على أنها وزن القواطع في المتر الطولي مضروباً في معامل يساوي (٠٫٣٣) على ألا يقل الحمل المكافئ عن ١٠٠ كجم/م² (١ كن/م²)» | **cited, as the code's floor.** The rule is max(0.33·W_p, 1.0); the sheet takes the 1.0 for every project. A 10 cm block partition at ~2.9 m weighs ≈7 kN/m → 0.33·7 ≈ 2.3 kN/m², so a heavier partition wants more than the sheet's number. The clause's exemption (live ≥ 5 kN/m² → partitions ≤ 1.0 may be ignored) does not apply here (live = 2.0) |
| partitions located on drawings | line loads, and for a slab carrying them W_e = 2W_p/L_e (free), 1.5W_p/L_e (continuous), W_p/e with e = t_p + 0.3L_F + h | ECP 201 بند 2-3-أ، ب، ب-١-١، ب-١-٢، ب-٢، ص.15–16 | the app's exterior wall (`wallKnm2 = 11.024/2.96`, a line load on the beam line) is this case, and is correct in kind |

## C. Live loads

| Number | Value | Source | Verdict |
|---|---|---|---|
| `ll_val` (`Inputs!C135`) | 2.0 for the residential occupancy selected today | **a selector, not a number:** `Inputs!C67` «نوع الاستخدام (الحمل الحي) / Occupancy» is a list whose current value is «سكني / Residential»; `Inputs!C68` is a manual override («حمل حي مخصص (0 = من الجدول)», 0 today); and `C135 = IF(ll_ovr>0, ll_ovr, INDEX(ll_vals, MATCH(ll_sel, ll_names, 0)))` — the sheet reads جدول (4-1) ص.31–32 through the selector. | **the sheet implements جدول (4-1).** 2.0 is the residential row it is set to, not a fixed number. Whatever lost the selector is the app's side, not the sheet's |
| `roof_ll` (`Inputs!C79`) | 2.0 | جدول (4-1) ص.31: roofs ٢٫٠ مأهول، ٠٫٦/١٫٠ غير مأهول | conservative |
| stairs (app's own field) | 3.0 default (`stair_engine.dart:65`) | جدول (4-1): سكني ٣٫٠ | correct for residential; no warning for the 4.0 cases |
| p.30 §1-4 | — | «الأحمال الواردة بالكود هي حدود دنيا… ولا يجوز تقليلها» | the table is a floor, so any of the above can be raised, none lowered |

## D. Project derivations (not code clauses)

| Number | Value | What it is |
|---|---|---|
| `ws_f`, `ws_r` | 8.895 / 7.9 | service = D + L; arithmetic, not a clause |
| `wu_f` | 12.853 | 1.4·6.895 + 1.6·2.0 = Eq [3-1] |
| `k_rf` | 0.89162 | MIN(1, MAX(wu_r/wu_s, 0.9)) — a project rule for roof reaction factors, not in ECP 201 or 203 |
| `lam_L` | 0.248969 | 1.6·L ÷ (1.4·D + 1.6·L) — the live share of the ultimate load |
| service ratio | 1.44496908375492 | `wu_f / ws_f`, a division of the two rows above. Not a constant of the design |
| `K_lim` (`Loads!C17`) | 0.223232 at fy 400 | **a formula in the sheet, not a constant:** `C17 = ad_lim*(1 - ad_lim/2)`, `C16 = k_a*cd_lim`, and `C15 = INDEX('جداول Tables'!$C$267:$C$273, MATCH(MEDIAN(240,fy,700), ...))` with interpolation. The table reads 240→0.40 · 350→0.35 · 400→0.32 · 420→0.31 · 500→0.29 · 600→0.27 · 700→0.25. | **follows fy by itself.** At fy 420 it gives 0.217248 with no edit. The app's `kKlimFor` (k_limits.dart:13) carries the same table and the same interpolation, so the two agree grade by grade. |
| `sf_ratio` (`Tables!C101`) | 1.5 | a project factor; no clause read yet |

## E. Tally

Eight numbers in the chain carry a clause and a page:

1. `kGammaDead` 1.4 — ECP 203 بند 2-1-1-3-ب-1، [3-1]، ص.3-2
2. `kGammaLive` 1.6 — same
3. concrete 25 kN/m³ — جدول (1-3) ص.17
4. mortar 21 kN/m³ — جدول (1-3) ص.20
5. partitions 1.0 kN/m² — ECP 201 بند 3-3 ص.16 (as the minimum)
6. floor live 2.0 — جدول (4-1) ص.31 (for rooms; the table asks 3.0 for kitchens, baths, balconies, stairs)
7. roof live 2.0 — جدول (4-1) ص.31 (inhabited)
8. stair live 3.0 — جدول (4-1) ص.32 (residential)

Plus one formula: `wu = 1.4 D + 1.6 L` — Eq [3-1] ص.3-2.

Six are project derivations, not code numbers: `k_rf`, `lam_L`, the service ratio, `sf_ratio`, the wall's 3.724 kN/m², and the `MAX(wu_f, wu_r)` choice of which floor governs.

Three are project specifications where the code has a different or no row: plaster 20 (code 21), sand 17 (code 15), tile 23 (code 24 or 22). None of the three is an error; بند 1-3 ص.15 makes the table a minimum and requires the heavier actual weight.

