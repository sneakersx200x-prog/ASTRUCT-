# The 201 chapter 8 readings, one row per clause

Every number the seismic module cites, with the printed page it was read on, the
PDF page in our scan and the offset measured for that page.

No page images are kept here. The print is a copyrighted book, this repository is
public, and a picture of its pages is a copy of the book. The evidence for a
reading is the clause, the page, the offset, the text as printed and the sha of
the print it was read from - the quotation is the proof, and it is the form a
reader can check against his own copy.

**Print.** `docs/references/ecp-201-2012.pdf`, 230 pages, page images with no
text layer, sha256 `865118a1b4e279848daee6a6c953b5032e8e087e853db06a2c9d78ffa14ec284`.
The header on the chapter 8 pages reads «الكود المصرى لحساب الأحمال والقوى في
الأعمال الإنشائية وأعمال المباني ٢٠١١» and «الباب الثامن».

**Clause numbers are printed as headings, not in the margin.** A page that opens a clause prints its number beside the title (8-1-2 on printed 108); a page that continues one prints nothing. So a clause seen on a continuation page is identified by its content, and the row says so.

**Two numbering systems, and both are in every row.** This book's footers print a
page number that is not the PDF page: they differ by 25 in chapter 8 and by 24 in
chapter 7. A file that says «p.120» and a file that says «PDF 145» are saying the
same thing, and each reads the other's number in its own system - which is how a
correct table was reported as eight rows wrong. So the columns are named
`page_printed` and `page_pdf` and neither is called «page»: a number without its
numbering is a number the next reader will misread.

**The offset is measured per page, not assumed.** In chapter 8 every footer read
so far gives PDF = printed + 25 (141=116, 147=122, 150=125, 162=137, 163=138,
175=150, 181=156). In chapter 7 it is + 24 (105=81). The constant changes between
the chapters, so each row carries its own page and its own offset, and a row
without a footer read is marked as not read rather than computed.

