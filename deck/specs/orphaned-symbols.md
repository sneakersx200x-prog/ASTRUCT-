# Symbols in the engine that nothing in lib calls

Produced by `tool/dead_symbols.py`. A reference in `test/` does not make a symbol live: a test that measures an engine nothing calls is green, and the work is not in the program.

```
144 public symbols in lib/engine with no reference in lib
  TESTED BUT UNCALLED    47
  DEAD                   58
  decided                39
```

## The 47 that are tested and never called

| symbol | file | test refs |
|---|---|---|
| `beamDeflection` | lib/engine/design/beam/beam_deflection.dart | 15 |
| `bearingA2FromSpread` | lib/engine/design/foundation/bearing_engine.dart | 2 |
| `blockDepthAtLimitMm` | lib/engine/design/beam/doubly_reinforced.dart | 1 |
| `circularColumnDesign` | lib/engine/design/column/circular_column.dart | 16 |
| `clearLanguageOverride` | lib/engine/input/text/language.dart | 4 |
| `columnDimensionCheck` | lib/engine/design/aggregate/aggregate_engine.dart | 8 |
| `columnPlacementProblem` | lib/engine/design/layout/layout_engine.dart | 4 |
| `combinedFootingRigidityChecks` | lib/engine/design/foundation/combined_footing_rigidity.dart | 1 |
| `designCorbel` | lib/engine/design/beam/corbel_engine.dart | 18 |
| `designDeepBeam` | lib/engine/design/beam/deep_beam_engine.dart | 17 |
| `designJoint` | lib/engine/design/frame/joint_design.dart | 1 |
| `designOneWayPanel` | lib/engine/design/slab/slab_engine.dart | 2 |
| `designStrutAndTie` | lib/engine/design/strut_and_tie/strut_and_tie_engine.dart | 3 |
| `designTwoWaySolid` | lib/engine/design/slab/slab_two_way.dart | 5 |
| `envelopeOfFrame` | lib/engine/design/frame/frame_envelope.dart | 2 |
| `fencePadChecks` | lib/engine/design/foundation/fence_pad_engine.dart | 1 |
| `footingsForModel` | lib/engine/design/foundation/footing_engine.dart | 15 |
| `grainBed` | lib/engine/design/aggregate/aggregate_engine.dart | 3 |
| `grainBedSideMm` | lib/engine/design/aggregate/aggregate_engine.dart | 1 |
| `grainShapeOf` | lib/engine/design/aggregate/aggregate_engine.dart | 2 |
| `lBoundary` | lib/engine/design/layout/layout_engine.dart | 5 |
| `lSectionProperties` | lib/engine/design/beam/section_properties.dart | 1 |
| `panelWithinClause` | lib/engine/design/layout/layout_engine.dart | 3 |
| `panelledAverageLoad` | lib/engine/design/beam/panelled_beams.dart | 3 |
| `panelledBeamDepthSuggestionMm` | lib/engine/design/beam/panelled_beams.dart | 6 |
| `panelledBeamFor` | lib/engine/design/beam/panelled_beams.dart | 8 |
| `panelledContinuousMoments` | lib/engine/design/beam/panelled_beams.dart | 5 |
| `panelledMethodFor` | lib/engine/design/beam/panelled_beams.dart | 5 |
| `panelledShares` | lib/engine/design/beam/panelled_beams.dart | 5 |
| `panelledSlabAsMm2PerM` | lib/engine/design/beam/panelled_beams.dart | 5 |
| `panelledSlabFor` | lib/engine/design/beam/panelled_beams.dart | 3 |
| `perimeterBeamFor` | lib/engine/design/beam/panelled_beams.dart | 2 |
| `rectangleBoundary` | lib/engine/design/layout/layout_engine.dart | 12 |
| `refusalNumbers` | lib/engine/input/tools/outcome.dart | 1 |
| `scheduleForModel` | lib/engine/design/schedule/schedule_engine.dart | 1 |
| `scheduleWithPanels` | lib/engine/design/schedule/schedule_engine.dart | 3 |
| `slabAnchorage` | lib/engine/design/slab/slab_schedule.dart | 2 |
| `slabSelfWeight` | lib/engine/design/slab/slab_self_weight.dart | 4 |
| `spacingAudit` | lib/engine/design/aggregate/aggregate_engine.dart | 2 |
| `suggestColumnLayout` | lib/engine/design/layout/layout_engine.dart | 23 |
| `tSectionProperties` | lib/engine/design/beam/section_properties.dart | 2 |
| `tankWallMinRatioPercent` | lib/engine/design/misc/water_section_engine.dart | 7 |
| `triangleBoundary` | lib/engine/design/layout/layout_engine.dart | 5 |
| `twoWayThicknessRequiredMm` | lib/engine/design/layout/layout_engine.dart | 1 |
| `verdictUnder` | lib/engine/input/project/element_fields.dart | 6 |
| `wallsCodeCover` | lib/engine/design/aggregate/aggregate_engine.dart | 8 |
| `waterSectionCard` | lib/engine/design/misc/water_section_engine.dart | 1 |

