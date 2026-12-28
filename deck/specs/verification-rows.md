# Verification rows — the content, not the screen

Every check the engine makes on an element, with the clause and the page it
stands on, and — for a row that could not be computed — the field that fills
it. This file is the source of truth for what a verification tab shows; a
screen renders it and does not invent a row of its own.

Ported from the old app at `30a64b72` (repo `Rc-design-suite`), where the
rows were read out of the engines and rendered by `verification_tab.dart`.
The tab is not ported: the rows are.

**Counts.** 122 rows over 13 elements: 97 PASS · 2 FAIL · 3 REVIEW · 12 NOT COMPUTED · 5 NOT CHECKED BY THE ENGINE · 3 NOT APPLICABLE

**The rule.** No row is written by hand. A row exists because an engine
computes it or because the engine says it does not; a row that could not be
computed names the field that would compute it, and a row whose input no
screen holds says so instead of promising a field that is not there.

## Rules that came with the rows

**The column load a footing is designed on** (old `LoadChain.columnLoadAt`,
new `BuildingChain.baseLoadOf`):

```
load = (sum of the edges arriving at the column, excluding the self-weight
        link) x floors + the column's own weight once
```

The self weight is a total for the column's whole length, not a per-floor
share: multiplying it by the floors charges the column's weight to the
building once per storey, and printed 1187.9 kN where the chain gives 766.4 kN
for the same column.

**A column has a length before any footing is designed** only if the chain
starts from a thickness. The engine's own `FootingConfig.assumedThicknessM`
(600 mm) is that thickness; without it the length is null, the self weight
drops out, and every footing is seeded short by exactly that weight (1260.75
kN over twelve columns on the 5-storey fixture).

**Anchorage does not set the footing thickness.** cl. 6-7-1 (p.6-69) sizes the
pad on 300 mm, the column section, punching and shear; cl. 4-2-5-1 (ج) sizes
the BAR. A footing made thicker to satisfy a dowel's development length is one
clause applied to the subject of another, and the answer to a short embedment
is a bent dowel with its tail stated, not a deeper pad. On the 5-storey
fixture the right thickness is **550 mm** (punching 440 + cover 50 + bar 24,
rounded up to the 50 mm step); **714 mm** is 40 x 16 + 50 + 24, the dowel's
development length promoted to a thickness floor.

## The rows

### beams (10 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Sagging moment capacity at midspan | PASS | Eq 4-1 | 4-4 | CODE | — |
| 2 | Hogging moment capacity at the top face | NOT APPLICABLE | Eq 4-1 | 4-4 | CODE | — |
| 3 | Shear stress ceiling of the section | PASS | Eq 4-27 on p.4-18 | _not read_ | CODE | — |
| 4 | Smallest stirrup spacing a site can build | PASS | the app's buildability floor, not a clause of the code | _not read_ | CALCULATION | — |
| 5 | Largest stirrup spacing the minimum shear reinforcement allows | PASS | 4-2-2-1-6 | 4-22 | CODE | — |
| 6 | Unbraced length against its clause limit | PASS | 6-3-1-7 | 6-38 | CODE | — |
| 7 | Bearing capacity under the support against the reaction | NOT COMPUTED | 4-2-4-1 | 4-49 | CODE | No field in ar6: the beam screen holds no support-width field, so this check waits on it. The deck has one - beam/supportWidthMm, in mm - and when it is empty the column's width stands in as a stated assumption held in REVIEW, never as a PASS. |
| 8 | Concrete cover against the fire cover required | FAIL | 2-4-4-3-2-2, Table 2-26 | 2-37 | CODE | Why it failed: the cover in place is less than the fire cover the table requires. |
| 9 | Tensile steel area against its minimum | PASS | 4-2-1-2-ح | 4-10 | CODE | — |
| 10 | Transverse top steel in the flange: 0.30 % at 200 mm | NOT CHECKED BY THE ENGINE | 6-3-1-9 item 2 | 6-39 | CODE | — |