| clause | page_printed | page_pdf | offset | footer | clause read on page_printed |
| --- | --- | --- | --- | --- | --- |
| 8-1-1 | 108 | 133 | +25 | footer read | read 26 December: «٨-١-١ عام / General» on the chapter's opening page, with its one item - the seismic loads of this chapter are design loads, and are reduced by 1.40 for allowable/working stress design |
| 8-1-2 | 108 | 133 | +25 | footer read | read 26 December: «٨-١-٢ المجال والاعتبارات العامة / Scope & General Considerations» heading on the same page, opening with item 1 - the chapter's clauses apply to the design of new buildings and to modifications of existing ones |
| 8-4-1 | 116 | 141 | +25 | footer read | read 26 December: the page carries eq (8-1), V_S,30 = H_s / sum(h_i/V_i) for a layered soil, with its symbols (h_i the layer thickness, V_i its shear wave velocity, H_s the total depth, N_s the number of layers) and the rule for a rock layer at the end of the profile. **No clause heading on this page**: the number is on the page that opens the clause, so this row rests on content |
| 8-4-1-1 | 116 | 141 | +25 | footer read | read 26 December: the page carries eq (8-1), V_S,30 = H_s / sum(h_i/V_i) for a layered soil, with its symbols (h_i the layer thickness, V_i its shear wave velocity, H_s the total depth, N_s the number of layers) and the rule for a rock layer at the end of the profile. **No clause heading on this page**: the number is on the page that opens the clause, so this row rests on content |
| 8-4-1-4 | 117 | 142 | +25 | footer read | page read 25 December: items ٢-٤, a_g as a coefficient times the design ground acceleration, the map figure (8-1) and table (8-2-b) for the zone, and the maximum a_g per zone. **The clause number is not printed on that page** - this scan prints numbers as headings, so a page that continues a clause carries none - and the identification is by content, not by a number |
| 8-4-2-1-3 | 120 | 145 | +25 | footer read | read 26 December: printed 120 opens «٨-٤-٢ التمثيل الأساسي للأحمال الناتجة عن الزلازل» and «٨-٤-٢-١ عام», whose item ٣ says every structure in Egypt is designed for seismic using the spectrum of figure (8-2), Type (1) and Type (2), with the coastal strip 40 km from the Mediterranean on Type (1) - see 8-4-2-2 and table (8-2). The heading and the item numbers are printed on the page |
| 8-4-2-1-4 | 120 | 145 | +25 | footer read | read 26 December: item ٤ of 8-4-2-1 on printed 120 - structures on the Red Sea coast south of Safaga up to 40 km are designed so a_g is not less than 0.15g. The heading and the item numbers are printed on the page |
| 8-4-2-2 | 122 | 147 | +25 | footer read | **corrected 26 December from 123 to 122**: printed 122 prints «٨-٤-٢-٢ طيف التجواب الأفقي المرن / Horizontal Elastic Response Spectrum» and the four branches of it on the same page - eq (8-2) for 0 ≤ T ≤ T_B with 1 + (T/T_B)(2.5η − 1), eq (8-3) 2.5 a_g γ_I S η on the plateau, eq (8-4) with T_C/T, and eq (8-5) with T_C T_D/T² down to 4 sec. Table (8-3) of S, T_B, T_C, T_D for soils A to E and both spectrum types is on printed 123, which carries no heading of its own. The heading and the equations are printed on 122 |
| 8-4-2-5 | 125 | 150 | +25 | footer read | read 26 December: printed 125 prints «٨-٤-٢-٥ طيف التجواب التصميمي الأفقي (للتحليل الإنشائي المرن) / Horizontal Design Spectrum (for Elastic Structural Analysis)» and its four branches - eq (8-11) 0 ≤ T ≤ T_B with 2/3 + (T/T_B)(2.5/R − 2/3), eq (8-12) a_g γ_I S 2.5/R on the plateau, eq (8-13) with T_C/T and eq (8-14) with T_C T_D/T² down to 4 sec, both long-period branches floored at [0.20] a_g γ_I. Item 2 refers S, T_B, T_C and T_D to table (8-3). The row was moved from 126 to 125 earlier the same day on the strength of 126's opening item; printed 125 is now read and the heading is printed on it |
| 8-4-2-6 | 126 | 151 | +25 | footer read | read 26 December: «٨-٤-٢-٦ طريقة بديلة لحساب طيف التسارع التصميمي الأفقي (التحليل الإنشائي المرن) في حالة الزمن الدوري الأساسي T أكبر من T_B» - S_d(T) from the annex (8-ج) equations or from B-1/B-2, with the fundamental period from the dynamic analysis required to reach 90 % participating mass. Heading printed on the page |
| 8-4-2-7 | 126 | 151 | +25 | footer read | read 26 December: «٨-٤-٢-٧ طيف التسارع التصميمي الرأسي (للتحليل الإنشائي المرن) / Vertical Design Spectrum (for Elastic Structural Analysis)» - the vertical spectrum is taken equal to the horizontal one with R = 1.0, except for water tanks, which take what chapter ten says. Heading printed on the page |
| 8-4-3 | 126 | 151 | +25 | footer read | read 26 December: the lower half of printed 126 prints «٨-٤-٣ تمثيل مرادف للأحمال الناتجة عن الزلازل - سجل زمني للزلازل / Alternative Representation of the Earthquake Action - Time History Representation», «٨-٤-٣-١ عام / General» with its three items (the action represented by ground acceleration, velocity and displacement against time; a space model needs three records in the three directions; records may be available, historical or artificial per 8-4-3-2) and «٨-٤-٣-٢ السجلات الزلزالية الاصطناعية / Artificial Earthquake Records», whose item 1 requires the records to match the elastic spectrum of 8-4-2-2 and 8-4-2-3, taking γ_I per table (8-9). Headings printed on the page |
| 8-6-3-2 | 129 | 154 | +25 | footer read | read 26 December: «٨-٦-٣ الانتظام الإنشائي / Structural Regularity» and «٨-٦-٣-١ عام» open on printed 129 with table (8-6) «تأثير الانتظام الإنشائي على طريقة التحليل», and 8-6-3-2's criteria run on printed 130: a regular plan, projections not more than 5 % of the storey area, a diaphragm stiff enough not to affect the distribution of loads, L_x/L_y not more than 4.00, and e_o between the centre of mass and the centre of rigidity not more than 15 % of the dimension, in each direction. Headings printed on the pages |
| 8-6-3-3 | 130 | 155 | +25 | footer read | read 26 December: «٨-٦-٣-٣ محددات الانتظام في المسقط الرأسي / Criteria for Regularity in Elevation» opens on printed 130, item 1 being the continuity of the vertical lateral system - walls, frames and their foundations - from the foundation level to the top of the building or to the setback. Heading printed on the page |
| annex (8-ج) | 158 | 183 | +25 | footer read | read 27 December: «الملحق (٨-ج) / Annex (8-C)» — «طريقة بديلة لحساب طيف التجاوب التصميمي الأفقي (التحليل الإنشائي المرن) في حالة الزمن الدوري الأساسي T أكبر من T_B», with S_d(T) in three branches as printed: 0 ≤ T ≤ T_C gives a_g γ_I S 2.5/R; T_C ≤ T ≤ T_D gives a_g γ_I S (2.5/R)[T_C/T] ≥ [0.20] γ_I a_g; T_D ≤ T ≤ 4 sec gives a_g γ_I S (2.5/R)[T_C T_D/T²] ≥ [0.20] γ_I a_g. **The three are eq (8-12) to (8-14) of 8-4-2-5 read verbatim**, so beyond T_B the alternative and the design spectrum are one curve — what the clause changes is the period's source (8-4-2-6 p.126 asks for a dynamic analysis reaching 90 % of the participating mass), not the equation. The page after it (PDF 184) is blank: the annex is one page. |
| 8-7-1 | 134 | 159 | +25 | footer read | read 26 December: the page carries the effective stiffness of members for the analysis - I_eff = 0.70 I_g for columns and for shear walls without cracks, 0.35 I_g for cracked shear walls, 0.50 I_g for beams with slab participation, 0.25 I_g for ribbed and flat slabs, and A_eff = A_g with no reduction of the section area. **No clause heading on the page**, so this rests on content |
| 8-7-3 | 135 | 160 | +25 | footer read | read 26 December: printed 135 carries «٨-٧-٢ عزوم اللي الإضافية / Accidental Torsion» with eq (8-15), e_ai = ±0.05 L_i, and then prints «٨-٧-٣ طرق حساب تأثير أحمال الزلازل / Methods of Calculating Earthquake Effects» and «٨-٧-٣-١ عام / General»: item 1 makes the response spectrum with the elastic model and the design spectrum of 8-4-2-5 the basic method, allowing 8-4-2-6 where its conditions hold; item 2 allows the simplified spectrum (equivalent static) for structures meeting 8-7-3-2 or the multi-modal spectrum for every type per 8-7-3-3; item 3 allows a time-history analysis as an alternative per 8-7-3-4, where the events must be scaled. The heading is printed on the page, so this row no longer rests on 136 |
| 8-7-3-2-1 | 136 | 161 | +25 | footer read | read 26 December: printed 136 opens «٨-٧-٣-٢ طريقة طيف التجواب المبسطة (طريقة الحمل الاستاتيكي المكافئ) / Simplified Modal Response Spectrum Method» and «٨-٧-٣-٢-١ عام», whose item 2 requires the regularity of 8-6-3-2 and 8-6-3-3 and a fundamental period T1 not more than 4.0 T_C or 2.0 seconds. Heading printed on the page |
| 8-7-3-2-2 | 137 | 162 | +25 | footer read | read 26 December: printed 137 carries the symbols of the base-shear equation and the correction factor λ = 0.85 when T1 is not more than 2 T_C, λ = 1.0 when it is greater, for a structure of more than two storeys; item 2 gives T1 by the approximate equations or by dynamic analysis per annex (8-ب). No heading on the page |
| 8-7-3-2-3 | 137 | 162 | +25 | footer read | read 26 December: «٨-٧-٣-٢-٣ توزيع القوى الأفقية الناتجة عن الزلازل / Distribution of the Horizontal Earthquake Forces» opens on printed 137: item 1, the displacements of the principal mode in each of the two orthogonal directions; item 2, the lateral force F_i at each level. Heading printed on the page |
| 8-7-3-2-4 | 138 and 139 | 163 and 164 | +25 | footer read | yes - Eq 8-19 opens on 138, item 4 on 139 |
| 8-7-3-3 | 139 | 164 | +25 | footer read | read 26 December: printed 139 prints «٨-٧-٣-٣ طريقة طيف التجواب المركب (متعدد الأنماط) / Multi-Modal Response Spectrum Method» and «٨-٧-٣-٣-١ عام / General» with its items - 1 this method for structures that do not meet 8-7-3-2(1) or (2), 2 two orthogonal models for structures that meet the plan regularity of 8-6-3-2, 3 a space model for structures that do not meet plan regularity, 4 in a space model the seismic action is applied in all horizontal directions per the structural layout and the axes. The same page carries eq (8-20), δ = 1.0 + 0.6 [x/L_c], with x the element's distance from the building centre measured in plan perpendicular to the seismic direction and L_c the distance between the two outermost lateral-resisting elements perpendicular to it, plus items 3 and 4 that belong to 8-7-3-2-4: the torsional effect is taken with alternating signs and the same sign on all storeys, and a two-degrees-of-freedom model may take 0.60 of the additional moment of eq (8-15) and substitute 1.20 for the 0.60 of eq (8-20). Headings and numbers printed on the page |
| 8-7-3-5-1 | 143 | 168 | +25 | footer read | read 26 December: printed 143 prints «٨-٧-٣-٥ تجميع مركبات الأحمال الناتجة عن الزلازل / Combination of the Components of the Earthquake Action» and «٨-٧-٣-٥-١ المركبات الأفقية للأحمال الناتجة عن الزلازل / Horizontal Components of the Earthquake Action». Item 1 takes the two horizontal components as acting simultaneously. Item 2 computes each component separately by the modal combination of 8-7-3-3 and takes the peak of the combined effect by the square root of the sum of squares, E_T = √(E²_Fx + E²_Fy). Item 3 gives the alternative sums E_T = E_Fx + 0.30 E_Fy and E_T = 0.30 E_Fx + E_Fy. Item 4 takes each component's sign from the larger effect on the structure. Headings printed on the page |
| 8-7-3-5-2 | 145 | 170 | +25 | footer read | read 26 December: printed 145 prints «٨-٧-٣-٥-٢ المركبة الرأسية لأحمال الزلازل / Vertical Component of the Earthquake Action». Item 1 requires the vertical component of 8-4-2-3 for: every structure whose design vertical ground acceleration a_vg is greater than 0.25g, horizontal and near-horizontal elements with a span of 20.0 m or more, cantilevers with a span over 5.0 m, prestressed beams, beams carrying columns in existing buildings, and base-isolated structures. Item 2 combines the three components as E_Fx + 0.30 E_Fy + 0.30 E_Fz, 0.30 E_Fx + E_Fy + 0.30 E_Fz and 0.30 E_Fx + 0.30 E_Fy + E_Fz, excluding load-bearing brick walls, each component taking the sign of the larger effect. Item 3 allows the vertical effect to be found on a partial model with the tributary of the elements of item 1, item 4 limits it to the elements under study and those directly supporting or adjacent to them, and item 5 allows it to be neglected in a non-linear static analysis. The gate is a_vg > 0.25g, not the size of the acceleration on its own. Headings printed on the page |
| 8-7-4 | 146 | 171 | +25 | footer read | read 26 December: printed 146 prints «٨-٧-٤ تحليل الإزاحات / Displacement Analysis». Item 1 gives eq (8-25), d_s = 0.7 R d_c, with d_c the displacement at the point of the structural system from an elastic analysis using the design spectrum of 8-4-2-5 or 8-4-2-6 and R the response modification factor of table (8-1-a), and requires d_s not to be less than the elastic displacement of 8-4-2-2. Item 2 allows d_s from eqs (8-2) to (8-5) multiplied by 0.7 with an elastic analysis. Item 3 requires displacements from a multi-modal or time-history analysis to be at least 85% of those from the equivalent static method of 8-7-3-2. Item 4 takes the moments from the seismic displacements into account, and item 5 takes the same R at every stage of the calculation for a non-linear analysis. The same page opens «٨-٧-٥ العناصر غير الإنشائية» and «٨-٧-٥-١ عام». Headings printed on the page |
| 8-8-2-2 | 150 and 151 | 175 and 176 | +25 | footer read | read 26 December: «٨-٨-٢-٢ إشتراطات المقاومة / Resistance Conditions» opens on printed 150 (item 1: the relations for all structural elements including connections, per 8-7-5-1), and its items 3 to 5 run on printed 151: 0.10 ≤ θ ≤ 0.20 takes the approximate 1/(1−θ) amplification, 0.20 < θ ≤ 0.30 requires a P-Δ analysis, and θ above 0.30 is not allowed. Headings printed on the pages |
| 8-8-2-4 | 151 | 176 | +25 | footer read | **corrected 26 December**: the row said «not on 151» earlier the same day, and that was wrong - the page carries it below the θ items I had read, and I had only read the top of the page. Printed 151 prints «٨-٨-٢-٣ إشتراطات المطاولة / Ductility Conditions» and, further down, «٨-٨-٢-٤ اشتراطات الإتزان / Equilibrium Conditions»: the building's equilibrium must be verified under the load combinations named in 8-5, in particular for overturning and sliding. A claim that a clause is not on a page needs the whole page read, not the part of it above the fold. Heading printed on the page |
| 8-8-2-6 | 152 | 177 | +25 | footer read | read 26 December: printed 152 prints «٨-٨-٢-٥ مقاومة البطاطات والشكالات الأفقية / Resistance of Horizontal Diaphragms and Bracings» and «٨-٨-٢-٦ مقاومة الأساسات / Resistance of Foundations». Item 1 designs foundations to the Egyptian soil mechanics code. Item 2 designs shallow foundations structurally with an R equal to 60% of the R used in the superstructure, and not less than 1.0. Item 3 excepts isolated footings not tied with tie beams, where R is 1.0. Item 4 designs piles and their caps with R equal to 1.0. Headings printed on the page |
| 8-8-3-2 | 153 | 178 | +25 | footer read | **corrected 26 December from 154 to 153**: printed 153 prints «٨-٨-٣ حالات حدود التشغيل (SLS) / Serviceability Limit States», «٨-٨-٣-١ عام / General» and «٨-٨-٣-٢ حدود الحركة النسبية للدور / Limitations of Interstorey Drift» with item 1: where the material codes set no drift limit, d_rv = d_r·ν is limited to 0.0050 h for structures with brittle non-structural elements that are adjacent (eq 8-30), 0.0075 h for those with ductile non-structural elements (eq 8-31, on printed 154) and 0.01 h for those whose non-structural elements are fixed so they cannot interact with the frame (eq 8-32, on printed 154). ν is the displacement reduction factor for a return period below the design one, per 8-7-6, and table (8-10) on printed 154 gives it as 0.4 for importance groups I and II and 0.5 for III and IV. Headings printed on the page |

