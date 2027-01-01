# The 66 rows whose direction is not written down

Every `Check(` in `lib/engine` that takes the constructor's default `atMost`
(a floor). The gate found 13 of them - rows that say `pass` beside a ratio
above 1. The other 53 are wrong in the same way and invisible, because the
gate only looks at rows whose verdict is `pass`.

Measured at `571174787ae5` with `atMost` made required: the compiler lists
exactly these 66, which matches a hand count of the same tree.

**Nothing here is decided.** The direction is the engine owner's call: the
question is not "ceiling or floor", it is "which number does the clause ask
for, and which number do we have".

| file | line | row | value | limit |
|---|---|---|---|---|
| `design/beam/beam_checks.dart` | 281 | Moment capacity | `design.design.muCarriedKNm` | `design.design.muKNm` |
| `design/beam/beam_checks.dart` | 354 | Balanced limit | `design.design.muLimKNm` | `design.design.muKNm` |
| `design/beam/beam_deflection_for_line.dart` | 244 | (no name) | `-` | `-` |
| `design/beam/beam_deflection_for_line.dart` | 262 | (no name) | `-` | `-` |
| `design/beam/corbel_engine.dart` | 249 | Main steel A_s | `as` | `null` |
| `design/beam/corbel_engine.dart` | 273 | Steel ratio mu | `ratio` | `minRatio` |
| `design/beam/corbel_engine.dart` | 285 | Horizontal closed stirrups A_h | `ah` | `null` |
| `design/beam/corbel_engine.dart` | 307 | Side steel | `null` | `null` |
| `design/beam/deep_beam_engine.dart` | 441 | The beam is deep | `spanToDepth` | `limit` |
| `design/beam/deep_beam_engine.dart` | 495 | Shear the steel has to carry | `qsu` | `null` |
| `design/beam/deep_beam_engine.dart` | 524 | The grade the minimum web steel is taken for | `fy > 0 ? fy : null` | `null` |
| `design/beam/deep_beam_engine.dart` | 546 | Vertical web steel A_v/s_v | `vertical.requiredPerMm` | `null` |
| `design/beam/deep_beam_engine.dart` | 566 | Horizontal web steel A_h/s_h | `horizontal.requiredPerMm` | `null` |
| `design/beam/panelled_beams.dart` | 553 | Stirrup legs cover the bar layer | `barsPerLayer.toDouble()` | `stirrupLegs` |
| `design/foundation/combined_footing_rigidity.dart` | 110 | Relative stiffness K_r | `kr` | `kRigidStiffnessFloor` |
| `design/foundation/combined_footing_rigidity.dart` | 143 | The footing is treated as | `null` | `null` |
| `design/foundation/fence_pad_engine.dart` | 143 | Plain-concrete layer | `null` | `null` |
| `design/foundation/footing_seismic.dart` | 144 | (no name) | `-` | `-` |
| `design/foundation/footing_seismic.dart` | 288 | Sliding at the footing, 8-8-2-4 | `-` | `-` |
| `design/foundation/footing_seismic.dart` | 296 | Overturning at the footing, 8-8-2-4 | `-` | `-` |
| `design/foundation/footing_seismic.dart` | 340 | (no name) | `capacity` | `demand` |
| `design/foundation/pile_cap_checks.dart` | 45 | (no name) | `row.demand` | `row.capacity` |
| `design/misc/water_section_engine.dart` | 118 | Minimum steel of sections 3 and 4 | `providedSteelRatioPercent` | `rhoMin` |
| `design/shrinkage/shrinkage_steel.dart` | 447 | Shrinkage and temperature steel | `-` | `-` |
| `design/slab/flat_slab.dart` | 127 | (no name) | `value` | `limit` |
| `design/slab/slab_clause_checks.dart` | 180 | (no name) | `atSupportsMm2PerM` | `third` |
| `design/slab/slab_clause_checks.dart` | 549 | Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3 | `-` | `-` |
| `design/slab/slab_clause_checks.dart` | 568 | Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3 | `-` | `the row's unit is millimetres and this b` |
| `design/slab/slab_clause_checks.dart` | 619 | Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3 | `cutFromSupportFaceMm` | `fifth` |
| `design/slab/slab_clause_checks.dart` | 714 | Bar extension past the tension zone, item 2 of 6-2-1-2-3 | `-` | `lap` |
| `design/slab/slab_clause_checks.dart` | 750 | Bar extension past the tension zone, item 2 of 6-2-1-2-3 | `extensionBeyondTensionZoneMm` | `lap` |
| `design/slab/slab_clause_checks.dart` | 798 | Smallest main bar diameter, item 8 of 6-2-1-2-3 | `-` | `-` |
| `design/slab/slab_clause_checks.dart` | 817 | Smallest main bar diameter, item 8 of 6-2-1-2-3 | `barMm` | `floor` |
| `design/slab/slab_clause_checks.dart` | 861 | Welded mesh route, item 6 of 6-2-1-2-3 | `-` | `-` |
| `design/slab/slab_clause_checks.dart` | 876 | Welded mesh route, item 6 of 6-2-1-2-3 | `atSupportsMm2PerM` | `third` |
| `design/slab/slab_clause_checks.dart` | 917 | Minimum steel | `design.asPosShort` | `design.asMinPerMetreMm2` |
| `design/slab/slab_deflection_check.dart` | 108 | (no name) | `-` | `-` |
| `design/slab/slab_deflection_check.dart` | 122 | (no name) | `-` | `-` |
| `design/slab/slab_deflection_check.dart` | 143 | (no name) | `d.deltaTotalMm > 0 ? d.deltaTotalMm : nu` | `-` |
| `design/strut_and_tie/strut_and_tie_engine.dart` | 371 | (no name) | `demand` | `capacity` |
| `design/strut_and_tie/strut_and_tie_engine.dart` | 393 | Strut angle to the member axis | `angleDeg` | `kMinStrutAngleDeg` |
| `design/walls/wall_engine.dart` | 1688 | Minimum vertical steel | `-` | `-` |
| `design/walls/wall_engine.dart` | 1771 | Vertical bar diameter | `effVBar` | `10` |
| `design/walls/wall_engine.dart` | 1817 | Horizontal bar diameter | `effHBar` | `hFloor` |
| `design/walls/wall_engine.dart` | 1918 | Vertical distributed steel, 6-5 and the seismic floor | `asDetailedMm2` | `seismic?.verticalSeismicMm2` |
| `design/walls/wall_engine.dart` | 1967 | Horizontal distributed steel area | `horizontalProvidedPerFace == null` | `-` |
| `design/walls/wall_engine.dart` | 2022 | Ties linking the vertical and horizontal steel | `-` | `-` |
| `design/walls/wall_engine.dart` | 2042 | 0.40 % floor, 6-5-2-2-1 alone | `asDetailedMm2 == null ? null : asDetaile` | `totalVerticalMinMm2` |
| `design/walls/wall_engine.dart` | 2079 | Q_u, the wall\ | `w.qU` | `-` |
| `design/walls/wall_engine.dart` | 2095 | Shear, 6-8-3-5 | `-` | `-` |
| `design/walls/wall_engine.dart` | 2124 | Concentrated vertical steel at the ends and corners | `-` | `-` |
| `design/walls/wall_engine.dart` | 2170 | Concentrated steel at the wall intersections | `-` | `-` |
| `design/walls/wall_engine.dart` | 2215 | Elements outside the seismic-resisting system | `-` | `-` |
| `results/checks_for_model.dart` | 150 | The stair is detailed | `-` | `-` |
| `results/checks_for_model.dart` | 167 | (no name) | `-` | `-` |
| `results/checks_for_model.dart` | 215 | sliding and overturning | `-` | `-` |
| `results/checks_for_model.dart` | 313 | The columns | `-` | `-` |
| `results/checks_for_model.dart` | 397 | The case that governs this column | `-` | `-` |
| `results/checks_for_model.dart` | 434 | The lateral cases | `-` | `-` |
| `results/checks_for_model.dart` | 577 | The frame joints, the clauses of 6-8-2 | `-` | `-` |
| `results/crack_card.dart` | 62 | Crack width | `null` | `null` |
| `results/crack_card.dart` | 93 | Crack width | `null` | `null` |
| `results/crack_card.dart` | 112 | Crack width | `width.wkMm` | `null` |
| `results/crack_card.dart` | 136 | Crack width | `null` | `width.wMaxMm` |
| `results/uplift.dart` | 56 | uplift | `-` | `-` |
| `results/uplift.dart` | 91 | uplift | `-` | `-` |

**66 rows.**

## One row to read before you touch it

`panelled_beams.dart:553` — *Stirrup legs per bar in the layer* — has **both
sides inverted and the inversion cancels**: `value` is the bars in the layer and
`limit` is the legs (the names are the wrong way round for the old convention),
and the row also takes `atMost: false` (a floor), so the printed ratio is
legs over bars. The answer is right for two wrong reasons.

Do not fix one of the two alone: flipping the direction by itself makes the row
go red while it is correct, and swapping the names by itself leaves the direction
wrong. Under `provided`/`requirement` the row is `provided: stirrupLegs`,
`requirement: barsPerLayer`, and the ratio stays 2.0 - the same number, this time
for a reason the row states.