### columns (18 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Axial capacity | PASS | Eq 4-12-a | 4-11 | CODE | — |
| 2 | Moment in X after the biaxial factor | PASS | Eq 6-44 on p.6-52, Table 6-12-a on p.6-51 | _not read_ | CODE | — |
| 3 | Moment in Y after the biaxial factor | PASS | Eq 6-44 on p.6-52, Table 6-12-a on p.6-51 | _not read_ | CODE | — |
| 4 | Longitudinal steel, minimum | PASS | 6-4-7-أ | 6-55 | CODE | — |
| 5 | Longitudinal steel ratio, ceiling | PASS | 6-4-7-ب | 6-55 | CODE | — |
| 6 | Slenderness | PASS | Table 6-7, p.6-43 | _not read_ | CODE | — |
| 7 | Axial capacity | PASS | Eq 4-12-a | 4-11 | CODE | — |
| 8 | Moment in X after the biaxial factor | PASS | Eq 6-44 on p.6-52, Table 6-12-a on p.6-51 | _not read_ | CODE | — |
| 9 | Moment in Y after the biaxial factor | PASS | Eq 6-44 on p.6-52, Table 6-12-a on p.6-51 | _not read_ | CODE | — |
| 10 | Longitudinal steel, minimum | PASS | 6-4-7-أ | 6-55 | CODE | — |
| 11 | Longitudinal steel ratio, ceiling | PASS | 6-4-7-ب | 6-55 | CODE | — |
| 12 | Slenderness | PASS | Table 6-7, p.6-43 | _not read_ | CODE | — |
| 13 | Axial capacity | PASS | Eq 4-12-a | 4-11 | CODE | — |
| 14 | Moment in X after the biaxial factor | PASS | Eq 6-44 on p.6-52, Table 6-12-a on p.6-51 | _not read_ | CODE | — |
| 15 | Moment in Y after the biaxial factor | PASS | Eq 6-44 on p.6-52, Table 6-12-a on p.6-51 | _not read_ | CODE | — |
| 16 | Longitudinal steel, minimum | PASS | 6-4-7-أ | 6-55 | CODE | — |
| 17 | Longitudinal steel ratio, ceiling | PASS | 6-4-7-ب | 6-55 | CODE | — |
| 18 | Slenderness | PASS | Table 6-7, p.6-43 | _not read_ | CODE | — |
| 11 | Bar layers in the web, on the cover the beam was designed with | PASS | 2-4-4-3-2-1 sets the cover the section is built at | 2-38, 2-39 | CALCULATION | — |

### slabs (5 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Minimum slab steel | REVIEW | 6-2-1-2-3 item 1 | 6-6 | CODE | Why it is under review: the clause is applied in part - the percentage follows the steel type, and the app takes the type from fy instead of the bar class. |
| 2 | Concrete cover against the fire cover required | FAIL | 2-4-4-3-2-1, Table 2-25 | 2-38, 2-39 | CODE | Why it failed: the cover in place is less than the fire cover the table requires. |
| 3 | Concrete cover against the durability cover required | NOT COMPUTED | Tables 2-1 to 2-3 | 2-1 to 2-5 | CODE | To compute it: choose the exposure class on the cover screen; the durability cover follows from it. |
| 4 | Cover in place against the greater of durability and fire | NOT COMPUTED | 2-4-4-3-2-1, Table 2-25 | 2-38, 2-39 | CODE | To compute it: choose the exposure class on the cover screen; the verdict compares the greater of durability and fire. |
| 5 | Slab bar spacing ceiling | NOT CHECKED BY THE ENGINE | 6-2-1-3-4 | 6-9 | CODE | — |
| 6 | Top mesh above 160 mm | NOT COMPUTED | 6-2-1-2-3 item 9 | 6-7 | CODE | No field: the mesh's bar line has no input on the slab screen yet, so nothing is compared and the verdict is cannotBeChecked with that reason named. |
| 7 | Bottom steel reaching the support against a third of the mid-span positive | PASS | 6-2-1-2-3 item 5 | 6-7 | CODE | — |
| 8 | Half the main steel curtailed at a fifth of the clear span | PASS | 6-2-1-2-3 item 3 | 6-7 | CODE | — |
| 9 | Bars run past their tension zone by the bond length of 4-2-5 | PASS | 6-2-1-2-3 item 2 | 6-7 | CODE | — |
| 10 | Smallest main bar diameter | PASS | 6-2-1-2-3 item 8 | 6-7 | CODE | — |
| 11 | Welded mesh at the support is judged by the same third | PASS | 6-2-1-2-3 item 6 | 6-7 | CODE | — |
| 12 | Support moments take the 0.75 only where the clause allows a reduction | PASS | 6-2-1-2-3 item 8 | 6-6 | CODE | — |