## The clause the element-action gap cites, as it is printed

Clause 8-7-3-2-3, printed page 137 (PDF 162), heading as printed:

> ٨-٧-٣-٢-٣ توزيع القوى الأفقية الناتجة عن الزلازل
> Distribution of the Horizontal Earthquake Forces

and its item 5, printed page 138 (PDF 163), as printed:

> توزع القوى الأفقیة F_i والمحددة من المعادلة (٨-١٨) أو (٨-١٧) على عناصر مقاومة
> الأحمال الأفقیة حسب جساءتها الفعلیة باعتبار أن بلاطات الأدوار متنا هية الجساءة.

«متنا هية» is printed with a space inside the word in the original. It is
transcribed as printed; the space is a typographical error of the book, not of
this record.

The same page carries the next heading, **8-7-3-2-4** «تأثير عزوم اللي
الإضافية / Accidental Torsional Effects», with M_ti = e_ai F_i as eq (8-19).
This line said 8-7-3-4 and that number is a different clause, on printed pages
140-142, which nobody has read: the heading on 138 is 8-7-3-2-4, corrected here
on 25 December against the page.

## The audit of this file, 25 December

The index owner reported eight rows with the wrong printed page and one clause
with the wrong number. Checked against the pages rather than accepted:

- **The offset holds at +25 on every page this file cites.** Nineteen footers
  were rendered and read (PDF 133, 141, 145, 148, 151, 154, 155, 159, 161, 162,
  163, 164, 168, 170, 171, 175, 176, 177, 179) and every one prints its PDF
  page minus 25: 108, 116, 120, 123, 126, 129, 130, 134, 136, 137, 138, 139,
  143, 145, 146, 150, 151, 152, 154. No row was off by one through the offset.
