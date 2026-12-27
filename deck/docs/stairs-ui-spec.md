# The stair's screen, its DXF sheet and its PDF: what they must do

Written 2026-12-27, when the stair work moved from the private app to this deck.

**This is a spec, not a port.** The three pieces below were not migrated and no
UI was written for them. The engines they would read are already here —
`lib/engine/design/stair/` (space, engine, shear, deflection, detailing, bars),
`lib/engine/input/tools/crack_width.dart` and
`lib/engine/input/tools/development_length.dart` — with their tests. What is
missing is the surface: the tabs, the drawings, the DXF and the PDF. Whoever
builds them builds them against the deck's own shell, not by copying the old
screen's widgets.

## What the old pieces were

| piece | size | what it produced |
| --- | --- | --- |
| `stairs_screen.dart` | 1765 lines | the tabs: space, inputs, design, steel, drawings, verification, guide, plus the two refusal states |
| `stair_drawings.dart` + `stair_view.dart` | 1861 + painter | the four views as millimetre geometry, then a painter that draws them |
| `dxf/stair_sheet.dart` + `dxf/stair_dxf.dart` | 1831 + 373 | one A3 sheet as a DXF document: S-09, title block, the four views, the bar marks |
| `report/stair_pdf.dart` | 1033 | the same sheet as a placed A3 landscape page, nothing under 7 pt |

## The screen

**Order matters.** The space comes first, because a stair is built inside a
space: the flight's geometry is solved from the space, not typed over it. Then
the inputs, then the design, then the steel, then the drawings. A tab that
shows a number before the tab that decides it is a screen a reader cannot
follow.

**Refusals are states, not empty tabs.** Two of them, and both name the thing
that failed and the number it failed on:

- the space cannot hold the stair (the limit, and the number against it);
- the materials are not stated (the grade, or the cover, or the exposure
  section of table 4-11, which the crack check refuses without).

A refusal is never a zero, a dash, or a silently missing tab.

**Every number carries its badge.** `StairCheck.tag` is `CODE-VERIFIED` only
where the rule was read at its printed page and recorded in
`docs/clause-readings.md`; everything else is `ARITHMETIC ONLY`. The screen
prints the tag with the row, and the verification tab prints the two numbers the
row compared, so a reader can reproduce the verdict. `unverified` rows read
REVIEW whatever the arithmetic says.

**Two languages, one tree.** Every string comes from a `tpl(en, ar, args)` pair
or the dictionary; the language is the page's, and a row is never half one
language. A number and its unit inside an Arabic sentence are isolated LTR
(`\u2066 … \u2069`) so `0.30 mm` cannot be read as a run of Arabic digits. Both
halves of every pair are rendered and read before the row is called done.

**The drawings are geometry, not paint.** The four views are lists of lines,
arrows and labels in millimetres, so a test can read the direction of the stair
out of the plan, the side view and the elevation and fail when the three
disagree. One geometry, four views.

The four views, and what each is for:

| view | what it answers |
| --- | --- |
| plan | which way the stair goes up, the step numbering, the direction of the steel |
| side view | the slope, the rise, the going, the landing |
| elevation | the flights rising and turning |
| section | the waist, the cover, the bars (one section per flight) |

One piece of geometry that must not be re-derived by eye: the slab's top face is
not the nosing line. The nosings are the outer corners of the steps; the slab's
top face runs through the inner corners, one riser below, parallel to the
nosings. The waist is measured from that line to the soffit, and the top steel
sits just under it.

## The DXF sheet

One sheet, A3, numbered S-09, with a title block that refuses to print empty: a
title block with nothing in it is a drawing nobody can file. The four views and
the bar marks are placed in their own boxes, and each bar mark is on the layer
its element belongs to, so the steel can be turned off and the concrete read.

What the sheet must carry, at minimum: the flight's geometry, the four views,
every bar mark with its diameter, spacing, shape and cut length, the checks'
verdicts with their badges, and the title block. What it must not do: print a
number whose design was refused.

## The PDF

The same sheet as one A3 landscape page. **Placed, not flowed:** heading, plan,
side view, elevation, one section per flight, the bar schedule and the title
block each have their own place on the page, so a longer heading cannot push the
schedule down or the title block off the sheet. Nothing prints below 7 pt,
because 7 pt is 2.5 mm on paper and 2.5 mm is the smallest thing that survives a
site printer.

## What a migration must not lose

1. A refusal is named, with its number, and never rendered as a value.
2. The badge follows the page, and a row that claims a verification the app
   cannot back is worse than one that claims too little.
3. The number on the sheet is the number the engine computed for *this* design:
   no cached value, no default, no re-rounding on the way to the page.
4. The four views come from one geometry, and a test reads them.
5. Both languages are rendered and read before a row is called done: the `tpl`
   pairs are where this work has broken twice (`30.3° deg`, `mm mm`).
