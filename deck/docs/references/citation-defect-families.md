# Citation defect families

Families of citation errors found while reading the printed ECP 203/2025. Each
family is a shape you can test mechanically, with the evidence that established it.

## 1. A citation deeper than anything the chapter prints

The printed number is group-reversed and its depth is fixed by the chapter, not by
the clause. Chapter 2's deepest printed number is **five groups** («١-٢-٤-٣-٢» on
p.2-29, which is clause 2-3-4-2-1). No page of chapter 2 prints a six-group number.

So a citation with more groups than its chapter's deepest printed number is
suspicious by default: it is longer than anything the book prints, and a number
the book does not print is not a clause.

Worked example: `tool/citations.txt` lines 647-650 and 835 cite
`2-4-4-3-2-1`, `2-4-4-3-2-2`, `2-4-4-3-2-4`, `2-4-4-3-2-5`. Six groups. Reversed,
`2-4-4-3-2-1` reads «١-٢-٣-٤-٤-٢» and no page read so far carries it. These came
from workbook cell references (`المدخلات Inputs!A1878` etc.), not from the print.
Flagged, not changed.

The test is per chapter, because the depth differs: a five-group number is normal
in chapter 2 and deeper numbers exist in chapter 6.

## 2. The number is a page, not a clause

Numbers shaped like a clause that are really a page number (`6-46`, `6-67`),
an equation (`6-40`), a table (`6-15`), a figure, or a letter. 529 of 751 numbers
found in `lib/` are not clauses. `tool/citecheck.py` reports these as
`a page, not a clause` with the printed item that sits on that page.

## 3. The contents list is shallower than the page

A contents-list index does not split lettered sub-clauses and can drop a whole
branch. Chapter 2's contents list omits `2-3-2` entirely, and prints the
`2-3-4` block one level shallower than the page does. An absence in the contents
list is evidence of nothing; the page is the source.

## 4. The contents list moves the title, not just the page

A contents list can carry the right-looking number with the wrong title, or the
right title on the wrong page, because it is typeset once and the body is not.

Chapter 2, from page reads: the contents list puts `2-2-5` (صلب التسليح) on p.2-10
and `2-2-5-7` as «لحام الأسياخ». The page prints `2-2-5` on p.2-15, and `2-2-5-7`
is «خواص الثني على البارد» (p.2-17). Anyone building on the contents list gets a
correct-looking number attached to the wrong subject, or the wrong page for the
right subject.

## 5. `phantom-with-content` — the number is invented, the content exists elsewhere

Worse than `absent`. The cited level does not exist in the chapter at all, but the
subject the citation wants is printed under a different clause.

Worked example: `3-2-2-6`. Chapter 3 has no `3.2.2` level: under `3.2.1` the book
goes straight to `3.3`. The item the citation wants is under `3-2-1-1` and carries
`Eq.[3-6]`. So the citation is not "missing" — it is "present somewhere else, under
an invented number". Someone checking `3.2.2` will conclude the code is wrong when
the code meant a real clause.

Every `phantom` row must carry the correct number beside it. An index that only
says "not here" is not an index.

## 6. `resolution-too-low` — the number was read at one level too shallow

Not `absent` (the clause is there) and not `phantom` (the content is in the same
place, one level deeper). The clause number was read from an image at a resolution
that dropped one group, so the row carries a real-looking number that sits one
level too high.

A checker that compares number to number passes it: the number exists, the page
exists, the title exists. Only the level is wrong, and the level is what separates
one subject from another.

Three occurrences, all chapter 2, all caught only by re-reading at 400 dpi:

- «١-٤-٣-٢» read for «٢-٤-٣-٢» (p.2-29): a whole family filed as 2-3-4-x when it
  is 2-3-4-2-x.
- «١-٢-٣-٢» read for «١-٣-٣-٢» (p.2-23): `2-3-2-1` recorded as modulus of
  elasticity when `2-3-2-1` is compressive strength and modulus is `2-3-3-1`.
  This one is the dangerous case: a wrong citation that a number-existence check
  would bless as `verified`.

Rule: 400 dpi minimum for any clause number, 600 dpi when the number has a small
group or repeated groups. Never read a clause number from a downscaled or
multi-page montage.

## 11. `equation-as-clause` — the number is printed, but it is an equation, not a clause

The number exists, the page exists, and a search finds it. What is wrong is the
kind: `Eq.[4-46-أ]` is an equation on p.4-28, and a citation that writes it as
clause `4-46` points at a clause that does not exist. A checker that searches for
the number returns a hit and passes it, which is why this family is worse for a
guard than `wrong-target`: a wrong target is at least a clause.

The two are distinct and must not be merged:

- `cross-book` — the number lives in another code (ECP 201 chapter 8 cited from a
  203 file).
- `equation-as-clause` — the number lives on the same page, in the same book, and
  is a different kind of object.

Occurrences:

- `footing_guide.dart:64` wrote «من 4-46-أ/ب/ج و4-47-أ/ب في p.4-28» as clauses.
  They are `Eq.[4-46-أ/ب/ج]` and `Eq.[4-47-أ/ب]`. The clause for punching is
  `4-2-2-3` on p.4-25, read on the page.

Rule: a number printed as `Eq.[…]`, `(4-xx)` or `Table (…)` is not a clause and is
never cited as one. Write the form the print uses, and put the clause beside it.