- **The defect is clause-to-page, not arithmetic.** Printed 120 (PDF 145) was
  rendered and read: it carries the headings «٨-٤-٢ التمثيل الأساسي للأحمال
  الناتجة عن الزلازل» and «٨-٤-٢-١ عام», so it cannot be the page 8-4-1-4 was
  read on. That row now says 117 (PDF 142), which was rendered and read: items
  ٢ to ٤ of the a_g rules.
- **One clause number was wrong** and is corrected above: the heading on printed
  138 is 8-7-3-2-4, not 8-7-3-4.
- **Every other row lost its claim.** The table now has a column that says
  whether the clause was seen on the page or only the footer was read. Twenty-two
  of the twenty-seven rows say «clause not re-read»: their page is the footer's
  and their clause is not, until each is read again.

## The wind clause

7-1-4, printed page 81 (PDF 105), offset +24, image
. The page is the start of chapter 7,
«أحمال الرياح على المباني والمنشآت», and its item 4 reads as printed:

> عند حساب أحمال الرياح على المنشآت والمباني العادية يتم حساب أحمال الرياح طبقاً
> للإسلوب الوارد بالبند (٧-٣) أما بالنسبة للمباني والمنشآت ذات الطابع الخاص مثل:
> ١- المباني والمنشآت ذات الأشكال غير المألوفة. ٢- المباني والمنشآت ذات القابلية
> للإهتزاز غير العادي تحت تأثير الرياح مثل الأسقف المعلقة والأسقف غير الجاسئة
> وغيرها.

