# ECP 203-2025 — what the code actually contains

Read off the table of contents, PDF pages 7-24 of the 445-page copy
(`ECP203-2025-compressed-6f2d5588.pdf`, printed page = PDF page − 80).

The copy has no text layer, so the contents cannot be searched. OCR of the
ruled contents tables returns nothing (`--psm 3` reads them as empty); reading
the pages as images works, and that is how this list was made.

## Chapters

1. المجال وأسس التصميم
2. مواد وخلطات الخرسانة — including 2-4-3-2: concrete exposed to aggressive
   media, fire, freezing and abrasion
3. اعتبارات عامة في تصميم القطاعات — 3-1 design methods, 3-1-1 limit state
   method, 3-1-1-1 ultimate, 3-1-1-2 stability, 3-1-1-3 serviceability
4. التصميم بطريقة حالات الحدود — member design: 4-2-2-4 forces on elements,
   4-2-2-4-7 deep beams, 4-2-3 ultimate bending, 4-2-4 ultimate axial,
   4-2-5 bond and anchorage, 4-3 serviceability (deflection 4-3-1, crack
   width 4-3-2)
5. الخرسانة سابقة الإجهاد
6. التحليل الإنشائي للعناصر — 6-8 reinforcement (shear walls), 6-9 precast,
   6-10 computer modelling, 6-11 strut and tie
7. التفاصيل الإنشائية — 7-1 general, 7-2 drawings, 7-3 detailing, 7-4
   detailing within one member, 7-5 splices, 7-6 prestressing cables
8. ضبط الجودة — 8-1 to 8-9, quality control and levels
9. التنفيذ — 9-1 to 9-11, including 9-5 formwork, 9-6 production, 9-7
   reinforcement, 9-8 minimum cover, 9-9 tolerances

## Appendices

1. طريقة المرونة (working stress)
2. detailing and execution requirements and quality control for prestressed
   concrete
3. symbols and terms
4. SI units and the units used with them
5. the standing committee and its sub-committees

## What is not in the code

There is **no chapter, section or appendix** for water tanks, lift shafts,
stair houses, parapets or retaining walls. The absence is a reading of the
whole contents, not a failed search.

So a member of that kind is designed on the general chapters — 4 for the
member, 7 for its detailing, 9 for its execution — with the action taken from
the loads code. Two rules follow:

* **An absent clause is an answer.** It is reported as "no clause", by name,
  and the sheet says the number is arithmetic only.
* **Citing the nearest clause is a lie.** A tank is not designed under the
  clause that governs a slab because the slab clause is the closest one to
  hand; that citation would print CODE-VERIFIED over a rule that was never
  applied.

For a tank wall the clause that does the work is 4-3-2, crack width: a wall
that holds water is governed by how wide the cracks are allowed to be, not by
a clause that names tanks.

**The tank in one line:** no clause of its own; its action comes from the loads
code through 1-2-3-1, and its design is governed by 4-3-2 (crack width) over
chapter 4's member rules. Searching for a clause that names a tank is the
search that ends in citing the nearest one.

## Page numbers: a table, not an offset

The printed page is `page-chapter` ("23-2" is chapter 2, page 23), and the PDF
offset changes at every chapter — so a single "+80" is wrong the moment it is
used on another chapter. PDF page 103 is printed 23-**4**, not 23-2.

What is checked so far:

| printed | PDF page | what it is |
| --- | --- | --- |
| 23-2 | 51 | 2-3-3-1 modulus of elasticity, 2-3-3-2 Poisson, 2-3-3-3 thermal |
| 24-2 | 52 | 2-3-3-4 drying shrinkage |
| 26-2 | 55 | 2-3-3-5 creep |
| 16-2 | 44 | 2-5-5-2 minimum mechanical properties of reinforcement, table 2-7 |
| 4-4 | 84 | chapter 4, Eq [4-1] |
| 23-4 | 103 | chapter 4 minimum reinforcement, Eq [4-40], [4-41] |

## The modulus of elasticity, read

**2-3-3-1, printed page 23-2 (PDF 51), Eq [2-1]:**

    E_c = 4400 √f_cu      N/mm², with f_cu the characteristic cube strength

and 2-3-3-2, same page: **ν = 0.20 uncracked** (Eq [2-2-a]), **ν = 0.00
cracked** (Eq [2-2-b]).

The steel's modulus is defined at **2-5-5-2, printed page 16-2 (PDF 44)**:
"معاير المرونة: هو ميل العلاقة الخطية بين الإجهاد والانفعال في منطقة المرونة". That
page gives the definition and table 2-7's minimum properties, and **it does not
print the number** — the value sits with table 2-8, which is the next page and
is not read yet. E_s is therefore still not a source the code has given us, and
the crack-width chain stops there until it is.

**Table 2-8, printed 17-2 (PDF 45), read: it is not there either.** It lists the
grades and their minimum yield and elongation (B400C-R 400, B500C-R 500,
B600C-R 600, B700C-R 700; B350DWR 350 through B700D-R 700), and table 2-9 gives
bar bend diameters. Neither prints a modulus. So chapter 2 defines the steel's
modulus and never gives its number: the value belongs to a chapter that uses
it, and the next place to look is chapter 4's design assumptions or chapter 6's
analysis, not the materials chapter.

This is the number the crack-width row has been refusing for: 4-3-2 needs the
steel stress in the cracked section, that needs E_c, and E_c had no source.
For f_cu = 25, E_c = 4400 × 5 = **22000 N/mm²**. Nothing here is a default -
the clause gives one formula and the sheet carries the f_cu it was applied at.

## Two rules the code's own layout teaches

* **A clause that defines a thing does not necessarily print its value.** 2-5-5-2
  defines the steel's modulus and prints table 2-7's minimum properties; the
  number is not there, and it is not in table 2-8 either. The definition and the
  value live in different places, so a search that stops at the definition comes
  back saying "no value" about a code that has one.
* **A page number is a reading, not a calculation.** The printed page is
  `page-chapter`, the PDF offset moves at every chapter, and a flat offset sends
  you to a different chapter's page with the right-looking number on it. Open the
  page and check its footer before citing anything on it.

* **Search a code from its contents, not its pages.** The contents of chapter 2
  lists "معاير المرونة" — and the page it points at (5-2, PDF 33) is the
  aggregate tables, because the entry is one item in a list of properties a
  steel must satisfy, not a section about the modulus. The contents gets you to
  the right neighbourhood in one line; the page still has to be opened to see
  what the line meant.
