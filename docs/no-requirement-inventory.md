# The 41 rows with no requirement

Every `Check(` in `lib/engine` that takes the constructor's default direction and
states no `limit`: there is no number the clause asks for in the row. None of
them prints `pass` - checked, 0 of 41 - so no row here approves anything.

The question each row asks is not "ceiling or floor". It is whether the row is
a check at all: a value the page prints (`Side steel`, `Shear the steel has to
carry`) is not a comparison, and a row that reads like a check without a
requirement is a shape that promises a verdict it cannot give.

**Nothing here is decided.**

| file | line | row | value | verdict |
|---|---|---|---|---|
| `design/beam/beam_deflection_for_line.dart` | 244 | (no name) | `-` | `CheckVerdict.notComputed` |
| `design/beam/beam_deflection_for_line.dart` | 262 | (no name) | `-` | `CheckVerdict.notComputed` |
| `design/beam/corbel_engine.dart` | 249 | Main steel A_s | `as` | `as.isFinite ? CheckVerdict.review : CheckVer` |
| `design/beam/corbel_engine.dart` | 285 | Horizontal closed stirrups A_h | `ah` | `ah.isFinite ? CheckVerdict.review : CheckVer` |
| `design/beam/corbel_engine.dart` | 307 | Side steel | `null` | `CheckVerdict.silent` |
| `design/beam/deep_beam_engine.dart` | 495 | Shear the steel has to carry | `qsu` | `qsu > 0 ? CheckVerdict.review : CheckVerdict` |
| `design/beam/deep_beam_engine.dart` | 524 | The grade the minimum web steel is taken for | `fy > 0 ? fy : null` | `gradeVerdict` |
| `design/beam/deep_beam_engine.dart` | 546 | Vertical web steel A_v/s_v | `vertical.requiredPerMm` | `vertical.requiredPerMm.isFinite && vertical.` |
| `design/beam/deep_beam_engine.dart` | 566 | Horizontal web steel A_h/s_h | `horizontal.requiredPerMm` | `horizontal.requiredPerMm.isFinite && horizon` |
| `design/foundation/combined_footing_rigidity.dart` | 143 | The footing is treated as | `null` | `CheckVerdict.review` |
| `design/foundation/fence_pad_engine.dart` | 143 | Plain-concrete layer | `null` | `CheckVerdict.silent` |
| `design/foundation/footing_seismic.dart` | 144 | (no name) | `-` | `CheckVerdict.notComputed` |
| `design/foundation/footing_seismic.dart` | 288 | Sliding at the footing, 8-8-2-4 | `-` | `CheckVerdict.fail` |
| `design/foundation/footing_seismic.dart` | 296 | Overturning at the footing, 8-8-2-4 | `-` | `CheckVerdict.fail` |
| `design/shrinkage/shrinkage_steel.dart` | 447 | Shrinkage and temperature steel | `-` | `CheckVerdict.notApplicable` |
| `design/slab/slab_clause_checks.dart` | 549 | Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3 | `-` | `CheckVerdict.notApplicable` |
| `design/slab/slab_clause_checks.dart` | 798 | Smallest main bar diameter, item 8 of 6-2-1-2-3 | `-` | `CheckVerdict.notApplicable` |
| `design/slab/slab_clause_checks.dart` | 861 | Welded mesh route, item 6 of 6-2-1-2-3 | `-` | `CheckVerdict.notApplicable` |
| `design/slab/slab_deflection_check.dart` | 108 | (no name) | `-` | `CheckVerdict.notApplicable` |
| `design/slab/slab_deflection_check.dart` | 122 | (no name) | `-` | `CheckVerdict.notComputed` |
| `design/slab/slab_deflection_check.dart` | 143 | (no name) | `d.deltaTotalMm > 0 ? d.deltaTotalMm : ` | `CheckVerdict.notComputed` |
| `design/walls/wall_engine.dart` | 1688 | Minimum vertical steel | `-` | `asDetailedMm2 == null || steelMinLimit == nu` |
| `design/walls/wall_engine.dart` | 1967 | Horizontal distributed steel area | `horizontalProvidedPerFace == null` | `seismic == null || horizontalProvidedPerFace` |
| `design/walls/wall_engine.dart` | 2022 | Ties linking the vertical and horizontal steel | `-` | `seismic == null` |
| `design/walls/wall_engine.dart` | 2079 | Q_u, the wall\ | `w.qU` | `w.qU == null ? CheckVerdict.notComputed : Ch` |
| `design/walls/wall_engine.dart` | 2095 | Shear, 6-8-3-5 | `-` | `w.qU == null` |
| `design/walls/wall_engine.dart` | 2124 | Concentrated vertical steel at the ends and corners | `-` | `w.seismicWall != true` |
| `design/walls/wall_engine.dart` | 2170 | Concentrated steel at the wall intersections | `-` | `w.intersectionJoints.isEmpty && w.spanJoints` |
| `design/walls/wall_engine.dart` | 2215 | Elements outside the seismic-resisting system | `-` | `switch (nonSeismic.state) {` |
| `results/checks_for_model.dart` | 150 | The stair is detailed | `-` | `CheckVerdict.fail` |
| `results/checks_for_model.dart` | 167 | (no name) | `-` | `c.notApplicable` |
| `results/checks_for_model.dart` | 215 | sliding and overturning | `-` | `CheckVerdict.notComputed` |
| `results/checks_for_model.dart` | 313 | The columns | `-` | `CheckVerdict.notComputed` |
| `results/checks_for_model.dart` | 397 | The case that governs this column | `-` | `named ? CheckVerdict.pass : CheckVerdict.not` |
| `results/checks_for_model.dart` | 434 | The lateral cases | `-` | `CheckVerdict.notComputed` |
| `results/checks_for_model.dart` | 577 | The frame joints, the clauses of 6-8-2 | `-` | `CheckVerdict.notComputed` |
| `results/crack_card.dart` | 62 | Crack width | `null` | `CheckVerdict.notComputed` |
| `results/crack_card.dart` | 93 | Crack width | `null` | `CheckVerdict.notComputed` |
| `results/crack_card.dart` | 112 | Crack width | `width.wkMm` | `CheckVerdict.review` |
| `results/uplift.dart` | 56 | uplift | `-` | `CheckVerdict.notComputed` |
| `results/uplift.dart` | 91 | uplift | `-` | `CheckVerdict.notComputed` |

**41 rows.**
