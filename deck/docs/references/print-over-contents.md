# The page beats the contents list

**Between editions, neither the offset nor the page number is arithmetic. A
clause is read on its own edition's page, and the page is recorded with the
edition it belongs to.** 2020 prints `4-2-1-3` on p.4-10 and 2025 prints it on
p.4-11, and both books number a page 4-10 that carries a different clause. So
"add 80" finds a page and says nothing about what is on it, and a matching page
number says nothing either. Everything below is the same rule inside one
edition.

**The page is the source. The contents list is a pointer.** A number read on its
own page outranks the contents list; when the two disagree the page wins, and the
disagreement is written down instead of being settled by judgment.

**The strongest proof is one chapter, not two books.** Read against the 2020
edition, chapter 6 drifts by a different amount for every clause in it: `6-3`
sits 3 pages earlier in 2020, `6-5` 6 pages, `6-7` 7, `6-8` 8. One chapter, four
answers. If the offset cannot be trusted inside a single chapter, it cannot be
computed anywhere, and the number has to be read on the page it is printed on
every time. That is why the rule below is a ban on arithmetic and not a warning
about it.

That holds inside one edition as well as across two. The 2020 contents list puts
`4-3-1-3-2` on p.4-64 and the page prints it on p.4-65, and puts `4-3-2` on
p.4-65 where the page is still carrying the deflection clause. So the contents
being "the same book" earns it nothing: it is a summary that can be a page out,
in either edition, and it is never a reading.

A contents row is a lead. It is typeset as a summary of the chapter, and a
summary can be a level short, shifted by one, or contradicted by the page it
points at. The page cannot be a summary: it carries the heading, the footer and
the equations together.

## The case that settled it (chapter 4, read ٢٦ ديسمبر ٢٠٢٦)

The contents list and the pages disagree three ways in one run:

| the contents list says | the page says |
| --- | --- |
| `4-2-5-2` «طول التماسك وطول الرباط ووصل صلب التسليح» ص.٤-٥٠ | that string is the heading of **section 4-2-5 itself**, printed on ٤-٥٠, not a clause under it |
| `4-2-5-3` «تثبيت صلب التسليح» ص.٤-٥٣ | the page prints «تثبيت صلب تسليح القص», and the run on paper is 1 (٤-٥٠), 2 (٤-٥٣), 3 (٤-٥٤), 4 (٤-٥٧) |
| no row at all for the heading on ٤-٥٤ | «توقف أسياخ التسليح المعرضة لعزوم انحناء» (Development of Flexural Reinforcement), with Eq [4-58] and the `d / 8β` spacing condition |

Read on the page and settled: `4-2-5-1` «طول التماسك» p.4-50 (PDF 130, footer
«صفحة رقم: ٥٠-٤») with Eq [4-66]; `4-2-5-4` «وصل أسياخ التسليح» p.4-57 (PDF 137)
with `4-2-5-4-1` «الوصلات بالتراكب».

## How to apply it

1. **Start from the contents, finish on the page.** The contents tells you which
   page to open. It never supplies the number.
2. **When they disagree, the page wins and both readings are recorded**, with
   the printed page number and the footer, so the next reader sees the conflict
   rather than a silent correction.
3. **A digit the scan cannot settle is not a reading.** Record it as a question:
   the row stays `UNREAD`, or a line says which character is unresolved. A
   number written from the sequence alone is a guess wearing a page number.
4. **The rule is per row, not per book.** The contents is sometimes right where
   the app is wrong: chapter 3 ends at 3-3 p.3-6, which the contents list shows
   and the register did not (see `index-gaps.md`). So "the contents is wrong" is
   never a blanket statement.

## What this cost us

Every defect family in `citation-defect-families.md` that came from a list
instead of a page traces back to this: a number that looked authoritative
because it was printed, on a page nobody opened.

## The same rule across editions: a page in another edition is arithmetic

**A page number from a different edition of the code is a guess with a number
in it. Every clause is located on its own edition's page.**

ECP 203/2020 and ECP 203/2025 share the chapter-4 offset: PDF 88 is printed
p.4-8 and PDF 90 is printed p.4-10 in both. They do not share the contents.
2025 p.4-10 is `4-2-1-2-ح`, the minimum steel of a beam. 2020 p.4-10 is
`4-2-1-3` «القطاعات المعرضة لعزوم انحناء مصحوبة بأحمال ضغط محورية» (Sections
under Combined Flexure and Axial Compression), carrying Eqs [4-10], [4-11] and
[4-12-a] - the clause 2025 prints on p.4-11. The page number is shared and the
clause on it is not. An offset that holds for two pages proves nothing about a
third, and a clause carried from one edition to the other by addition lands on a
page that exists, is legible, and answers a different question. That is the same
failure as a contents row: a number that looks authoritative because it is
printed, on a page nobody opened.

The rule, in the same three steps as above: **locate the clause in its own
edition's contents or index, open that page, read the heading on it, and record
the page with the edition it belongs to.** A register row that says p.4-10
without saying which print is a row that will be read against the wrong book.

The first edition difference found this way: the compression-steel item is
«٤٠٪» on 2020 p.4-8 and reads «٤٪» on 2025 p.4-9, one decimal place and a factor
of ten apart, with the rest of the sentence identical. See `ecp203-readings.md`.

## A page read without its heading is not a reading (٢٦ ديسمبر ٢٠٢٦)

Three states, not two: **read**, **half read**, **not read**. A crop that shows
the body of a page but not the clause heading proves the page exists; it does
not prove which clause is on it. The text under a heading can belong to the next
clause, and one page carries several.

This came up on the 2020 chapter-6 run: four pages were cropped at the top
margin, and the headings sat in the middle of the page. Every one of them was
marked half read, and re-cropped at the heading band before any of them was
written down as a reading. A binary read/not-read state would have let a
half-page pass as a full one.

## Read the footer against its neighbours, not on its own (٢٦ ديسمبر ٢٠٢٦)

In the ECP 203/2025 face, **٤ and ٦ are near-identical**: a page footer read at
300 dpi as «٨٦-٦» was «٨٤-٦» when the same crop was taken at 600 dpi and zoomed
3×. The wrong reading would have moved a column clause two pages and rewritten
33 citation strings that were already correct.

What settled it was not the digit but the sequence. The footers of the pages
before it print «٨٠-٦», «٨١-٦», «٨٢-٦», «٨٣-٦» in order, so the page after
p.6-83 is p.6-84. A footer digit is confirmed by the pages on either side of it.

So: read a printed page number at 600 dpi, zoomed, and read the two pages
around it in the same pass. A number that contradicts its neighbours is a
reading error until the neighbours say otherwise.

The scan also repeats pages: PDF 275 and PDF 277 both print «صفحة رقم: ٨٤-٦».
A PDF page index is not a printed page number, and the mapping is not one to one.
