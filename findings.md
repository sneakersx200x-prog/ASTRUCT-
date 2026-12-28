# Openings and the floors they pierce — plan for the model

Status: plan only. Nothing in this file is implemented beyond what the
"already fixed" section says.

## The fault

`BuildingOpening` carries `fromFloor` and `toFloor` and `covers(floor)`
(`deck/lib/engine/design/model/building_model.dart:213`). Nothing reads it.
The model's geometry has no floor dimension at all, so an opening that starts
at the third floor is applied to every floor, base included:

1. `columns` (`building_model.dart:610`) drops the intersection if any opening
   covers it on *any* floor. A column that stands on floors 1 and 2 and is cut
   away on 3 upwards disappears from the model, and with it its footing.
2. `planAreaM2` (`building_model.dart:582`) subtracts every opening from the
   one floor area.
3. `panels` (`building_model.dart:693`) takes every opening out of the panel
   load on every floor.
4. `slabPart` (`concrete_quantities.dart:222`) subtracts every opening from
   every floor's slab, which its own comment already admits.

Everything else inherits the omission: `modelColumnDesign`
(`column_engine.dart:1835`) designs each column over `config.nFloors`,
`solveLineFrame` (`line_frame.dart:301`) and `buildLineFrame`
(`line_frame.dart:128`) solve `model.floors` storeys with a column at every
support, `frame3ForModel` (`frame3_for_model.dart:88`) builds
`model.floors + 1` levels, and `loadAtBaseOn` multiplies one floor's load by
`floors`.

## Already fixed (the patch this plan travels with)

A beam's supports are the columns that exist, not the grid (`beamLines` builds
the spans of a line between `BeamLine.supports`); a span that crosses a missing
column carries every panel it runs past; the tributary areas are the Voronoi
cells of the columns that exist; the slab over an opening is no longer carried;
the frame, the 3D frame and the column design read a support from the line's
own columns. On his 15 x 12 m plan with a 2 x 2 m opening on the intersection
at (5, 6): tributary 180 -> 176 m2, X2 spans 10 m instead of 5, Y2 spans 12 m,
reaction sum 8004 -> 7918 kN instead of 6856, one footing per column.

That patch keeps the skip rule as it was: an opening removes the column on
every floor. This plan is the change to that rule.

## Why (a) "keep the column" and (b) "solve the floors it stands on" are not separable

The obvious first step - keep the column when the opening does not cover the
base, and refuse the column design by name until the frame knows about floors -
does not work, and the reason is in the code, not in taste:

`footingsForModel` (`footing_engine.dart:1684`) walks `design.locations` and
nothing else. A column in `design.unanalysed` has no location, so it has no
footing, and it is recorded as skipped. Refusing the column therefore removes
the very footing the change exists to restore.

A footing needs an axial and a moment. The moment comes from a frame of the
floors the column stands on. So the column, its load and its footing arrive
together with the band frame, and not before.

## The change

### 1. Bands

The set of columns changes only at an opening's `fromFloor` and at
`toFloor + 1`. So the storeys of a building fall into **bands**: ranges of
floors with one identical set of columns, cut at every opening boundary.

- No openings: one band, the whole building. Nothing about today's numbers
  moves.
- One opening on floors 3 to 5: two bands, 1-2 and 3-5.
- A band is exact, not a simplification: it is the finest partition the
  openings themselves define. Solving per floor would repeat the same frame for
  floors that are identical, which is the same answer at more cost.

`BuildingModel.bands` returns `List<({int fromFloor, int toFloor})>`, derived
from `openings` with `covers()` and nothing else. Do not add a second notion of
"which floors an opening covers": `covers(floor)` is already the one.

### 2. Columns and lines per band

- `ColumnNode` gains `fromFloor` / `toFloor`: the floors it stands on, from the
  same `covers()` test.
- `columnsOn(floor)` filters the intersections with `covers(floor)`; `columns`
  becomes `columnsOn` for the base band plus every column that exists on any
  floor (a column is in the model if it exists somewhere, and its range says
  where).
- `beamLinesOn(floor)` is `beamLines` with `supports` filtered to the columns
  that exist on that floor. The span machinery is already in place: `beamLines`
  builds spans between `supports`, so this is a filter, not a new derivation.
- Tributary cells: `tributaryAreas` per band's column set, less the openings
  that pierce *that* band.

### 3. The frame, per band

One plane frame per (line, band): the band's floors, the band's columns, the
band's spans. The column's moment envelope is the maximum over the bands it
stands in; its base axial is the sum over those bands of the band's floors
times the per-floor reaction. The footing is designed from the base band.

### 4. The beam design, keyed by band

A line whose spans are the same in every band keeps its key: `X2`, as today.
A line whose spans differ gets one key per band: `X2@1-2`, `X2@3-5`.

**Decision (the engineer's, not the implementer's): band keys, not
worst-band.** Designing every band on the worst one overstates the steel, and
the bill of quantities then carries a section that is not in the building - a
wrong number on a purchase list, which is the same fault as a short one and
nobody questions it.

That decision has one hard condition: **the band key has to reach every
consumer in the same change**, or the bill counts one line and the drawing
shows two. The consumers, all keyed by line name today:

- `BuildingModel.beamDepthPerLine` (`building_model.dart:470`)
- `beamPart` and `beamSoffitAreaM2` (`concrete_quantities.dart:249`, `:309`)
- `scheduleForModel` (`schedule_engine.dart:190`)
- `frame3ForModel` (`frame3_for_model.dart:126`)
- the drawings that read `beamDepthPerLine` by line name

Keep `line.name` as the key and add the band to it, so a caller that wants
"the line" reads the unkeyed entry and a caller that wants a floor reads
`name@from-to`. Every consumer above must be taught the keyed form in the same
commit, with a test that the bill's length and the 3D's members agree.

### 5. The areas

`planAreaM2`, `panels` and `slabPart` take the opening out of the floors it
covers, not out of every floor: a band's floor area is the buildable area less
the openings covering that band.

## Tests to write with it

On a 15 x 12 m plan, five floors, a 2 x 2 m opening on the intersection at
(5, 6) **from floor 3 to floor 5**:

- `columns` keeps the column; `fromFloor` is 1, `toFloor` is 2.
- Its base axial is 2/5 of what it is with no opening above (573.6 kN over five
  floors, 229.4 kN over two, at the model's default load).
- It has a footing, and that footing is the one for two floors, not five.
- `beamLinesOn(1)` spans 5 m through that intersection; `beamLinesOn(3)` spans
  10 m past it.
- The bill and the 3D frame agree: every beam key in `beamDepthPerLine` appears
  once in each.
- The same plan with the opening from the ground floor removes the column, as
  today.

## Order of work

1. Bands and `covers()` wired into `columns`, `columnsOn`, `beamLinesOn`.
2. The frame per band; the column's envelope and base axial across the bands.
3. Band keys through the beam design and every consumer in section 4, with the
   bill-and-3D agreement test.
4. The areas in section 5.
5. `flutter test` on the whole engine suite: the full-grid numbers must not
   move (12 columns, 180 m2, 17 beams, depths 450/500/450/650/700/700/650,
   reaction sum 4001.85, beam concrete 45.962 m3).

Steps 1 and 2 are one commit: without the frame, a column that stops above the
base has no design and no footing, which is the fault this removes.

## Implemented: where the code corrected this plan

The plan above is implemented on `band/floor-ranges`, with its tests in
`deck/test/engine/floor_bands_test.dart`. Three places where the code disagreed
with the plan, and the code is what the tests now assert:

1. **The base-load pair is two different numbers, not one scaled.** 573.6 kN is
   `ColumnLocation.reactionKN`, the per-floor reaction the two plane frames hand
   C5 in the full model (573.617 measured). It is not a base load. The model's
   own base load, `loadAtBaseOn`, is the tributary area times the design load
   times the floors: 30 m2 x 12.853 x 5 = 1927.95 kN for C5 at five floors, and
   771.18 kN on the two floors it stands on in the banded model - two fifths,
   which is the arithmetic the plan was reaching for.
2. **The range was dropped at the model's door.** `BuildingModel.openings` was
   `List<List<SitePoint>>`: the polygon arrived and the floors did not, which is
   why `BuildingOpening.covers` had no caller. The field is
   `List<BuildingOpening>` now.
3. **A column is matched by its grid indices, not by its id.** The ids are
   assigned to the intersections that survive on some floor, so removing a
   column on every floor renumbers the ones after it - as it always did. The
   test that the hole from the ground still removes C5 matches `(i, j)`.

## Fixed in the same branch: the frame's beam self weight

`computeFrameLoads` weighed every line on `model.beamDepthM` - the deepest line
in the building - and on the full depth, so the slab over the beam was counted
in the panel and again in the beam. Two faults in one number:

- the depth is now the line's own, from `beamDepthPerLine[line.name]`, with the
  provisional depth only for a line that has no design yet - and that line is
  named in `FrameLoadResult.provisionalSelfWeightLines` and flagged on its
  `FrameLoadLine`, so a provisional weight is never read as the beam's own;
- the weight is the concrete below the slab: `25 x b x (depth - slab thickness)`.

His 15 x 12 m plan, 250 mm wide, 140 mm slab, per floor:

  X1, X3  450 mm: 1.9375 kN/m   X2  500 mm: 2.25 kN/m
  Y1, Y4  650 mm: 3.1875 kN/m   Y2, Y3 700 mm: 3.5 kN/m
  total 252.375 kN   (was 4.375 x 93 = 406.875, one depth for all seven lines)

The sections and the bill do not move: `designBeamLineWithLoads` already
weighed each line's own net section, and `spanLoads` takes only the live part
from this screen. What moves is the frame-load screen's self weight and its
`appliedTotalKN`, by 154.5 kN per floor before factors.

The 550 mm that X2@1-2 first designed to was a third, separate fault the bands
exposed: `designBeamLineWithLoads` and `flangeWidthsFor` parsed the line's axis
and index off `line.name`, so `X2@1-2` read as index 1 - the exterior line - and
carried 11.024 kN/m of wall it does not have. Both read `plainName` now, and
X2@1-2 designs to 500, the section the same three 5 m bays get in the full
model.
