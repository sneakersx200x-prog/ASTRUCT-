# Findings from the suite-reds triage

## The rule this file keeps finding

**A word, a state or a number that says something has to prove it in the same
place, or it may not say it.** Four shapes of the same defect turned up in one
day:

1. **A flag that says fine without a check** - `citation_status.dart` marks any
   clause that came out of the workbook as verified, so `6-2-1-2-2` passes as a
   source for the thickness.
2. **A state that says working without the work** - the slab strip printed
   `WORKING` over seven unset inputs and a deflection path that was never
   computed.
3. **A word that says incomplete without the reason** - `PARTIAL` on its own
   sends the reader hunting for what is missing.
4. **A number that appears without its inputs** - an `L/t`, a `w_k`, a `sigma_s`
   printed without the `f_cu`, `f_y` or span it came from is not a number, it is
   a guess with a decimal point.

A fifth, found while fixing the third: **a ratio on an assumed base is not a
measurement.** The panel row prints `L/t = L_eff / t` only where the effective
span is measured; on an assumed span the same arithmetic produces a number that
looks checked and never was.

Each entry below is one instance, with where it lives and what it costs.

Every entry is a fact found while clearing the red suite, with where it lives and
what it costs. Entries marked **open** are waiting on a decision or on paper;
entries marked **fixed** were closed by a commit on `fix/suite-reds-triage`.

## The strip says the best thing, not the worst

**open — screen.** `slab_screen` prints `WORKING` on the strip and on every panel
row while the same page carries "Not computed: exposure class is not set, and 7
more" and the deflection path is not computed at all. The reader sees the word
first and the list second, so the page reads as finished when it is not. The
rule that comes out of it: **the strip states the worst thing on the page, never
the best.** A panel that carries its thickness but whose deflection was never
checked is `PARTIAL`, not `WORKING`.

Evidence: `test/slab_review_reason_test.dart` — the 140 mm case asks for
`PARTIAL` and the page says `WORKING`; the 60 mm case asks for `REVIEW` and,
once the fixture reaches the sheet, gets it.

## A thickness fixture that never reached the sheet

**fixed.** `slab_review_reason_test` wrote `'slab': {'thickness': 60}` into the
project; the screen reads the thickness through
`AppState.instance.setSlabThicknessMm`, so the fixture designed the panels at the
app's own 140 and compared that 140 with itself. The test now sets it the way
the app does and asserts the state landed before it asserts the result.

## A guard that measured comments instead of code

**fixed.** `thickness_citation_test` read whole files as text, so it tripped on
the comment in `stair_deflection.dart` that explains why `6-2-1-2-2` is *not*
the thickness clause — the guard reporting the note that agrees with it. It now
strips `//`, `///` and `/* */` and reads code only.

## Thickness ratios cite the bending-moments clause

**open — engineering content, waiting on the print.** With the scan fixed, it
finds `stair_engine.dart:471`, `:473` and `:475`: the span/40, span/35 and
span/30 thickness ratios cite `6-2-1-2-2 on printed 6-4`. `6-2-1-2-1` is the
minimum-thickness clause and `6-2-1-2-2` is the bending moments of the same
page. Nobody has changed it: a citation is a claim about a page and needs the
page.

## Citations from the sheet are taken as verified

**open.** `citation_status.dart` maps both `6-2-1-2-1` and `6-2-1-2-2` to
`workbook`, which means any clause number that came out of the workbook passes
as a source. A guard should record "needs verification" for those, not pass
them.

## A wait with no ceiling is a hang

**fixed.** `charts_screen`'s eight-second timeout only called `setState`: it
repainted "Designing the column groups..." for ever instead of leaving it. An
isolate that hangs never returns a future to react to, so the ceiling now sits
on the await itself and the room designs on this thread past it. **Every await
on a long computation needs a ceiling and a defined behaviour past it.**

## Units in Arabic prose

**open — one batch, not fifty.** About fifty sentences in `l10n.dart` print
`ك.ن` where the unit is `kN`. Units and symbols stay Latin (`kN`, `m`, `mm`,
`Ø`, `fcu`); only the prose is Arabic. The batch has to convert all of them,
refresh the Arabic goldens once, and land a test that fails if `ك.ن` appears in
a sentence that reaches the reader.

## A chip that leaves its strip

**open — layout.** `wind_sheet_360_scale_test` shows the state chip's right edge
past 360 px at a 3.0 scale: the chip does not shrink inside the strip and the
title pays for it.

## setUpAll builds on air

**open — harness, 77 files registered.** `test/flutter_test_config.dart`
registers `setUp(_freshState)` for every test, and `_freshState` sets
`AppState.instance.project = null`. Anything a file builds in `setUpAll` is
gone before its first test runs, so the test reads the app's default project
instead of the one the file thought it built. `building_frame_test` was exactly
that and cost two hours of looking for an engine defect that was not there.

`test/setupall_guard_test.dart` is the guard: it scans the `setUpAll` bodies and
fails on a file that touches the app inside one, and it fails on a file that
stops doing it without coming off `test/setupall_register.txt`. The register
may shrink; it may not grow. The app itself is fine — a project that holds
floors 3 / 3.0 m / fcu 30 answers exactly that from `AppState.instance.model`.

## A frame built on beam sections where its columns should be

**open — engine, silent fallback.** `buildBuildingFrame` asks
`columnSectionAt`, which falls back to `beamSection` when the column design has
no row for that storey and location. With no grades in the project there is no
column design, so the frame is solved with a 250 x 700 beam section standing
where the column engine's own answer is 450 x 450 — and nothing on the page
says the frame is not the building. A silent fallback to the wrong element's
section is the fourth shape of the rule above: a number that appears without
its inputs.

`building_frame_test` is where it showed up: the test builds its own
`ColumnsConfig` (3 floors, 3.0 m, fcu 30, fy 400) and compares it with the
frame's sections, but the frame reads `columnsConfigFromAppState()` — the
project's config, which in that test is the app's default 5 floors at 3.1 m
with no grades. Writing the model into the project from the test did not change
what the frame read, so the next step is to find where the instance's model is
cached, not to loosen the assertion.

## A test that passes and fails on the same code

**open — flaky.** `cut_walls_test` reported five open walls at yaw 0.0 in one
run and passed in the next, on unchanged code. A test that changes its answer
teaches people to ignore red.

## Reading one screenful as the whole page

**fixed as a class.** A list builds only what it can see, so a test that reads
one snapshot misses every row below the fold — and a test that scrolls deep
misses the rows it scrolled past. `screenWords()` in `test/app_frame.dart`
walks the page from the top, unions what it finds, and skips what the user
cannot see (`Offstage`, a hidden `Visibility`, `Opacity(0)`). Fifteen reds
across nine files were this, not the screens they were testing.
