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

Eleven `NOT COMPUTED` and five `NOT CHECKED BY THE ENGINE`. They are not one
problem: a row that waits on a field is work, a row the code is silent on is a
decision, and a row the engine does not make is a gap in the engine. Mixing
them is how a decision gets re-opened as a task every few weeks.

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
| `slabs/durability_cover` | NOT COMPUTED | Concrete cover against the durability cover required | **NEEDS A CHOICE** - the exposure class is chosen on a cover screen that is not routed |
| `slabs/cover_verdict` | NOT COMPUTED | Cover in place against the greater of durability and fire | **NEEDS A CHOICE** - same: the greater of durability and fire follows from the exposure class |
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