### stairs (19 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Waist thickness against the minimum | PASS | the one-way slab rule applied to a stair: the 2025 print has no stair design clause | _not read_ | CALCULATION | — |
| 2 | Riser, maximum | PASS | Egyptian Building Code 119/2008, art. 100 (secondary copy: the 119/2008 text held here came from two web sources, not the official gazette) | _not read_ | CALCULATION | — |
| 3 | Going, minimum | PASS | Egyptian Building Code 119/2008, art. 100 (secondary copy: the 119/2008 text held here came from two web sources, not the official gazette) | _not read_ | CALCULATION | — |
| 4 | Comfort relation 2R + T | PASS | Practice (2R + T), no code clause | _not read_ | CALCULATION | — |
| 5 | Risers in one flight | PASS | Egyptian Building Code 119/2008, art. 100 (secondary copy: the 119/2008 text held here came from two web sources, not the official gazette) | _not read_ | CALCULATION | — |
| 6 | Riser, minimum | PASS | Practice, lower bound on a riser | _not read_ | CALCULATION | — |
| 7 | Going, maximum | PASS | Practice, upper bound on a going | _not read_ | CALCULATION | — |
| 8 | Main steel provided against required | PASS | 6-2-1-1-1 to 6-2-1-3 | _not read_ | CALCULATION | — |
| 9 | Main bar spacing | PASS | 6-2-1-3 item 4 | _not read_ | CALCULATION | — |
| 10 | Hogging steel provided against required | PASS | 6-2-1-3 item 5, placed at the top face | _not read_ | CALCULATION | — |
| 11 | Distribution steel | PASS | 6-2-1-2-3 item 7 | 6-7 | CALCULATION | — |
| 12 | Clear height between stacked flights | PASS | Egyptian Building Code 119/2008, art. 100 | _not read_ | CALCULATION | — |
| 13 | Landing top steel over the flight edge | PASS | engineering judgement: the landing edge is a support, so the moment there is negative | _not read_ | CALCULATION | — |
| 14 | Landing bars anchored into their support | NOT COMPUTED | Eq 4-66 (4-50): Ld is developed from the support face. gamma_s 1.15 · gamma_c 1.50 - ECP p.3-5, Eq 3-15 | _not read_ | CODE | To compute it: fill the support width at the landing in the stair screen, in its inputs. |
| 15 | Beam at the landing level | NOT COMPUTED | Reference pp.200, 202: a beam at floor level carries the stair even where the flat slab beside it needs none. Practice - ECP 2025 has no stair chapter | _not read_ | CALCULATION | To compute it: the support at the landing level is a beam or a wall in the model - add it on the model screen, on the beam lines, and this row computes. |
| 16 | Anchorage into the landing | PASS | Eq 4-66 (4-50), minimum item ج (4-51). gamma_s 1.15 · gamma_c 1.50 - ECP p.3-5, Eq 3-15 | _not read_ | CODE | — |
| 17 | Crank fits inside the waist | PASS | printed 4-52: D = 6 phi for a high-grade bar up to 25 mm, 4 phi at a 240 grade, 8 phi from 25 mm | _not read_ | CALCULATION | — |
| 18 | Drop at the bottom landing | NOT APPLICABLE | the project: the drop is an architectural dimension | _not read_ | CALCULATION | — |
| 19 | Minimum steel in the flight | PASS | 6-2-1-2-3 | 6-6 | CODE | — |

### footings (6 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Soil pressure under the footing | PASS | 6-7-1 item 1 | 6-69 | CODE | — |
| 2 | Load eccentricity against the section kern | PASS | statics: a tension face is a footing that has lifted off the soil | _not read_ | CALCULATION | — |
| 3 | Footing thickness against the depth required | PASS | 6-7-1 item 5 | 6-69 | CODE | — |
| 4 | Column dowel anchorage in the footing | PASS | 4-2-5-1, Eq 4-66, Table 4-9 | 4-50 / 4-53 | CODE | — |
| 5 | Minimum tensile steel | PASS | 6-7-1 | 6-69 | CODE | — |
| 6 | Shrinkage and temperature steel, secondary direction | PASS | 6-7-1 item 3 | 6-69 | CODE | — |

