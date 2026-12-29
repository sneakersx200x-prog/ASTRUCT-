# Rules for this repository

## A sentence is translated before it is wrapped

Every writer that puts words on paper - a plate, a report, a DXF text entity -
translates the sentence first and wraps the result. Never wrap the English and
translate the lines.

Each language wraps at a different place: an Arabic sentence cut where the English
one wanted the cut prints a short line beside a long one, and sometimes cuts a
word. The order is: choose the words, then the lines, then the drawing.

Two defects on 27 December came from the other order: the footing's seismic
caveat, returned by the engine already wrapped into English lines and translated
line by line, and the plate notes, which carried a sheet's number inside an
English sentence so no dictionary could hold it.

## A regex that counts or classifies is tested on every digit set

Any regex that counts, classifies or matches a number, a clause address or a
clause letter must be tested against every form the code and the print can
produce:

- Latin digits `0123456789`
- Arabic-Indic digits `٠١٢٣٤٥٦٧٨٩`
- Extended Arabic-Indic digits `۰۱۲۳۴۵۶۷۸۹`
- Clause letters `أ ب ج د هـ و ز ح ط ي`

Two defects in one night came from skipping this:

1. `tool/arabic_baseline.py` used Python `\d`, which accepts Arabic-Indic
   digits, while the Dart guard's `\d` does not. The baseline moved 1190 to
   1192 on the same tree, and the two tools disagreed about what a digit is.
2. The clause-promise counter's regex accepted Latin digits only, so a note
   that addressed a clause in Arabic-Indic digits was invisible. A promise was
   missing from the count from the day it was written.

A counter test carries one sample per digit set and one per letter, so the
next such divergence fails in CI instead of in a review.

## A clause address is an address, not words

The 2025 print reverses Arabic-Indic digits inside a number: `٣-٦` on paper is
`6-3`. An address is stored in Latin digits in a field or a constant and
printed into a sentence from there. It is never typed inside a translated
string, where the reversal, the direction and the guard all act on it at once.

## The guard and the file it compares against are one rule

`test/l10n/arabic_scan.dart` decides whether a line fails the build;
`tool/arabic_baseline.py` writes the baseline that line is compared against. They
are two languages holding one rule, and they drifted: Python's `\d` accepts
Arabic-Indic digits, Dart's does not, so the tool left a line out of the baseline
that the guard then counted as new. The baseline said 1190 and the guard said
1192 on the same tree, and no regeneration could close the gap, because the tool
that writes the reference read a different rule than the test that checks it.

`tool/parity_check.sh` fails when the two patterns stop agreeing, on a sample of
every digit set and every clause letter. A rule that lives in two languages is
not a rule until something compares the two readings.
## A page number beside a clause is a page that carries the clause

A page that *mentions* a clause is not a page that *prints* it. Citing a clause
with a page whose only connection is a cross-reference in a sentence is the same
defect as citing a page nobody opened: a reader who goes there, looks for the
heading and does not find it stops trusting every other number on the sheet.

The page written beside a clause is the page its heading is printed on. When the
heading is on the page before, the page before is the page.

## Read a heading at 900 dpi, with the footer on the same page

A clause number and a page number are both read from the page image, at 900 dpi,
with the footer in the same read. Two letters in this scan are one dot apart:
ج and ح differ by the dot under the letter, ز and د by the dot above it. At
300 dpi they are the same shape, and a table built from 300 dpi reads is a table
that will be believed and be wrong.

Any row whose evidence is a single letter read below 900 dpi is `unverified`
until it is read again. `docs/ch4-page-reads.md` records what that costs: a whole
table of chapter 4 addresses that had to be corrected a row at a time.

## One row, one clause

A row that cites two clauses in one line cannot be corrected one clause at a
time: a tool that counts citations sees one, and a reader who fixes the first
clause leaves the second standing. When a row needs two clauses, it is two rows.

The same holds for a page: one row, one page. A row whose two clauses sit on
different pages cannot carry a page at all until it is split.

## `null` هو علامة الغياب. `0` علامة غياب متنكرة.
`durabilitySet => durabilityMinimumMm > 0` مش علامة غياب صحيحة — ده صفر بيمشي في الحساب ويطلع رقم.
`null` الكومبايلر بيجبرك تتعامل معاه؛ `0` بيعدّي، و`MAX(durability, fire)` بتاخده وتطلع جواب.

**القاعدة:** أي قيمة مش مدخلة تبقى `null`، والشاشة/المحرك يسمّي الناقص بحالة `notComputed`. مفيش `0` ولا `false` ولا رقم بديل بيقف مكان قيمة مش موجودة.

## مسح أولي (٢٧ ديسمبر، ٢٢:٤٤)
أرقام خام في `deck/lib`:

| النمط | العدد |
|---|---|
| `?? 0` | ٦٧ |
| `?? false` | ١٠ |
| `?? <رقم غير صفر>` | ٣٤ |
| `.number(..., 0)` | ٥ |
| **الإجمالي الخام** | **١١٦** |

**بالتوزيع:** `lib/engine` ٧٥ · `lib/screens` ٣ · `lib/state` ١ · الباقي صفر.

**بس الرقم الخام مش هو البند.** كتير من الـ٦٧ `?? 0` مش علامة غياب: `.fold(0, ...)` وجمع ليستات وتحويل نصوص. **اللي بيهم: قراءة قيمة مشروع بقيمة بديلة.** دول اللي لقيتهم بالنمط `.(number|text)(module, key, default)`:
- `project_inputs.dart`: ٦ (الـplaster الأربعة · `durability` · `aggregateSize`)
- `inputs_screen.dart`: ٢ (`beam.width` ٢٥٠ · `column.least` ٣٠٠)
- و`seismic_project.dart`: ١٠ `?? false` على أعلام (`coast` · `safaga` · `flatSlab` · `baseIsolated` · `driftFixed` …) — كل علم مش مدخل بيبقى «لأ»، وده غلط من نفس العيلة.

**اللي لسه محتاج يتعرف:** كام واحد من الـ٦٧ و٣٤ بيقرا قيمة مشروع فعلًا (مش حساب داخلي). ده يحتاج مسح سطر بسطر، مش grep.

## النص الظاهر بيتقرا من مصدر واحد، مش بيتبنى من اسم `enum`
`state.name.toUpperCase()` بيدي `CODEVERIFIED`، والحالة نفسها ليها `label` فيه `CODE-VERIFIED`. يعني كان فيه نصين لحالة واحدة، وواحد منهم مخترع في الشاشة.
**القاعدة:** أي نص بيظهر للمستخدم يتقرا من `label` (أو مفتاح قاموس)، والشاشة متبنيش نص من اسم `enum`. نفس عائلة «كاتب واحد، قرّاء كتير» — بس في النصوص.

## A `؟` in a reading is not a reading

A clause row whose page is marked `؟` has not been read yet, and a row that has
not been read does not go into code.

On 29 December a `0.5` came from a reading that was still marked doubtful. It
produced a function, a field on the result, a getter, a note and a test - five
pieces of code holding a formula the page does not print. The page, read at 900
dpi afterwards, prints `delta_(D+L) - delta_D`: the whole live load, not half of
it. All five came out.

The test made it worse rather than better. A test that holds a wrong reading
turns it into a defended belief: the next reader sees a green check and stops
asking. The reading is what has to be right before the test has anything to
hold.

So `؟` means **do not build code on it**, not "build on it carefully".
