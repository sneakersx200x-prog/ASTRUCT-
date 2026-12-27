# Loads: a source for every number

The chain in `apps/mobile_app/lib/loads_engine.dart` and the sheet's `Loads` tab, one row per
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
| partitions `part_dl` | 1.0 kN/m² | ECP 201 بند 3-3 ص.16: القواطع غير محددة الموقع → «وزن القواطع في المتر الطولي مضروباً في معامل يساوي (٠٫٣٣) على ألا يقل الحمل المكافئ عن ١٠٠ كجم/م² (١ كن/م²)» | **the code's floor, not the code's rule.** The rule is max(0.33·W_p, 1.0). A 10 cm block partition at ~2.9 m weighs ≈7 kN/m → 0.33·7 ≈ 2.3 kN/m². The sheet takes the minimum for every project. The exemption in the same clause (live ≥ 5 kN/m² → partitions ≤ 1.0 may be ignored) does not apply here (live = 2.0) |
| partitions located on drawings | line loads | ECP 201 بند 2-3-أ ص.15 | the app's exterior wall (`wallKnm2 = 11.024/2.96`) is this case, and is correct in kind |

## C. Live loads

| Number | Value | Source | Verdict |
|---|---|---|---|
| `ll_val` (`Inputs!C135`) | 2.0 for every floor, beam and column | جدول (4-1) ص.31–32: غرف سكنية ٢٫٠ · سلالم ومطابخ وحمامات وبلكونات سكني ٣٫٠ · إداري ومستشفيات ومدارس ٤٫٠ | **the sheet takes one number where the code differentiates.** An app balcony, kitchen, bathroom or stair drawn as a slab gets 2.0 against a code 3.0 |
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
| `sf_ratio` (`Tables!C101`) | 1.5 | a project factor; no clause read yet |