## What this file does not claim

A row marked "verification pass" was read during the seismic verification of 24
December and the page is the one the engine cites beside the number. Those
readings are not re-transcribed here: this file records where each number was
read, and the two re-read on 24 December carry their images. A row with no image
is a reading without a photograph, which is weaker than a photograph and is
recorded as what it is.

## 8-7-3-5-2, printed 145 (PDF 170), offset +25: the vertical component, read in full

Read on the scan the user sent on 24 December, sha256
`865118a1b4e279848daee6a6c953b5032e8e087e853db06a2c9d78ffa14ec284` - the same
print this file was written from, so the page and the offset above are the ones
already in the table. The footer of PDF 170 reads ١٤٥, PDF 169 reads ١٤٤ and PDF
171 reads ١٤٦, so +25 is measured on this page and not carried over.

The heading is «٨-٧-٣-٥-٢ المركبة الرأسية لأحمال الزلازل / Vertical Component of
the Earthquake Action», and the clause is five items. Item 1, as printed:

> ١- يجب أن تؤخذ المركبة الرأسية لأحمال الزلازل المعرفة في البند (٨-٤-٣-٢) في
> حساب القوى على المنشآت في الحالات الآتية:
> - جميع المنشآت في حالة ما إذا كانت المركبة الرأسية للعجلة الأرضية التصميمية
>   (a_vg) أكبر من 0.25g.
> - العناصر الأفقية وشبه الأفقية ذات بحور (٢٠.٠) متر أو أكثر.
> - الكوابيل الأفقية وشبه الأفقية ذات البحور التي تزيد على ٥٠.٠ أمتار.
> - الكمرات سابقة الإجهاد الأفقية وشبه الأفقية.
> - الكمرات الحاملة للأعمدة (وذلك بالنسبة للمباني القائمة). أما المباني المستجدة،
>   فيجب عمل الدراسات الخاصة في حالة السماح بعمل هذا النظام الإنشائي بها.
> - المنشآت المعزولة زلزالياً (Base isolated structures).