## The 58 that are neither called nor tested

| symbol | file |
|---|---|
| `analysePlan` | lib/engine/input/project/plan_topology.dart |
| `beamLineRefusal` | lib/engine/design/loads/beam_loads.dart |
| `buildEnvelope` | lib/engine/design/frame/load_cases.dart |
| `buildLineFrame` | lib/engine/design/misc/line_frame.dart |
| `buildShape` | lib/engine/design/analysis/line_shapes.dart |
| `canopyDesign` | lib/engine/design/wind/wind_special.dart |
| `chimneyDesign` | lib/engine/design/wind/wind_special.dart |
| `clauseFootnote` | lib/engine/results/pending_clauses_mark.dart |
| `closedFormCheck` | lib/engine/design/analysis/closed_form.dart |
| `columnIndexAtSupport` | lib/engine/design/misc/line_frame.dart |
| `compressionLapMm` | lib/engine/input/tools/development_length.dart |
| `computeLoads` | lib/engine/design/loads/loads_engine.dart |
| `continuousInertiaMm4` | lib/engine/design/slab/slab_deflection.dart |
| `domeDesign` | lib/engine/design/wind/wind_special.dart |
| `ecSourceLine` | lib/engine/input/tools/ec_modulus.dart |
| `encodeJson` | lib/engine/input/project/storage/project_files_io.dart |
| `envelopeOf` | lib/engine/design/analysis/line_envelope.dart |
| `envelopeOfModel` | lib/engine/design/analysis/line_envelope.dart |
| `fenceDesign` | lib/engine/design/wind/wind_special.dart |
| `frameDesign` | lib/engine/design/wind/wind_special.dart |
| `grainCountFor` | lib/engine/input/tools/aggregate_iso_geometry.dart |
| `gridLines` | lib/engine/design/model/model_footings.dart |
| `influenceAtSection` | lib/engine/design/analysis/line_solver.dart |
| `influenceLines` | lib/engine/design/frame/influence_line.dart |
| `influenceOfReaction` | lib/engine/design/analysis/line_solver.dart |
| `lapLengthM` | lib/engine/input/tools/bar_schedule.dart |
| `lapLengthTable9Mm` | lib/engine/input/tools/development_length.dart |
| `lapTableGoverns` | lib/engine/input/tools/development_length.dart |
| `lapsPermitted` | lib/engine/input/tools/development_length.dart |
| `largestMagnitude` | lib/engine/design/frame/frame_envelope.dart |
| `limitSpanMm` | lib/engine/design/slab/slab_deflection.dart |
| `loadOn` | lib/engine/design/analysis/line_shapes.dart |
| `maxSplicedBarSpacingMm` | lib/engine/input/tools/development_length.dart |
| `memberGraph` | lib/engine/design/frame/member_graph.dart |
| `memberInfluenceLine` | lib/engine/design/frame/truss_solver.dart |
| `mmToPx` | lib/engine/input/tools/aggregate_iso_geometry.dart |
| `modelWalls` | lib/engine/design/model/model_walls.dart |
| `oneWayMinThicknessMm` | lib/engine/design/slab/slab_thickness_path.dart |
| `panelTruss` | lib/engine/design/frame/truss_solver.dart |
| `parseNumberList` | lib/engine/input/tools/number_input.dart |
| `projectsFolderName` | lib/engine/input/project/storage/project_files_io.dart |
| `ribbedPanelDesign` | lib/engine/design/slab/ribbed_slab.dart |
| `runCombinations` | lib/engine/design/loads/combination_engine.dart |
| `scheduleTotal` | lib/engine/design/slab/slab_schedule.dart |
| `seismicAgOf` | lib/engine/input/tools/seismic_zones.dart |
| `seismicFrameWidth` | lib/engine/design/frame/seismic_frame_geometry.dart |
| `serviceRatioOf` | lib/engine/design/loads/loads_engine.dart |
| `strainCompatCheck` | lib/engine/design/column/column_biaxial_check.dart |
| `table49Factor` | lib/engine/input/tools/development_length.dart |
| `table49LengthMm` | lib/engine/input/tools/development_length.dart |
| `tensionLapMm` | lib/engine/input/tools/development_length.dart |
| `towerDesign` | lib/engine/design/wind/wind_special.dart |
| `trainResponseAt` | lib/engine/design/frame/load_train.dart |
| `trainSweep` | lib/engine/design/frame/load_train.dart |
| `unplacedWalls` | lib/engine/design/model/model_walls.dart |
| `warrenTruss` | lib/engine/design/frame/truss_solver.dart |
| `withAnchorage` | lib/engine/input/tools/bar_schedule.dart |
| `workbookLoads` | lib/engine/design/loads/loads_engine.dart |

