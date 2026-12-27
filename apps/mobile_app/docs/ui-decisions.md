# UI decisions taken while the Arabic screens were worked

Each line is a call that was made without asking him at the time, or on his
word. A line here is a decision, not a plan: if one is reversed, the commit it
names says what to put back.

## Projects tab

- **One create button, under the list.** The tab had «مشروع جديد» above the
  section label and again below the cards. The top one is gone: the list grows
  past the fold and the thumb is at the bottom, so the button under the list is
  the one that stays reachable. His call, 26 Dec 2026 (commit `629bb8ec` and the
  one that follows it).
- **A failed read is its own state.** It used to appear under «الاسم ما اتغيّرش»
  as if a rename had gone wrong, carrying `FileSystemException` and its path in
  the middle of an Arabic sentence. It now reads «مقدرناش نقرا مجلد المشاريع.»
  with a «حاول تاني» button, and the exception goes to the log.

## Plan editor — to be removed before a user release

- **The yellow line under the sheet names what the build does not do yet**
  («NOT IN THIS BUILD: slabs · stairs · chained and angular dimensions ·
  properties · DXF and PDF out of this drawing»). It is useful while the screen
  is being tried and it must not ship: an app does not tell a buyer which parts
  of it are missing. Collapsed by default, Arabic, and it leaves the screen
  before the first release. Recorded as a launch item.

## Arabic text that carries a number

- **A sentence the app builds with a number in it is a `trf` template with a
  slot, never `tr` on a finished string.** A display parameter prints as
  written, and a string that already holds "6.25" has no key: the dictionary
  is asked for the whole sentence including the number and answers nothing, so
  the row prints English on an Arabic screen. `trf('45 deg triangle {0} m2', …)`
  is a key; `'45 deg triangle 6.25 m2'` is not.
- **A sentence built in an engine is translated where it is built.** The screen
  cannot translate a string that arrives with its number already inside it.
- **Two numbers in one Arabic sentence are one left-to-right run.** `sizePair`
  does it; without it bidi reverses the pair and prints 1.6 × 2.000 as
  2.000 × 1.6, which is a different load.
- **A note that cites a clause or a table puts the citation on its own
  left-to-right line.** The Arabic sentence is one line, the reference is the
  next line, Latin and LTR: `cl 6-2-1-2-3 ¶1 · pp 6-6..6-7`. A reference in
  the same line as Arabic is split by bidi and reads back to front
  («cl 6-8-2-1(ب)» came out with the letter in the wrong place), and a bidi
  isolate prints a visible glyph in this font, so the isolate is not a fix
  either. The reference line is one step smaller than the sentence so it does
  not wrap: a wrapped reference is two references to a reader. `_noteText` in
  `lib/design/sheet_scaffold.dart` splits the `\n` and paints the second line
  LTR; every note in `lib/` that carries a reference goes through it.
- **A value and its unit are one left-to-right run, and the value comes
  first.** `textDirection: TextDirection.ltr` on that `Text` keeps the segment
  in order inside an Arabic screen; without it bidi prints `kN/m² 12.860` and
  `m · t 400 mm 1.45 × 1.50`, which is the unit in front of the number and the
  dimensions back to front. No Arabic unit abbreviation next to a Latin value
  (`ك.ن 194`): one coding per run, and it is the Latin one the code uses.
- **A sentence the engineer reads is Arabic, including the warnings.** The
  seismic caveat printed in English on the footings sheet. It also told him to
  carry the seismic case himself («carry the seismic case in yourself»), which
  is the app handing back the work it did not do: the line now says the design
  does not include seismic actions and stops there.
- **A number inside an Arabic sentence is marked left to right, every time.**
  Hyphenated clause numbers (`6-2-1-3-2`) and divided expressions (`span / 30`,
  `Lc / 10`, `As/3`) take the paragraph's direction unless they are marked, and
  the sheet then prints the clause backwards - `2-3-1-2-6`, `30 / span` - which
  is a citation that does not exist and a quantity read as its inverse. Both
  were on the stair verification tab. The mark is `U+200E` before and after the
  run: `_ltrRuns` in `lib/verification/verification_tab.dart` for the tab's
  rows, `_ltrIslands` in `lib/source_ref.dart` for a source line. This is the
  same rule the beams sheets follow, applied at the row rather than at the
  whole line.
- **A missing input is not a failure.** A row whose number the project has not
  supplied reads NOT COMPUTED in grey and names the field it needs; red is
  kept for a design that is over a limit. «Beam at the landing level» was red
  on a stair whose support nobody had stated - an engineer reads red as "go
  back and redesign", and the truth was one unanswered question.
- **A unit that is a mark stays the mark.** `risers` and `goings` are words and
  read «قائمة» and «نائمة»; `mm`, `m`, `mm²/m` are marks and stay Latin. The
  dictionary's «مم» must never reach a cell beside a Latin figure.
- **A clause reference is a mark and stays Latin; the Arabic that explains it
  goes under it.** Translating the words inside a reference (`item`, `Table`,
  `to`) put the clause itself in the wrong order: a number beside an Arabic
  word takes the paragraph's direction, and «6-2-1-2-3 item 1» printed as
  «بند 1 6-2-1-2-3». A reference that reads back to front is worse than one
  that carries two English words, so the reference line is left exactly as the
  code prints it and the sentence that explains it is the note beneath it.
- **A row that states a requirement does not print «مفيش حد» beside «مراجعة».**
  The minimum-steel row on the slab checks has the area the clause asks for and
  not the area the design provides, so there is no second number; its limit
  cell names the clause and the note says which question is open. And a
  qualitative row draws no bar: the tab read the 6 in `6-2-1-2-3` as a limit
  and printed «3 % من المتاح».

## No Arabic sentence lives in an engine file

An engine hands a screen a **key** into the dictionary or a **`pickText(ar, en)`
pair**, and the screen chooses at the moment it draws. Arabic written inside
`lib/*_engine.dart` is debt: it is counted in `engine_language_guard_test`'s
`_debt` map, the number may only come down, and a file that is not listed has
to hold none. `lib/slab_engine.dart` was the last engine holding a count and is
converted: all nineteen of its «عربي | إنجليزي» labels are `pickText` pairs now,
its entry left `_debt`, and the guard counts it among the converted files.

## A row with no number says «مش محسوب», never «مش مقروء» or «مراجعة»

Three different states were printing the same shape. A value the project never
supplied read «مش مقروء», which tells the reader somebody tried to read
something and failed - and leaves him with nothing to do. A verdict that could
not run printed the word REVIEW in the value cell, which tells him a number is
there to be checked when there is no number at all.

One rule now: an empty value prints «مش محسوب» in the muted colour, the state
word beside it is muted with it, and the note under the row names the field the
row is waiting for. REVIEW stays what it was - a computed number that needs an
eye - and it is amber because there is something there to look at.
