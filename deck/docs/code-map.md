# ECP 203-2025 — the pages, and every number the crack chain takes from them

The reference is the scan `ECP203-2025-compressed-6f2d5588.pdf`: 445 pages,
567 x 800 pt, **no text layer**, so `pdftotext` returns nothing and the pages
have to be read as images:

    pdftoppm -f 51 -l 51 -r 300 -png ECP203-2025-compressed-6f2d5588.pdf p51

and then the PNG is read. 300 dpi is enough for the body text; the clause
numbers on the heading lines need 600 dpi with the line cropped, because the
digits are small and the page prints them in its own direction (below).

**The printed page number is not the PDF page.** The scan numbers pages
`<chapter>-<page>`, and the offset changes at every chapter:

| printed | PDF | chapter |
| --- | --- | --- |
| ص.٢٣-٢ | 51 | الباب الثاني — مواد وخلطات الخرسانة |
| ص.٤-١ | 81 | الباب الرابع — التصميم بطريقة حالات الحدود (the chapter's opening page) |
| ص.٤-١ | 82 | the page after it, carrying figure (4-1) |

A fixed offset (`PDF = printed + 80`) is right inside chapter 4 and wrong in
chapter 2 by 52 pages. Read the footer of the page, not a rule.

## How the numbers are printed

A clause number prints with the **deepest level first and the chapter last**, in
the page's right-to-left direction. The register records the same rule for
`4-2-2-1-4`, printed «٤-١-٢-٢-٤» on p.4-21, and for `6-7-2-2-2`, printed
«٢-٢-٢-٧-٦» on p.6-70 (`tool/citations.txt`). Reading the printed string left to
right and reversing the groups gives the number the app cites.

## The values the crack chain takes from the code

| value | clause | printed | PDF | as the page prints it | status |
| --- | --- | --- | --- | --- | --- |
| `E_c = 4400 sqrt(f_cu)` N/mm² | 2-3-3-1 «معايير المرونة» | ص.٢٣-٢ | 51 | `E_c=4400√f_cu`, Eq. [2-1] | read this session; the number is settled by the chapter's contents page (below) |
| `ν = 0.20` uncracked | 2-3-3-2, same page | ص.٢٣-٢ | 51 | `υ = 0.20 لخرسانة غير مشرخة`, Eq. [2-2-a] | read this session |
| `ν = 0.00` cracked | 2-3-3-2, same page | ص.٢٣-٢ | 51 | `υ = 0.00 لخرسانة مشرخة`, Eq. [2-2-b] | read this session |
| `E_s = 200 kN/mm²` = 200000 N/mm² | figure (4-1), used by item 2 of 4-1 | ص.٤-١ | 82 | `E_s=200 kN/mm²` on the elastic branch of «المنحنى الاعتباري للإجهاد والانفعال لصلب التسليح» | read this session, 500 dpi crop of the figure |
| the steel's stress-strain relation is figure (4-1) | 4-1 item 2 | ص.٤-١ | 81 | «تؤخذ العلاقة بين الإجهاد والانفعال للصلب طبقاً للمنحنى الاعتباري (شكل ٤-١)» | read this session |
| `f_y ≤ 700` N/mm² for ribbed bars | 4-1 item 3 | ص.٤-١ | 81 | «تؤخذ قيم fy بما لا يزيد على ٧٠٠ ن/مم² للصلب ذي النتوءات…» | read this session — **a cap on the grade, not on `f_s`** (below) |
| `w_k = β s_rm ε_sm` | 4-3-2, eq [4-83] | ص.٤-٦٧ | — | — | carried from `docs/clause-readings.md`; not re-read this session |
| `s_rm = 50 + 0.25 k1 k2 φ/ρ_r` | eq [4-84] | ص.٤-٦٧ | — | — | carried |
| `ε_sm = (f_s/E_s)(1 - β1 β2 (f_sr/f_s)²)` | eq [4-85] | ص.٤-٦٧ | — | — | carried |
| `w_kmax` 0.30 / 0.20 / 0.15 / 0.10 mm | table 4-12, with table 4-11's four sections | ص.٤-٦٨، ٤-٦٩ | — | — | carried |

"Carried" means the row is another session's reading, recorded in
`docs/clause-readings.md` with its own page. Nothing in the crack chain was
changed on the strength of a carried row this session: the four values the chain
was blocked on — `E_c`, both `ν`, and `E_s` — were read on the pages above.

## The 700 N/mm² is a cap on f_y, not on f_s

Item 3 of 4-1 (printed 4-1, PDF 81) reads «تؤخذ قيم fy بما لا يزيد على ٧٠٠
ن/مم² للصلب ذي النتوءات المطابق للمواصفات القياسية المصرية (وللصلب الملحوم) ذي
النتوءات الذي لا يزيد قطره على ١٠ مم…». The subject of the sentence is `f_y`, the
grade the design uses, and the sentence goes on to the minimum strength and the
bar diameter. It is not a cap on the service steel stress of [4-85].

The stress cap the code states for `f_s` is the one on p.4-70, which points at
"the value in Table 4-11" — and Table 4-11 is the exposure classification, not a
stress table. That reference is carried in the result as an open note, and no
stress cap is applied on it.

## The Ec clause number: 2-3-3-1, settled by the chapter's contents

The two headings on printed 2-23 are hard to separate at 300 dpi. The page
carries «مقاومة التماسك مع صلب التسليح ٣-٢-٣-٢» — the bond clause, **2-3-2-3** —
and directly under it «خواص التشكل والتغير البعدي للخرسانة» with its
sub-heading «معايير المرونة». Read on its own, that section line looks like the
deformation section and prints four glyphs that read ٣-٢-٣-٢, which is what made
2-3-2-3 look like the modulus's parent.

The chapter 2 contents page settles it: printed **2-3**, **PDF 8**, which lists
every entry with its number and its page.

| as printed | number | page |
| --- | --- | --- |
| ٣-٢-٣-٢ مقاومة التماسك مع صلب التسليح | 2-3-2-3 | ص.٢٣-٢ |
| ٣-٣-٢ خواص التشكل والتغير البعدي للخرسانة | 2-3-3 | — |
| **١-٣-٣-٢ معايير المرونة** | **2-3-3-1** | **ص.٢٣-٢** |
| ٢-٣-٣-٢ نسبة التشكل العرضي للخرسانة (بواسون) | 2-3-3-2 | ص.٢٣-٢ |
| ٣-٣-٣-٢ معامل التمدد الحراري | 2-3-3-3 | ص.٢٣-٢ |
| ٤-٣-٣-٢ انكماش الجفاف | 2-3-3-4 | ص.٢٤-٢ |
| ٥-٣-٣-٢ الزحف | 2-3-3-5 | ص.٢٦-٢ |

So the modulus is **2-3-3-1 under 2-3-3**, and the ٣-٢-٣-٢ on the page belongs to
the bond clause above it, not to the deformation section. The three readings this
repository carried — 2-3-3-1 (the register), 2-3-2-3 (the section line read on
its own), 2-3-2-3-1 (what a child of that section would be) — are one number:
**2-3-3-1**, which is the register's, on p.2-23, PDF 51, Eq [2-1]. Nothing in the
code changes: `concrete_modulus.dart` already cited it.

## What this session did not read

- pp.4-67 to 4-70 (the crack equations and the exposure tables): carried, above.
- Anything in the 2020 scan (`ECP-203-2020-scan-446p-ad54b725.pdf`), which is
  the fallback edition and not the reference.