## The 39 that say in their own comment they are not wired

| symbol | file |
|---|---|
| `alphaSway` | lib/engine/design/column/column_engine.dart |
| `bandFootings` | lib/engine/design/foundation/footing_engine.dart |
| `bearingAtFounding` | lib/engine/design/geotech/geotech_engine.dart |
| `biaxialContourAtN` | lib/engine/design/misc/column_interaction.dart |
| `closeV` | lib/engine/input/tools/eval_value.dart |
| `cmpVals` | lib/engine/input/tools/eval_value.dart |
| `decodeBoreholes` | lib/engine/design/geotech/geotech_engine.dart |
| `decodeClimateInput` | lib/engine/input/project/climate_project.dart |
| `decodeSeismicInput` | lib/engine/input/project/seismic_project.dart |
| `decodeWindPage` | lib/engine/input/project/wind_project.dart |
| `designPortalFrame` | lib/engine/design/frame/portal_frame_engine.dart |
| `detailingOpen` | lib/engine/design/seismic/seismic_detailing.dart |
| `dimTextOfMetres` | lib/engine/input/tools/drawing_units.dart |
| `encodeClimateInput` | lib/engine/input/project/climate_project.dart |
| `encodeSeismicInput` | lib/engine/input/project/seismic_project.dart |
| `encodeWindPage` | lib/engine/input/project/wind_project.dart |
| `equivalentHollowSection` | lib/engine/design/torsion/torsion_engine.dart |
| `faceMoves` | lib/engine/input/tools/clear_spacing.dart |
| `jointHorizontalShear` | lib/engine/design/frame/joint_shear.dart |
| `jointLambda` | lib/engine/design/frame/joint_shear.dart |
| `kNoBearingLayerIn` | lib/engine/design/geotech/geotech_engine.dart |
| `layerDisagreementNotes` | lib/engine/design/geotech/geotech_engine.dart |
| `meshMoves` | lib/engine/input/tools/clear_spacing.dart |
| `noLayerAtFoundingRefusal` | lib/engine/design/geotech/geotech_engine.dart |
| `optionsToFit` | lib/engine/design/misc/column_interaction.dart |
| `pileGroup` | lib/engine/design/geotech/geotech_engine.dart |
| `r4BranchGoverns` | lib/engine/design/slab/slab_load_distribution.dart |
| `rankOptions` | lib/engine/design/misc/column_interaction.dart |
| `readBeamTorsion` | lib/engine/design/torsion/torsion_input.dart |
| `recommendFoundation` | lib/engine/design/geotech/geotech_engine.dart |
| `roundHalfAway` | lib/engine/input/tools/eval_value.dart |
| `snapToGrid` | lib/engine/design/analysis/free_shape.dart |
| `torsionForLine` | lib/engine/design/torsion/torsion_input.dart |
| `torsionInputLine` | lib/engine/design/torsion/torsion_input.dart |
| `torsionSupportReactionKNm` | lib/engine/design/torsion/torsion_engine.dart |
| `truthy` | lib/engine/input/tools/eval_value.dart |
| `windFor` | lib/engine/design/wind/wind_engine.dart |
| `workbookDesign` | lib/engine/design/column/column_engine.dart |
| `writeBeamTorsion` | lib/engine/design/torsion/torsion_input.dart |