Item 2, the three combinations:

> ٢- يتم تجميع تأثير المركبات الثلاث لأحمال الزلازل (باستثناء المنشآت المنفذة
> بنظام الحوائط الحاملة من الطوب) كما يلي:
> أ- E(Fx) + 0.30 E(Fy) + 0.30 E(Fz)
> ب- 0.30 E(Fx) + E(Fy) + 0.30 E(Fz)
> ج- 0.30 E(Fx) + 0.30 E(Fy) + E(Fz)
> مع مراعاة أنه يجب أن تؤخذ إشارة كل مركبة في الاتجاه الأكبر تأثيراً على المنشأ.

Items 3 and 4 say where the vertical effect is carried: the analysis may be a
partial model of the structure holding only the elements under study, with the
stiffness of their neighbours accounted for; and the vertical component is
taken into account only for those elements and the members that support them
directly.

Item 5, as printed:

> ٥- في حالة عمل تحليل غير إستاتيكي خطى للمنشأ non-linear static analysis فإنه
> يمكن إهمال المركبة الرأسية للأحمال الناتجة عن الزلازل.

### Three things a build can get wrong here

**The gate is `a_vg > 0.25g`, not a fraction of the horizontal `a_g`.** The
functions this module used to carry read table (8-5) as 0.45 or 0.90 of the
horizontal acceleration. That is the size of the vertical acceleration; this
item is the different question of whether it is large enough to be applied at
all. A build that multiplies by 0.45 and stops has answered the second question
with the first one's number.

