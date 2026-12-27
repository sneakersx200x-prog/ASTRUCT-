# UI rules

One rule per line with the case that produced it. A rule without a case is an
opinion; the case is what makes it checkable.

1. **Every number on a screen comes from the engine.** A row the engine did not
   compute prints `—` or `not computed` with its reason and stays visible.
   *Case:* the flat slab's span-middle bar length had no row at all; the number
   existed in the drawing and in the sheet, and a reader could not tell it was
   missing.

2. **A default nobody sees is a number the reader thinks he chose.** Every
   prefilled field carries a `default` tag, fields the engineer must supply are
   left empty, and the app's own derived numbers are labelled as the app's.
   *Case:* the flat slab's `adjacentDiff` was missing from the screen while the
   engine used it; the exposure limit of the pile cap was 0.20 mm in the engine
   and on no screen.

3. **`not computed` and `failed` are different states, and different causes.**
   A page of the app's own defaults is `not computed`, never `FAIL`; a condition
   that was never compared is not a condition that failed.
   *Case:* a new project with no input printed `FAIL` because six checks were
   uncomputed.

4. **The app does not choose a classification for the engineer.** An exposure
   section, a cover class or a limit is an input; until it is entered the row
   says which one is missing and the mildest is not assumed.
   *Case:* `PileCapInput.exposureWmaxMm` defaulted to 0.20 mm, which is section 2
   of table 4-11 chosen by the app.

5. **A guard on the class beats a check on the instance.** A rule enforced in one
   constructor or one test cannot be broken by the seventh call site.
   *Case:* the painter-font guard and the `$INSUNITS` guard on the DXF writer;
   every `Check` must appear on the checks tab.

6. **A number that is computed and displayed nowhere cannot be caught.** If the
   engine produces a figure no screen and no sheet shows, say so and open the
   page.
   *Case:* the pile cap's crack width was computed and read only by the quantity
   board; the sheet's form differed from cl. 4-3-2 by forty per cent of steel and
   no reader could see it.

7. **Search for a row from where the list is built, not from the row's name.**
   *Case:* `grep "name: tr('"` said the pile cap had no `CRACK WIDTH` row; the
   row exists and is built through the `check(...)` helper.

8. **A translation is not proven by the dictionary.** Prove it on the screen, in
   the language the screen is set to.
   *Case:* rule 11.

9. **The state line names the member and the block that is short.** "The design
   passed, the detailing is short: the span-middle bar length" is a line a reader
   can act on; `FAIL` is not.

10. **Look at the pixels.** Boxes instead of text, collided labels and a drawing
    buried in its frame were invisible in the data and obvious in the render.

11. **A screenshot is built in one language on both paths — `AppTheme` and
    `AppState` — or it proves nothing.** The theme's `isAr` sets the labels and
    the direction; `AppState.isAr` sets `currentLanguage`, which is what `tr()`
    reads for every sentence the engine hands the screen. Set one and not the
    other and the picture comes out in two languages, and whoever sees it reports
    a translation gap that does not exist.
    *Case:* the pile cap screen was shot with `AppTheme.build(isAr: true)` and
    `AppState(webFonts: false)`. The page read Arabic, every engine note read
    English, and the report said the notes were untranslated. Ten of them were in
    the dictionary and translated correctly; the harness was English.

    **A visual proof carries the text it is about.** A screenshot offered as
    evidence must show the words the claim is about, at a size they can be read
    at, in the language the claim is made in. A picture that shows a page and not
    the sentence is not evidence about the sentence.