## Against the six screens that exist today

`deck/lib/screens` holds six screens: dashboard, projects, inputs, flat_slab, slab and pile_cap. Every other module is reached through `placeholder_screen`. So a symbol with no caller is one of two things, and they are not the same news:

- **8 defect(s)** - the feature has a screen and the symbol is still not called;
- **39 waiting for a screen** - the module is written and tested ahead of its UI.

| symbol | feature | screen | test refs | verdict |
|---|---|---|---|---|
| `bearingA2FromSpread` | foundation | pile_cap_screen (pile caps only) | 2 | DEFECT: a screen exists for this feature and the symbol is not called |
| `combinedFootingRigidityChecks` | foundation | pile_cap_screen (pile caps only) | 1 | DEFECT: a screen exists for this feature and the symbol is not called |
| `designOneWayPanel` | slab | slab_screen, flat_slab_screen | 2 | DEFECT: a screen exists for this feature and the symbol is not called |
| `designTwoWaySolid` | slab | slab_screen, flat_slab_screen | 5 | DEFECT: a screen exists for this feature and the symbol is not called |
| `fencePadChecks` | foundation | pile_cap_screen (pile caps only) | 1 | DEFECT: a screen exists for this feature and the symbol is not called |
| `footingsForModel` | foundation | pile_cap_screen (pile caps only) | 15 | DEFECT: a screen exists for this feature and the symbol is not called |
| `slabAnchorage` | slab | slab_screen, flat_slab_screen | 2 | DEFECT: a screen exists for this feature and the symbol is not called |
| `slabSelfWeight` | slab | slab_screen, flat_slab_screen | 4 | DEFECT: a screen exists for this feature and the symbol is not called |
| `beamDeflection` | beam | no beam screen | 15 | waiting for a screen |
| `blockDepthAtLimitMm` | beam | no beam screen | 1 | waiting for a screen |
| `circularColumnDesign` | column | no column screen | 16 | waiting for a screen |
| `clearLanguageOverride` | input | no screen | 4 | waiting for a screen |
| `columnDimensionCheck` | aggregate | no aggregate screen | 8 | waiting for a screen |
| `columnPlacementProblem` | layout | no layout screen | 4 | waiting for a screen |
| `designCorbel` | beam | no beam screen | 18 | waiting for a screen |
| `designDeepBeam` | beam | no beam screen | 17 | waiting for a screen |
| `designJoint` | frame | no frame screen | 1 | waiting for a screen |
| `designStrutAndTie` | strut_and_tie | no strut-and-tie screen | 3 | waiting for a screen |
| `envelopeOfFrame` | frame | no frame screen | 2 | waiting for a screen |
| `grainBed` | aggregate | no aggregate screen | 3 | waiting for a screen |
| `grainBedSideMm` | aggregate | no aggregate screen | 1 | waiting for a screen |
| `grainShapeOf` | aggregate | no aggregate screen | 2 | waiting for a screen |
| `lBoundary` | layout | no layout screen | 5 | waiting for a screen |
| `lSectionProperties` | beam | no beam screen | 1 | waiting for a screen |
| `panelWithinClause` | layout | no layout screen | 3 | waiting for a screen |
| `panelledAverageLoad` | beam | no beam screen | 3 | waiting for a screen |
| `panelledBeamDepthSuggestionMm` | beam | no beam screen | 6 | waiting for a screen |
| `panelledBeamFor` | beam | no beam screen | 8 | waiting for a screen |
| `panelledContinuousMoments` | beam | no beam screen | 5 | waiting for a screen |
| `panelledMethodFor` | beam | no beam screen | 5 | waiting for a screen |
| `panelledShares` | beam | no beam screen | 5 | waiting for a screen |
| `panelledSlabAsMm2PerM` | beam | no beam screen | 5 | waiting for a screen |
| `panelledSlabFor` | beam | no beam screen | 3 | waiting for a screen |
| `perimeterBeamFor` | beam | no beam screen | 2 | waiting for a screen |
| `rectangleBoundary` | layout | no layout screen | 12 | waiting for a screen |
| `refusalNumbers` | input | no screen | 1 | waiting for a screen |
| `scheduleForModel` | schedule | no schedule screen | 1 | waiting for a screen |
| `scheduleWithPanels` | schedule | no schedule screen | 3 | waiting for a screen |
| `spacingAudit` | aggregate | no aggregate screen | 2 | waiting for a screen |
| `suggestColumnLayout` | layout | no layout screen | 23 | waiting for a screen |
| `tSectionProperties` | beam | no beam screen | 2 | waiting for a screen |
| `tankWallMinRatioPercent` | misc | no screen | 7 | waiting for a screen |
| `triangleBoundary` | layout | no layout screen | 5 | waiting for a screen |
| `twoWayThicknessRequiredMm` | layout | no layout screen | 1 | waiting for a screen |
| `verdictUnder` | input | no screen | 6 | waiting for a screen |
| `wallsCodeCover` | aggregate | no aggregate screen | 8 | waiting for a screen |
| `waterSectionCard` | misc | no screen | 1 | waiting for a screen |