### combined_footings (7 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Maximum soil pressure | PASS | 6-7-1 item 1 | 6-69 | CODE | — |
| 2 | Rigidity criterion | PASS | 6-7-3-1, 6-7-3-2 | 6-73, 6-74 | CODE | — |
| 3 | Shear in the longitudinal direction | PASS | 4-2-2-2, Eq 4-29 / 4-30 | 4-19 / 4-21 | CODE | — |
| 4 | Shear in the transverse direction | PASS | 4-2-2-2, Eq 4-29 / 4-30 | 4-19 / 4-21 | CODE | — |
| 5 | Punching shear | PASS | 4-2-2-3 | 4-28 | CODE | — |
| 6 | Flexural steel required against adopted | PASS | Eq 4-1 | 4-4 | CODE | — |
| 7 | Minimum tensile steel | PASS | 6-7-1 | 6-69 | CODE | — |

### pile_caps (14 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | PILE CAPACITY | NOT COMPUTED | 6-7-2-3-1 on p.6-71 | _not read_ | CODE | No field in ar6: the pile cap screen holds Pu only and no service load, so this check waits on it. The deck has one - pileCap/serviceLoadKN, in kN - and the row computes the moment it is entered. |
| 2 | PILE IN UPLIFT | NOT COMPUTED | 6-7-5-1-3 on p.6-74 | _not read_ | CODE | No field in ar6: the pile cap screen holds no service load, and uplift is a service phenomenon, so this check waits on it. The deck has one - pileCap/serviceLoadKN, in kN - and the row computes the moment it is entered. |
| 3 | PUNCHING AT COLUMN | PASS | 4-2-2-3 on p.4-28 | _not read_ | CODE | — |
| 4 | PUNCHING AT PILE | PASS | 4-2-2-3 on p.4-28 | _not read_ | CODE | — |
| 5 | ONE-WAY SHEAR | PASS | 4-2-2-2 on p.4-19 | _not read_ | CODE | — |
| 6 | FLEXURE X | PASS | 4-1 on p.4-4 | _not read_ | CODE | — |
| 7 | FLEXURE Y | PASS | 4-1 on p.4-4 | _not read_ | CODE | — |
| 8 | CLEAR SPACING | PASS | 7-3-3-1 on p.7-6 | _not read_ | CODE | — |
| 9 | CRACK WIDTH | PASS | 4-2-3-4 on p.4-70 | _not read_ | CODE | — |
| 10 | BEARING | PASS | 4-2-4-1 on p.4-49 | _not read_ | CODE | — |
| 11 | الربط ANCHORAGE | PASS | 4-2-5-1 on p.4-50 | _not read_ | CODE | — |
| 12 | الشديلة STRUT AND TIE | NOT COMPUTED | 6-7-2-4 on p.6-73 | _not read_ | CODE | No field: the code prints no strut or node stress limit and no input settles it, so this row stays not computed. |
| 13 | تباعد الخوازيق PILE SPACING | PASS | 6-7-2-3-4 on p.6-72 | _not read_ | CODE | — |
| 14 | Minimum tensile steel | PASS | 6-7-1 | 6-69 | CODE | — |

### walls (13 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Wall slenderness | PASS | 6-5-2-1-1-ج on p.6-58, Table 6-13 on p.6-59 | _not read_ | CODE | — |
| 2 | Axial capacity | PASS | Eq 6-56, p.6-61 | _not read_ | CODE | — |
| 3 | Moment path as a column section | REVIEW | 6-5-2-1-1 on p.6-58, Eq 6-38 on p.6-46 | _not read_ | CODE | Why it is under review: the verdict is the engine's own sentence about the moment path, not a comparison of two numbers, so it reads as a review and not as a pass. |
| 4 | Maximum vertical steel | PASS | 6-5-2-2-1, p.6-61 | _not read_ | CODE | — |
| 5 | Bar arrangement and spacing | PASS | the app's own arrangement rules, printed on the wall sheet | _not read_ | CALCULATION | — |
| 6 | Minimum vertical steel | PASS | 6-5-2-1 | 6-61 | CODE | — |
| 7 | Vertical distributed steel - the greater of 6-5 and the seismic floor | PASS | 6-8-3-3-1 (أ) | 6-91 | CODE | — |
| 8 | Vertical bar diameter | NOT COMPUTED | 6-8-3-3-1 (ب) | 6-91 | CODE | To compute it: fill the vertical bar diameter in the walls screen, in the wall editor. |
| 9 | Vertical bar spacing | NOT COMPUTED | 6-8-3-3-1 (ب) | 6-91 | CODE | To compute it: fill the vertical spacing in the walls screen, in the wall editor. |
| 10 | Horizontal bar diameter | NOT COMPUTED | 6-8-3-3-2 (ب) | 6-91 | CODE | To compute it: fill the horizontal bar diameter in the walls screen, in the wall editor. |
| 11 | Horizontal bar spacing | NOT COMPUTED | 6-8-3-3-2 (ب) | 6-91 | CODE | To compute it: fill the horizontal spacing in the walls screen, in the wall editor. |
| 12 | Ties linking the vertical and horizontal steel | NOT APPLICABLE | 6-8-3-3-2 (ج) | 6-91 | CODE | — |
| 13 | The 2.5 % that lets the wall count as restrained | NOT CHECKED BY THE ENGINE | 6-5-1 item 3 | 6-58 | CODE | — |