**The six cases are the only places the component applies.** Five of them are
properties of the element - span of 20.0 m or more, a cantilever over 50.0 m,
prestressed beams, beams carrying columns, base-isolated structures - and one
is the acceleration gate. An element that is in none of them does not get a
vertical component, whatever the spectrum says.

**Two printed numbers are recorded as printed, not corrected.** «بحور (٢٠.٠)
متر» and «التي تزيد على ٥٠.٠ أمتار» are what the page shows. A 50 m cantilever
is a strange threshold for a load code, and if it is a typographical error of
5.0 m the page does not say so; a build that needs the cantilever case has to
ask rather than assume either reading. Item 5's Arabic («غير إستاتيكي خطى»,
non-static linear) and its English gloss (`non-linear static analysis`) do not
say the same thing either; both are on the page, and the discrepancy is the
book's.

**Ruling on that line, 24 December: the English decides.** The Arabic has the
two words in the wrong order - «إستاتيكي غير خطى» is what the sentence means, and
the printed English on the same line says it. So item 5 is read as: a non-linear
static analysis may neglect the vertical component. The inversion is recorded
here so that nobody after this reads the Arabic as printed and builds the
opposite rule.

**The two decimal numbers are recorded as printed and are not corrected.**
«(٢٠.٠) متر» and «٥٠.٠ أمتار» are what the page shows, parenthesised decimal and
all, and both are odd for a load code - a 50 m cantilever most of all. The build
carries them as printed and shows them in the row; a reviewer decides whether
the print is wrong. The engine's cantilever case carries `reviewNumber: true`
for exactly this reason: the row says «الرقم المطبوع ٥٠.٠ م — راجعه» instead of
choosing a smaller number.

### What the module has for it

Nothing. The vertical functions were removed from `seismic_engine.dart` on 24
December because nothing called them, and the page says «مش منفّذ» under the
vertical row. This reading is the caller's specification: a gate over the six
cases, and the spectrum only behind it.

