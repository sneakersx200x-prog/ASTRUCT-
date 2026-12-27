# What the tests are allowed to hide

Written after the audit of 2026-12-24 (`golden-audit.md`, on train `188ff2da`).
The numbers in it: 583 test files, 76 skipped by the tag filter, 23 of those
carrying tests that are not pictures, and 5 files comparing goldens with no tag
at all.

CI runs `flutter test --exclude-tags "golden,live"`
(`.github/workflows/apk2.yml`, `.github/workflows/analyze.yml`). A tag is
therefore not a label. It decides whether a test runs, and a test that does not
run cannot fail, cannot be counted, and cannot tell anyone that the app is
broken.

## The rules

**1. A logical test never lives in a tagged file.**

The tag is per file, so one picture in a file silences every other test in it.
`pad_placement_test` was the proof: tagged golden, compares no pixels, and
failing with `Expected: <12> Actual: <0>` - a real defect in what the drawing
does with the footings, invisible because the file was tagged for pictures.

When a file needs both, split it: the pictures in one file with the tag, the
judgements in another with none. A test that reads a widget, a number or a
verdict is a judgement, whatever the screen looks like.

**2. A file that compares no pixels carries no golden tag.**

Three files were tagged golden and compare no golden at all: `beam_page_render`,
`zz_arabic_set`, `zz_set_pdf_sample` (`pad_placement` was the fourth until it
was fixed on 2026-12-24).

Careful with the count: a golden compare can hide behind a local helper
(`tools_shots_test.dart:42` does it, and most of the `zz_` files do), so the
check is on the file's behaviour, not on a grep of the test bodies. A file that
compares pixels through a helper still earns its tag; a file whose tests never
reach one has no reason for it.

**3. A file that compares pixels carries the tag.**

Five files compared goldens with no tag, so CI ran them and they failed for a
reason that is not the code's: `footing_haunch_render`, `layout_transfer`,
`refusal_page_render`, `ribbed_screen`, `site_plan_shot`.

Pixels depend on the host's font rasteriser, which is why the tag exists; the
repo already says so in `codemagic.yaml`. A pixel test that runs on a machine
that did not record it is a red build that says nothing about the app.

**4. The failing number is a count of what runs, not of what is broken.**

"95 failing" counted the tests CI executed. Behind the filter sat 23 files with
judgements in them, and at least one of those was failing for real. Before that
number is quoted to anyone, say which of it is pixels and which is logic: a
pixel failure cannot be fixed off the recording machine, and a logic failure
counted as pixels is a defect nobody is looking at.

## The check

    cd apps/mobile_app
    grep -l "@Tags(\['golden'\])\|@Tags(\['live'\])" test/*_test.dart | wc -l
    grep -l "matchesGoldenFile(" test/*_test.dart | wc -l

The two lists are not meant to be equal - a file may hold both kinds - but a
file in the second list and not the first is rule 3 broken, and a file in the
first whose tests never reach `matchesGoldenFile` is rule 2 broken.

## A picture offered as evidence is a picture of entered inputs

A screen shot on an empty project proves the empty state and nothing else. The
stairs screen shot that way printed «غير مصمم» in its own chip and English notes
under it, and the notes looked like a translation fault when the fault was that
the picture had no stair in it.

- Enter the inputs the screen designs from before the shot: `enterDesignInputs()`
  from `test/app_frame.dart`, plus whatever the element keeps in its own object
  (`StairsProject.shared`, `PileCapProject.shared`, the footings' haunch).
- The exception is a picture that is meant to prove the empty or refused state.
  Then say so in the report, in the same sentence as the picture: «صورة الحالة
  الفاضية» is a claim about the state, not a picture of a working screen.
- A screenshot that throws a layout overflow still renders, and the stripes are
  part of what the picture shows. Take it, look at it, and report the overflow;
  do not drain the exception and call the screen sound.
## When the compiler exits unexpectedly, look at the memory

`flutter test` printing `The Dart compiler exited unexpectedly` while
`flutter analyze` is clean is not a code defect: the front-end compiler was
killed. This box has 2 GB, and a `flutter_tester` left behind by an earlier run
holds enough of it that the next compile dies. Measured on 26 Dec: one stale
`flutter_tester` at 12 % of memory, `free` at zero, `stair_pdf_thickness_test`
failing to load; killed it, 1.4 GB free, the same file green 3/3 with no code
change.

So: before calling a test red, check `free -m` and `ps aux --sort=-%mem`, and
clear a stale `flutter_tester`. A test that never compiled is not a result.

Do not write `pkill -f flutter_tester` in the same command as the test run: the
pattern matches the shell's own command line and kills the run.

## A new file with user text has to be registered, or the guard is blind

Two guards read lists in `test/`: `l10n_arabic_files.txt` (every file that still
holds Arabic) and `l10n_routed_files.txt` (every file whose Arabic goes through
`tr`/`trf`). A file that is in neither list fails `l10n_routed_files_guard_test`
- but only once someone runs the suite, and by then it reads as a test failure
rather than as a step nobody did.

So: **a new file that holds a word the reader sees goes into both lists in the
same commit that adds the file.** On 26 Dec two files landed without it
(`ec_modulus.dart`, `slab_deflection_verdict.dart`) and the guard that was meant
to watch them was not watching anything.

## Compare keys and strings after decoding, never raw

A guard that compares a key or a sentence must decode escapes on both sides
first: `\uXXXX`, `\xXX`, `\n`, `\t`, `\'`, `\"`, `\\` and `\$`. Two strings that
print the same thing are one key.

This is not theory. `l10n_keys_test` reported "14 missing" when three were, and
later "6 missing" that were ghosts: the dictionary held the sentence, written
with a different escape than the source literal, so the raw comparison missed
it. The visible symptom is a screen printing a stray backslash. The fix belongs
in the guard: `_norm` in `test/l10n_keys_test.dart` strips the bidi marks, turns
a non-breaking space into a space and collapses whitespace, and the dictionary
is normalised once into a set before the scan.

## A sweep on control characters is scoped by kind, not by file

The characters that carry direction - U+2066 … U+2069 - appear in two very
different places: in the text a reader sees, and in the code that builds that
text. A sweep that removes them by search-and-replace does not know the
difference. One did exactly that on 2026-12-27: it emptied `ltrRefs`,
`ltrIsolate` and `expr`, took the protection out of 24 files, and every test
stayed green. `ltrIsolate('250')` returned the three digits and nothing else.

Two rules come out of it:

- **A sweep on control characters is scoped by kind**: display text only, or
  code only, never "everywhere". The dictionary's values are display text; the
  builder that wraps a run is code.
- **The guard that counts them has to exist before the sweep**, not after. A
  guard added afterwards proves the damage is repaired; it does not prove it
  cannot happen again.