### ribbed (4 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Dimensional limits of the ribs and the topping | PASS | 6-2-2-1 on p.6-14 | _not read_ | CODE | — |
| 2 | Bearing length | NOT COMPUTED | 6-2-2-4 on p.6-15 | _not read_ | CODE | To compute it: fill Bearing mm in the ribbed slab screen, in its inputs. |
| 3 | The rib moment and what the section can carry | PASS | Eq 4-1 on p.4-4 | _not read_ | CODE | — |
| 4 | Minimum rib steel | PASS | 6-2-1-2-3 on p.6-6, note 1 of 4-2-1-2-ح on p.4-10 | 6-6, 4-10 | CODE | — |

### waffle (4 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Dimensional limits of the ribs and the topping | PASS | 6-2-3 on p.6-15 and p.6-16 | _not read_ | CODE | — |
| 2 | Bearing length | NOT COMPUTED | 6-2-2-4 on p.6-15 | _not read_ | CODE | To compute it: fill Bearing mm in the waffle screen, in its inputs. |
| 3 | The rib moment and what the section can carry | PASS | Eq 4-1 on p.4-4 | _not read_ | CODE | — |
| 4 | Minimum rib steel | PASS | 6-2-1-2-3 on p.6-6, note 1 of 4-2-1-2-ح on p.4-10 | 6-6, 4-10 | CODE | — |

### panelled (4 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | B1, short direction - shear stress ceiling | PASS | Eq 4-27 on p.4-18 | _not read_ | CODE | — |
| 2 | B1, short direction - minimum tensile steel | NOT CHECKED BY THE ENGINE | 4-2-1-2-ح | 4-10 | CODE | — |
| 3 | B2, long direction - shear stress ceiling | PASS | Eq 4-27 on p.4-18 | _not read_ | CODE | — |
| 4 | B2, long direction - minimum tensile steel | NOT CHECKED BY THE ENGINE | 4-2-1-2-ح | 4-10 | CODE | — |

### punching (4 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | Punching stress against the concrete resistance | PASS | 4-2-2-3 item 4 on p.4-27, Eq 4-45 and Eq 4-46 on pp.4-27 to 4-28 | _not read_ | CODE | — |
| 2 | The ceiling on the resistance | PASS | Eq 4-46-c on p.4-28 | _not read_ | CODE | — |
| 3 | Moment transfer - simplified, Eq 6-25 | REVIEW | Eq 6-25 (moment transfer). The equation is in the app; its printed page has not been read, so no page is cited here. | _not read_ | CALCULATION | Why it is under review: the printed page of Eq 6-25 has not been read, so the reference is unverified and the row does not take a pass. |
| 4 | The exact method, 6-2-5-6 | PASS | 6-2-5-6 (the exact method). The clause is named on the screen; its printed page has not been read, so no page is cited here. | _not read_ | CALCULATION | — |

### portal_frame (6 rows)

| # | check | verdict | clause | page | evidence | if not computed |
|---|---|---|---|---|---|---|
| 1 | (أ) Least side of the column section | PASS | 6-8-2-3-2 | 6-87 | CODE | — |
| 2 | (أ) Ratio of the least side to the greatest | PASS | 6-8-2-3-2 | 6-87 | CODE | — |
| 3 | (ب) Column depth along the beam against twenty bar diameters | PASS | 6-8-2-3-2 | 6-87 | CODE | — |
| 4 | (ج) Sum of the column capacities against 1.2 times the beams' | NOT COMPUTED | 6-8-2-3-2 | 6-87 | CODE | To compute it: the column above the joint has to be in the model - add it on the model screen, in its storeys and columns. |
| 5 | Joint shear, Eq 6-58 | PASS | Eq 6-58 on p.6-66 | _not read_ | CODE | — |
| 6 | The column on its interaction diagram | PASS | the app's own strain-compatibility interaction diagram, printed on the frame sheet | _not read_ | CALCULATION | — |