## What wiring the slab steel takes

`slab_screen` holds five inputs - fcu, fy, cover, bar diameter, thickness - and
prints the rows `slabMinThickness` returns. Those rows are thickness checks.
There is no steel on the screen because the two functions that compute it are
never called:

- `designTwoWaySolid` (slab_two_way.dart) wants the two spans, the factored,
  dead and live areal loads, fcu, fy, cover, bar diameter and the continuity of
  each direction - none of which the screen holds today;
- `designOneWayPanel` (slab_engine.dart) wants the span, the same loads and the
  continuity.

So this is not a missing call. It is four inputs the screen does not have
(span x, span y, dead load, live load), a row group that shows the steel in both
directions with its bar count and spacing, and a refusal when a span or a load
is missing - the same shape the thickness rows already use. The test to write
with it: a 5.00 x 6.00 m panel under a stated load shows steel in both
directions as numbers, and a panel with no live load says which input is
missing instead of showing a steel area of zero.

## Correction, and the two that are now called

The first pass counted a symbol as a defect when its *feature directory* had a
screen. For `foundation` that screen is `pile_cap_screen`, and a pile cap is not
a footing: the screen imports `pile_cap_engine` and designs a cap, and nothing
on it is a footing. So the four foundation symbols below are not defects - they
are waiting for a footings screen that does not exist yet:

    footingsForModel, bearingA2FromSpread,
    combinedFootingRigidityChecks, fencePadChecks

Two of the eight are now called, from the slab screen:

- `designTwoWaySolid`, through `twoWayPanelFromModel` (spans from the grid, load
  from the chain, continuity from the panel's place in it);
- `designOneWayPanel`, the same way for a bay more than twice as long as it is
  wide;
- `slabAnchorage` comes with the two-way panel: the bars' anchorage length is
  shown beside the steel.

`slabSelfWeight` is not a missing call but a missing input: `SlabSelfInputs`
takes a `SlabKind`, and the model computes the slab's own weight as thickness x
density, which is the solid case only. A hollow-block floor 250 mm deep does not
weigh what a solid 250 mm slab weighs, so the kind belongs on the slab screen
before the weight can come from that function.