## Table (8-5) and Eqs (8-6) to (8-9), printed 124 (PDF 149), offset +25: the vertical spectrum

Read on the same scan, sha256 `865118a1...`. PDF 149's footer reads ١٢٤, and the
two pages either side read ١٢٣ and ١٢٥, so +25 is measured here too.

The table, as printed:

| Spectrum | a_vg / a_g | T_B | T_C | T_D |
| --- | --- | --- | --- | --- |
| Type (1) | 0.45 | 0.05 | 0.15 | 1.0 |
| Type (2) | 0.90 | 0.05 | 0.15 | 1.0 |

and item 2 under it: «المركبة الرأسية للعجلة الأرضية التصميمية (a_vg) من طيف
التجاوب لا تعتمد على نوع التربة» - the ratio does not depend on the soil.

The four equations of the vertical elastic spectrum, as printed:

> 0 ≤ T ≤ T_B : S_ve(T) = a_vg γ_I [1 + (T/T_B)(3.0 η_v − 1)]      (8-6)
> T_B ≤ T ≤ T_C : S_ve(T) = 3.0 a_vg γ_I η_v                       (8-7)
> T_C ≤ T ≤ T_D : S_ve(T) = 3.0 a_vg γ_I η_v [T_C / T]             (8-8)
> T_D ≤ T ≤ 4 sec : S_ve(T) = 3.0 a_vg γ_I η_v [T_C T_D / T²]      (8-9)

where η_v is the vertical column of table (8-4) p.123 - 1.00 welded, 0.75
bolted or riveted, 0.70 reinforced concrete, 0.75 prestressed, 0.65 masonry
walls - and γ_I is the importance factor of table (8-9) p.149.

### Is it the horizontal shape with a factor? No.

The horizontal elastic curve of 8-4-2-4 is a plateau of **2.5** on `S a_g γ_I`
with the damping correction η, and its design version divides by R. The
vertical is a plateau of **3.0** on `a_vg γ_I η_v`, it carries **η_v** (a
different column of table 8-4, not η), it takes **a_vg = 0.45 a_g or 0.90 a_g**
from its own table, its corner periods are **0.05 / 0.15 / 1.0** against the
horizontal's 0.05-0.20 / 0.25-0.80 / 1.2-2.0, and **there is no R**: this is the
elastic spectrum the vertical component is taken from, and 8-7-3-5-2 applies it
as E(Fz) in the three combinations, not as a design spectrum to be reduced.

So the vertical is a different curve with different numbers, not the horizontal
multiplied. A build that scaled the horizontal by 0.45 would get the plateau
right by accident at T = 0 and wrong everywhere else.

### What is now in the engine

`SeismicActions.verticalAgRatio(type)` and
`SeismicActions.verticalElastic(t: , avg: , gammaI: , etaV:)`, the four
equations above, returning null past 4 s because the page prints nothing there.
Eight tests hold it to numbers worked out longhand from the equations.

## The rule the rows follow, and the count

A clause is recorded from a heading it was read under, or from content read on the
page, and never from where the page sits in the book. A table built by walking
pages and assuming which clause each page belongs to will attach a real page to
the wrong clause, look like it knows which clause it is talking about because it
has a number in the column, and go unnoticed for months. Six rows in this file
were built that way and were corrected on 26 December: 8-4-1-4, 8-4-2-5, 8-7-3,
8-7-3-2-3, 8-8-2-4 and 8-8-3-2. Two of them (8-8-2-4, 8-8-3-2) were corrected in
the same session in which the wrong page had been asserted, the first from having
read only the top of a page.

Of the 28 rows here, **22 rest on a printed heading** and **6 rest on content read
on a page** (8-4-1, 8-4-1-1, 8-4-1-4, 8-7-1, 8-7-3-2-2, 8-7-3-2-4). The six are
continuation pages, where this book prints no clause number at all. So the part of
chapter 8 that stands on a number printed beside a title is 22 rows; the part that
stands on a reader's identification of content is 6.
