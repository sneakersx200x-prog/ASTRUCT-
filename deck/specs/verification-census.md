# The verification tab, row by row

The tab's inventory is `specs/verification-rows.json`: 114 rows, each with the
verdict the old app gave it. The counts are the spec's, not a reading of a
screen:

| verdict | rows |
| --- | --- |
| PASS | 90 |
| NOT COMPUTED | 11 |
| NOT CHECKED BY THE ENGINE | 5 |
| NOT APPLICABLE | 3 |
| REVIEW | 3 |
| FAIL | 2 |

## The sixteen that are not a number

Eleven `NOT COMPUTED` and five `NOT CHECKED BY THE ENGINE`.

**«مش محسوب» مش سبب - دي حالة. السبب في عمود تاني.**

A row that waits on a field is work, a row the code is silent on is a decision,
and a row the engine does not make is a gap in the engine. Three different
people fix them. Mixing them is how a decision gets re-opened as a task every
few weeks, and how "eleven rows not computed" gets quoted as one number when it
is four screens, two model gaps, two choices, one silence and five engine
gaps.

| element / id | the spec's verdict | what it needs | state |
| --- | --- | --- | --- |
| `beams/bearing` | NOT COMPUTED | Bearing capacity under the support against the reaction | **NEEDS A SCREEN** - the field exists (`kBeamSupportWidthMm`); there is no beam screen to hold it |
| `beams/flange_transverse_steel` | NOT CHECKED BY THE ENGINE | Transverse top steel in the flange: 0.30 % at 200 mm | **ENGINE GAP** - the engine does not make the row |
| `walls/lateral_restraint_2_5` | NOT CHECKED BY THE ENGINE | The 2.5 % that lets the wall count as restrained | **ENGINE GAP** - the engine does not make the row |
| `stairs/stair_12` | NOT COMPUTED | Landing bars anchored into their support | **NEEDS A SCREEN** - the support width at the landing is an input of a stair screen that does not exist |
| `stairs/stair_13` | NOT COMPUTED | Beam at the landing level | **NEEDS THE MODEL** - the support at the landing level is a beam or a wall in the model; no way to add it |
| `pile_caps/pile_capacity` | NOT COMPUTED | PILE CAPACITY | **CLOSED TODAY** - the cap screen now holds the service load (`kCapServiceLoadKN`); the row computes when he enters it |
| `pile_caps/pile_in_uplift` | NOT COMPUTED | PILE IN UPLIFT | **CLOSED TODAY** - same field; the row is not applicable when every pile is in compression, and reads the uplift when one is not |
| `pile_caps/strut_and_tie` | NOT COMPUTED | الشديلة STRUT AND TIE | **CLOSED AS A DECISION** - the code prints no strut or node stress limit: no input settles it, see specs/silent-clauses.md |
| `ribbed/bearing` | NOT COMPUTED | Bearing length | **NEEDS A SCREEN** - no ribbed slab screen |
| `waffle/bearing` | NOT COMPUTED | Bearing length | **NEEDS A SCREEN** - no waffle screen |
| `slabs/durability_cover` | NOT COMPUTED | Concrete cover against the durability cover required | **WIRED TODAY** - the project's cover card already holds it; the slab screen now passes it |
| `slabs/cover_verdict` | NOT COMPUTED | Cover in place against the greater of durability and fire | **WIRED TODAY** - the comparison is made once the card's durability leg reaches the engine |
| `slabs/spacing_ceiling` | NOT CHECKED BY THE ENGINE | Slab bar spacing ceiling | **ENGINE GAP** - the app holds a 250 mm cap where the clause prints 200 |
| `portal_frame/joint_c` | NOT COMPUTED | (ج) Sum of the column capacities against 1.2 times the beams | **NEEDS THE MODEL** - the column above the joint is not in the model |
| `panelled/b1_steel_min` | NOT CHECKED BY THE ENGINE | B1, short direction - minimum tensile steel | **ENGINE GAP** - flexure alone, nothing compared against mu_min |
| `panelled/b2_steel_min` | NOT CHECKED BY THE ENGINE | B2, long direction - minimum tensile steel | **ENGINE GAP** - same, long direction |

## What changed today

