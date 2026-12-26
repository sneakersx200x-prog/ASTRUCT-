# Type variants inside the four modules

Asked for on 26 Dec 2026: the four big modules (slabs, beams, columns, footings)
choose their **type inside the module**, not as a separate screen in the drawer.
What the screens carry today: solid / hollow block, an ordinary beam, a
rectangular column, an isolated / combined / pile-cap footing.

This note is the state of the three variants that have no screen yet, checked
against `origin/train-preview-ci39` at `7084be1`. The point of writing it down
first: **two of the three have no engine in this tree**, and a type selector over
an engine that does not exist can only print invented numbers or `—`. The engine
comes first, the screen second.

## What was claimed and what the tree holds

| Variant | Claim | What the code has |
| --- | --- | --- |
| Circular column | engine exists, 12-direction response table in the sheet | nothing in `lib/column_engine.dart`: `ColumnsConfig` takes `bMm`/`hMm` only; the single `math.pi` at line 1259 is one bar's area. `lib/column_biaxial_check.dart` walks **one** neutral-axis depth in twelve halving steps per direction, on a rectangular section - a bisection, not a 12-direction response table. |
| Slender column (unbraced) | unbraced slender engine exists | `BraceState {braced, unbraced, unknown}` (line 100) chooses the tighter slenderness limit only (lines 385-395: "assumed unbraced ... designed heavier, never lighter"). No unbraced design path, no separate `Madd`/`delta_av` step, no table 6-9-b. |
| Flat slab | not just a mode inside the solid slab | the **drawing** exists: `SlabSectionType.flat` and `_flatSlab` in `lib/design/slab_drawings.dart` (drop panel round the column), and no screen passes it. No flat-slab engine: `lib/slab_engine.dart` covers one-way and two-way solid only. |

The app's own generated guide says the same three times, in
`guide/columns-guide.json` (source of `lib/column_guide.dart`):
"التطبيق مابيصممش غير مقاطع مستطيلة", "المقاطع الدائرية مش مصممة أصلًا", and
table 6-9-b for slender circular columns is recorded as a gap. `lib/l10n.dart`
carries the slab sentence: ribbed and flat are "named as that type and left
undesigned, with the reason, rather than given a number from an engine that does
not cover them yet".

## Order of work

Settled with main on 26 Dec: circular column first, flat slab second, slender
column deferred.

1. **Circular column.** Section: diameter `D`, at least 6 bars (cl 6-5-5-w),
   `lambda_D = L / D` with the 12 / 8 limits, the sheet's 12-direction response
   for capacity, minimum steel and links. Every number from the engine or `-`.
2. **Flat slab as a type.** Table 6-3 for thickness, column and middle strip
   moments, the existing `SlabSectionType.flat` drawing wired to the type, and
   **punching through the existing engine**, not a second one (see below).
3. **Slender unbraced column - deferred.** `Madd = P * delta_av` is fed by the
   frame's real moments, and `designBeam` still takes the beam-end moment whole
   instead of the joint-distributed moment
   (todo-01MAJR9MJQX9WCSACDGX5S7PEP). A magnification factor built on a moment
   lower than the real one is under-design reported as a pass. The frame engine
   comes first; the slender path follows it.

## Punching for the flat slab: reuse, do not rebuild

`lib/punching_engine.dart` is already a pure function over explicit inputs:
`PunchInput(columnType, aMm, bMm, dMm, qupKn, qKn, momentKnm).design(config)`,
ported from the Inputs sheet rows 270-295 (Eq 4-46 with Fig 4-13, Eq 6-25, and
Eqs 6-20 to 6-23). A flat slab can call it with its own `d` and its own column
size; nothing in it belongs to a footing.

What is **not** reusable is `PunchingScreen`: it reads its own project fields
(`AppState.instance.text('punching', 'case')`) and is a module of its own, so it
is a screen to call the engine from, not a widget to embed. One real extension
is needed: `boMm` is the rectangular perimeter, and a circular column's
perimeter is `pi * (D + d)`, so the circular type needs that branch in the
engine rather than a second engine beside it.

## Rules for each one

- The type is a choice **inside** its module: a selector on the columns screen
  (`circular`, `slender`) and on the slabs screen (`flat`).
- Five verdicts only: passes, fails, review, not computed, not applicable. A row
  that was never compared takes neither pass nor fail.
- A drawing per type, carrying the thickness, the cover, the dimensions and the
  steel it was designed for.
- The numbers on the screen must match the workbook on the same inputs; where
  they differ, the difference is stated on the screen.
- `dart analyze` zero, the suite green, and a screenshot of the screen before any
  build.

## Gate notes for whoever picks this up

- Flutter 3.50.3 / Dart 3.14.3 is the version the Analyze workflow pins.
- `flutter pub get` on `apps/mobile_app` succeeds on this tree.
- A cold `flutter analyze` on `apps/mobile_app` takes longer than two minutes,
  so the gate needs a run of its own rather than the tail of a feature run.

## Where the flat slab stands after the in-module wiring

- It is a type inside the slabs module: two chips, `solid` and `flat`, on the
  module's own PANELS tab. `lib/flat_slab.dart` is the engine and
  `lib/flat_slab_view.dart` the view; `slab_engine.dart` is untouched.
- The badge above the module and the panel's own line are the same verdict, and
  two defects were found getting there:
  1. The solid branch posted its verdict after the flat view had posted its own,
     so the badge read INVALID INPUT (the empty solid panels) over a flat slab
     that had passed. The solid branch now reports only while it is on screen,
     and the flat view reports every build while the sheet ignores a word it
     already holds.
  2. Rows that print a computed number and compare it with nothing carried
     `passes`. The static moment, the strip moments and the column strip's width
     are now `isCheck: false`: no verdict word, and they no longer take part in
     the panel's verdict.
- A project with no cover entered gives a flat slab no effective depth, so the
  panel is `not computed` with the cover row saying so, never a pass on a
  zero-thickness slab.
