# The rows with nothing behind them

The tab asks for 114 rows. This is what stands behind the ones that are not
paired with a row an engine emits, and the two answers are different work: an
engine that already carries the row is a wire, and a row nothing carries is an
engine to write.

The test for "already carries it" is a **code** line of the engine (comments
are not counted: a comment describes work, it does not do it) holding at least
two of the row's own words. This is a reading of the source, not a proof - the
proof is a pairing in `check-coverage.json`, which names the row the engine
emits. Read it as a first sort, not as a count to quote.

| element | id | the row | engine file | two of its words on one code line? |
| --- | --- | --- | --- | --- |
| beams | `flexure_sagging` | Sagging moment capacity at midspan | `lib/engine/design/beam/beam_engine.dart` | no |
| beams | `flexure_hogging` | Hogging moment capacity at the top face | `lib/engine/design/beam/beam_engine.dart` | no |
| beams | `shear_stress` | Shear stress ceiling of the section | `lib/engine/design/beam/beam_engine.dart` | yes: `'(ratio ${(q / qUmax).toStringAsFixed(2)}, Eq 4-27): the sec` |
| beams | `stirrup_buildable` | Smallest stirrup spacing a site can build | `lib/engine/design/beam/beam_engine.dart` | yes: `'designed. No stirrup spacing is designed for this section, ` |
| beams | `stirrup_max` | Largest stirrup spacing the minimum shear reinforcement  | `lib/engine/design/beam/beam_engine.dart` | yes: `'designed. No stirrup spacing is designed for this section, ` |
| beams | `lateral` | Unbraced length against its clause limit | `lib/engine/design/beam/beam_engine.dart` | yes: `bool get ok => unbracedMm <= limitMm;` |
| beams | `bearing` | Bearing capacity under the support against the reaction | `lib/engine/design/beam/beam_engine.dart` | yes: `class BearingAtSupport {` |
| beams | `fire_cover` | Concrete cover against the fire cover required | `lib/engine/design/beam/beam_engine.dart` | yes: `required double cover,` |
| beams | `steel_min` | Tensile steel area against its minimum | `lib/engine/design/beam/beam_engine.dart` | yes: `'(${ratioFloorMm2.toStringAsFixed(0)} mm2) against $steelWor` |
| beams | `flange_transverse_steel` | Transverse top steel in the flange: 0.30 % at 200 mm | `lib/engine/design/beam/beam_engine.dart` | yes: `this.flangeSteelLine,` |
| footings | `soil_pressure` | Soil pressure under the footing | `lib/engine/design/foundation/footing_engine.dart` | no |
| footings | `full_contact` | Load eccentricity against the section kern | `lib/engine/design/foundation/footing_engine.dart` | no |
| footings | `thickness` | Footing thickness against the depth required | `lib/engine/design/foundation/footing_engine.dart` | yes: `double get barDepthMm => correctedCover ? footingBarMm : 1.5` |
| footings | `dowel_anchorage` | Column dowel anchorage in the footing | `lib/engine/design/foundation/footing_engine.dart` | yes: `double get dowelCompressionMm => dowelCompressionFactor * co` |
| footings | `steel_min` | Minimum tensile steel | `lib/engine/design/foundation/footing_engine.dart` | no |
| footings | `shrinkage_steel` | Shrinkage and temperature steel, secondary direction | `lib/engine/design/foundation/footing_engine.dart` | no |
| walls | `slenderness` | Wall slenderness | `lib/engine/design/walls/wall_engine.dart` | no |
| walls | `axial` | Axial capacity | `lib/engine/design/walls/wall_engine.dart` | yes: `nameKey: 'Axial capacity, Eq 6-56',` |
| walls | `moment` | Moment path as a column section | `lib/engine/design/walls/wall_engine.dart` | yes: `'M-N interaction of the wall section as a column bent in its` |
| walls | `steel_max` | Maximum vertical steel | `lib/engine/design/walls/wall_engine.dart` | yes: `'not required: the vertical distributed steel is '` |
| walls | `bar_spacing` | Bar arrangement and spacing | `lib/engine/design/walls/wall_engine.dart` | no |
| walls | `steel_min` | Minimum vertical steel | `lib/engine/design/walls/wall_engine.dart` | yes: `show WallSeismicMinimums, wallSeismicMinimums, SixFiveSteel,` |
| walls | `seismic_vertical` | Vertical distributed steel - the greater of 6-5 and the  | `lib/engine/design/walls/wall_engine.dart` | yes: `show WallSeismicMinimums, wallSeismicMinimums, SixFiveSteel,` |
| walls | `seismic_vertical_bar` | Vertical bar diameter | `lib/engine/design/walls/wall_engine.dart` | yes: `'REVIEW: enter the vertical bar diameter and spacing (mm) - ` |
| walls | `seismic_vertical_spacing` | Vertical bar spacing | `lib/engine/design/walls/wall_engine.dart` | yes: `verticalSpacingMm: w.barSpacingMm,` |
| walls | `seismic_horizontal_bar` | Horizontal bar diameter | `lib/engine/design/walls/wall_engine.dart` | yes: `'REVIEW: enter the horizontal bar diameter and spacing (mm) ` |
| walls | `seismic_horizontal_spacing` | Horizontal bar spacing | `lib/engine/design/walls/wall_engine.dart` | yes: `required this.horizontalBarSpacingMm,` |
| walls | `seismic_ties` | Ties linking the vertical and horizontal steel | `lib/engine/design/walls/wall_engine.dart` | yes: `'the wall row carries no horizontal steel';` |
| walls | `lateral_restraint_2_5` | The 2.5 % that lets the wall count as restrained | `lib/engine/design/walls/wall_engine.dart` | no |
| stairs | `waist` | Waist thickness against the minimum | `lib/engine/design/stair/stair_detailing.dart` | yes: `double get minimumThicknessMm => design.minThicknessMm;` |
| stairs | `stair_0` | Riser, maximum | `lib/engine/design/stair/stair_detailing.dart` | yes: `tpl('Riser, maximum', 'القائمة، الأقصى', const []),` |
| stairs | `stair_1` | Going, minimum | `lib/engine/design/stair/stair_detailing.dart` | yes: `tpl('Going, minimum', 'النائمة، الأدنى', const []),` |
| stairs | `stair_2` | Comfort relation 2R + T | `lib/engine/design/stair/stair_detailing.dart` | yes: `name: tpl('Comfort relation 2R + T', 'علاقة الراحة 2R + T', ` |
| stairs | `stair_3` | Risers in one flight | `lib/engine/design/stair/stair_detailing.dart` | yes: `tpl('Risers in one flight', 'عدد القوائم في الرحلة', const [` |
| stairs | `stair_4` | Riser, minimum | `lib/engine/design/stair/stair_detailing.dart` | yes: `tpl('Riser, minimum', 'القائمة، الأدنى', const []),` |
| stairs | `stair_5` | Going, maximum | `lib/engine/design/stair/stair_detailing.dart` | yes: `tpl('Going, maximum', 'النائمة، الأقصى', const []),` |
| stairs | `stair_6` | Main steel provided against required | `lib/engine/design/stair/stair_detailing.dart` | yes: `name: tpl('Main steel at the top against required', 'الحديد ` |
| stairs | `stair_7` | Main bar spacing | `lib/engine/design/stair/stair_detailing.dart` | no |
| stairs | `stair_8` | Hogging steel provided against required | `lib/engine/design/stair/stair_detailing.dart` | yes: `name: tpl('Main steel at the top against required', 'الحديد ` |
| stairs | `stair_9` | Distribution steel | `lib/engine/design/stair/stair_detailing.dart` | yes: `'distribution steel: ${d.distributionGoverns} governs at '` |
| stairs | `stair_10` | Clear height between stacked flights | `lib/engine/design/stair/stair_detailing.dart` | yes: `clearanceMm: stackedClearance(flights, base, space),` |
| stairs | `stair_11` | Landing top steel over the flight edge | `lib/engine/design/stair/stair_detailing.dart` | yes: `'flight as a slab spanning between landings, with no tie int` |
| stairs | `stair_12` | Landing bars anchored into their support | `lib/engine/design/stair/stair_detailing.dart` | yes: `'engineering judgement: the landing edge is a support, so th` |
| stairs | `stair_13` | Beam at the landing level | `lib/engine/design/stair/stair_detailing.dart` | yes: `'Beam at the landing level',` |
| stairs | `stair_14` | Anchorage into the landing | `lib/engine/design/stair/stair_detailing.dart` | yes: `name: tpl('Anchorage into the landing', 'التثبيت في البسطة',` |
| stairs | `stair_15` | Crank fits inside the waist | `lib/engine/design/stair/stair_detailing.dart` | yes: `'${cantileverSpan + 1e-6 <= 10 * waist ? 'inside the rule' :` |
| stairs | `stair_16` | Drop at the bottom landing | `lib/engine/design/stair/stair_detailing.dart` | yes: `final legBottom = math.min(ld, landing);` |
| stairs | `steel_min` | Minimum steel in the flight | `lib/engine/design/stair/stair_detailing.dart` | yes: `'minimum steel, 6-2-1-3 item 6: the section needs it even wh` |
| combined_footings | `soil_pressure` | Maximum soil pressure | `lib/engine/design/foundation/combined_footing_engine.dart` | no |
| combined_footings | `rigidity` | Rigidity criterion | `lib/engine/design/foundation/combined_footing_engine.dart` | no |
| combined_footings | `shear_longitudinal` | Shear in the longitudinal direction | `lib/engine/design/foundation/combined_footing_engine.dart` | yes: `late final double shearRatioLongitudinal;` |
| combined_footings | `shear_transverse` | Shear in the transverse direction | `lib/engine/design/foundation/combined_footing_engine.dart` | yes: `late final double shearRatioTransverse;` |
| combined_footings | `punching` | Punching shear | `lib/engine/design/foundation/combined_footing_engine.dart` | no |
| combined_footings | `flexure_steel` | Flexural steel required against adopted | `lib/engine/design/foundation/combined_footing_engine.dart` | no |
| combined_footings | `steel_min` | Minimum tensile steel | `lib/engine/design/foundation/combined_footing_engine.dart` | no |
| ribbed | `dimensions` | Dimensional limits of the ribs and the topping | `lib/engine/design/slab/ribbed_slab.dart` | no |
| ribbed | `bearing` | Bearing length | `lib/engine/design/slab/ribbed_slab.dart` | no |
| ribbed | `rib_flexure` | The rib moment and what the section can carry | `lib/engine/design/slab/ribbed_slab.dart` | yes: `'carrying the moment of a uniform load, plus the development` |
| ribbed | `steel_min` | Minimum rib steel | `lib/engine/design/slab/ribbed_slab.dart` | no |
| waffle | `dimensions` | Dimensional limits of the ribs and the topping | `lib/engine/design/slab/slab_engine.dart` | no |
| waffle | `bearing` | Bearing length | `lib/engine/design/slab/slab_engine.dart` | no |
| waffle | `rib_flexure` | The rib moment and what the section can carry | `lib/engine/design/slab/slab_engine.dart` | no |
| waffle | `steel_min` | Minimum rib steel | `lib/engine/design/slab/slab_engine.dart` | yes: `'العمق d1 لمعادلة الحد الأدنى / d1 for minimum steel',` |
| slabs | `spacing_ceiling` | Slab bar spacing ceiling | `lib/engine/design/slab/slab_engine.dart` | no |
| punching | `punch_stress` | Punching stress against the concrete resistance | `lib/engine/design/punching/punching_engine.dart` | no |
| punching | `punch_cap` | The ceiling on the resistance | `lib/engine/design/punching/punching_engine.dart` | no |
| punching | `punch_moment_transfer` | Moment transfer - simplified, Eq 6-25 | `lib/engine/design/punching/punching_engine.dart` | no |
| punching | `punch_exact` | The exact method, 6-2-5-6 | `lib/engine/design/punching/punching_engine.dart` | no |
| portal_frame | `joint_a1` | (أ) Least side of the column section | `lib/engine/design/frame/frame_joint_checks.dart` | yes: `required double columnLeastMm,` |
| portal_frame | `joint_a2` | (أ) Ratio of the least side to the greatest | `lib/engine/design/frame/frame_joint_checks.dart` | yes: `final ratio = columnLargestMm <= 0 ? null : columnLeastMm / ` |
| portal_frame | `joint_b` | (ب) Column depth along the beam against twenty bar diame | `lib/engine/design/frame/frame_joint_checks.dart` | yes: `required double columnDepthAlongBeamMm,` |
| portal_frame | `joint_c` | (ج) Sum of the column capacities against 1.2 times the b | `lib/engine/design/frame/frame_joint_checks.dart` | yes: `? 'The least side is ${columnLeastMm.toStringAsFixed(0)} mm ` |
| portal_frame | `joint_shear` | Joint shear, Eq 6-58 | `lib/engine/design/frame/frame_joint_checks.dart` | no |
| portal_frame | `column_utilisation` | The column on its interaction diagram | `lib/engine/design/frame/frame_joint_checks.dart` | no |
| panelled | `b1_ceiling` | B1, short direction - shear stress ceiling | `lib/engine/design/beam/panelled_beams.dart` | yes: `'45), d = ts - $shortCoverMm in the short direction and ts -` |
| panelled | `b1_steel_min` | B1, short direction - minimum tensile steel | `lib/engine/design/beam/panelled_beams.dart` | yes: `'45), d = ts - $shortCoverMm in the short direction and ts -` |
| panelled | `b2_ceiling` | B2, long direction - shear stress ceiling | `lib/engine/design/beam/panelled_beams.dart` | no |
| panelled | `b2_steel_min` | B2, long direction - minimum tensile steel | `lib/engine/design/beam/panelled_beams.dart` | no |

## The first sort

78 rows: **48** where a code line already carries two of the row's words,
and **30** where nothing does. The first is the cheap half; the second is the
part that decides how long this takes.