The cap's two service rows were waiting on a field that the engine already
declared and the screen did not have. With it, a cap carrying 5000 kN on nine
piles reads 555.6 kN a pile against the 1500 kN allowable and the row is within
its limit; the uplift row reads not applicable because the least loaded pile is
still in compression.

So of the eleven `NOT COMPUTED`: two are closed, one is closed as a decision,
and eight wait on something that does not exist yet - four on screens, two on
the model, two on a cover choice.

## The two rows that fail

`beams/fire_cover` and `slabs/fire_cover`, both against cl 2-4-4-3-2, tables
2-26 (p.2-37) and 2-25 (pp.2-38 and 2-39).

**They are not failing tests.** They are the workbook's own numbers run through
the cover comparison: the cover in place against the cover the fire period
requires, with plaster counted at the equivalent the note on p.2-41 allows. A
FAIL there says the section as drawn does not reach its fire period.

What the tree can state:

- the slab's required cover comes from `slab_engine.dart`, `requiredCover`:
  20/25/30/40/50 mm by band for the first aggregate type and 20/20/25/30/40 for
  the second, so at two hours it is **25 mm** for one and **30 mm** for the
  other. The FAIL says the slab's cover is under it.
- the beam's comes from `cover_inputs.dart`, the width bands of table 2-26: 120,
  180 and 250 and up, with the 120 band printing a dash at two hours - no cover
  reaches two hours at that width. Where the band is 120, or 180 on a simply
  supported beam, the row fails by the table and not by a number.

What the tree cannot state: the cover in place. It is ar6's `Inputs!C1886`, and
the workbook is not in this repository. The comparison is recorded; the two
numbers are the sheet's.

In the deck today the slab's cover verdict cannot print that FAIL: with no
exposure class the durability leg is unknown, so `governingCover` is null and
the row reads REVIEW. That is the same missing choice that puts
`slabs/durability_cover` and `slabs/cover_verdict` in the list above.

## What the model is missing

- `stairs/stair_13` - the support at the landing level. The clause wants a beam
  or a wall there even where the flat slab at that level carries no stair load,
  and the model has no element that says which. The row's own words: "no
  support at the landing level is stated. It has to be a beam or a wall".
- `portal_frame/joint_c` - the column above the joint. The clause adds the two
  column capacities at a joint and the model's storeys stop at the top one, so
  there is no column above the roof joint to add. The row's own words: "the
  column above the joint is not in the model, so the sum of the column
  capacities at the joint is not computed".

Both are model gaps, not check gaps: the check is written and waits on geometry
the model cannot hold yet.

## The cover in place is a field that exists, in two places

`lib/engine/input/covers/cover_inputs.dart` holds the cover used per element -
`slabMm`, `beamMm`, `columnMm`, `footingMm` - with the plaster equivalent, the
aggregate type, the fire period and the exposure class, and `CoverForElement`
computes the governing value itself (`governingCoverMm` = the greater of the
fire and durability minimums). It is fed from the project by
`coverInputs(ProjectInputs)`, and the beams and the stairs already read it.

`slab_engine.dart` carries a second cover chain of its own: `requiredCover`
from the fire band, `durabilityCoverMm` optional, `governingCover` the greater
of the two. Its durability leg was never handed over, so the verdict read
REVIEW on a project that had chosen its exposure class.

Two homes for one number is the pattern that put three homes on the slab's
thickness. This one is wired, not merged: the slab screen now passes the card's
durability value, and the row makes its comparison. Merging the two chains is a
separate decision, and it is recorded here rather than taken.

## The absolute number the plate kernel has not got

The plate kernel's tests assert relations - the parts sum to their own total,
the counts agree with the flights, a refused stair prints its reason - and the
rule this work is held to also asks for one absolute number taken from the
workbook, not from the code.

That number cannot be taken today. **The workbook's rows are not in the tree:**
what the app carries is the schedule's totals, not the per-cell rows, and the
export named for this check (`beam_bars_rows-1d9e4d2a.csv`) came from an older
session and is not on disk - it was looked for in the downloads folder, the
scratch directory, the working trees and the attachment records, and no row was
found in any of them.

So the absolute check is **not possible now**. It is stated here rather than
left open as if it were about to finish, and it is not closed as if it had been
made. What closes it: one readable row from the workbook's bar table - member
mark, bar, count, length - set beside the schedule's own line for the same
member, with both numbers printed in the failure message when they disagree.
