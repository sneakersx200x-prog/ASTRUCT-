# Gaps that are recorded, not forgotten

A gap that lives only in a comment is a gap the next reader finds by accident.
Each entry here is a check the engine cannot make yet, why, and what would make
it possible.

## Beam stirrup spacing: no comparison is possible

The beam design applies `MIN(sCalc, sMax)` before it returns: the spacing it
prints is already the smaller of the one the shear needs and the one the code
allows. A row comparing `sCalc` with `sMax` therefore fails on every beam that
needs less stirrup steel than the maximum permits - 761 mm "against" a 200 mm
cap, on a beam whose stirrups are placed at 200.

A row that always fails is not a check, and a row that always passes is not one
either. What the engine needs first is the two numbers kept apart:

- the spacing the design requires (`sCalc`), and
- the spacing actually applied (`MIN(sCalc, sMax)`).

With both, the row is `applied <= sMax` - a real comparison - and a second row
can report how much of the permitted spacing the design uses. Until then the
beam's checks carry six rows and this one is named here.

## No engine at all: the raft, the combined footing, the stair

The shrinkage and temperature steel has a clause for every element the deck
designs - 6-7-4-3 for a slab on the ground, 6-2-1-2-6 for a suspended one,
6-7-1 item 3 for a footing - and a row for each. Three elements on the list have
nothing to put a row on:

- **the combined footing** - no engine. `FootingsDesign` designs isolated pads
  from the model's columns; two columns sharing one base are not a family it
  knows.
- **the raft** - no engine, for the same reason and on a larger scale.
- **the stair** - `StairResult` exists and is designed on its own page, but the
  stair is not in `ProjectReading` at all, so no check of it reaches the
  verification tab. The shrinkage clause for a stair is the suspended slab's
  (6-2-1-2-6): a stair flight is a slab spanning in one direction.

A row cannot be written for an element that is not designed. These are named
here so that "the shrinkage steel is covered" is not read as covering them.

## The slab's shrinkage mesh is not designed

The row exists and carries the requirement - 210 mm2 a metre on a 140 mm panel
at f_cu 30 and f_y 420 - and the verdict is NOT COMPUTED because the slab's
design places its moment steel and computes no separate shrinkage mesh.

The mesh is additional to the moment steel, never a substitute for it: a mesh
counted as a replacement would take steel out of the section that carries the
moment, and nothing on the page would show it. Designing it means deciding the
bar and the face, which the clause does not: the smallest standard bar that
meets the area at the clause's spacing ceiling is the answer
(`shrinkageBarFor`, tested), and it is Ø8 at 200 for 210 mm2 a metre.
