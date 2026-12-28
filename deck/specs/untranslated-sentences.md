# Sentences with a key that never reach it

Every line below is a string the app can print, written in `lib/l10n/l10n.dart`
under its English key, and never passed to `tr`, `trf`, `arOf` or the screen's
`_ar`. On an Arabic page it prints English, and nothing fails: the dictionary
has the Arabic and no reader asks for it.

Measured 42 occurrences in 13 files, on HEAD dc998824.
A sentence is listed when it is longer than 40 characters, contains a space, and
appears verbatim as a source literal outside a translating call.

| file:line | sentence (first 100 chars) |
| --- | --- |
| `lib/engine/design/analysis/closed_form.dart:227` | Three equal spans, point load in the first |
| `lib/engine/design/beam/beam_crack.dart:31` | the beam has no concrete or steel grade, and the crack width follows both |
| `lib/engine/design/beam/beam_design.dart:742` | no section fits the {0} m headroom: the shallowest section that works still leaves {1} m, and the ca |
| `lib/engine/design/beam/beam_design.dart:747` | shear and the buildable stirrup spacing: flexure alone would have allowed {0} mm |
| `lib/engine/design/beam/beam_design.dart:752` | shear: the web was widened from 250 mm to {0} mm rather than making the beam deeper |
| `lib/engine/design/beam/beam_design.dart:757` | shear: carried by {0} legs of T{1} at {2} mm, so the depth did not have to grow for it |
| `lib/engine/design/beam/beam_design.dart:766` | flexure; the concrete alone carries the shear |
| `lib/engine/design/beam/beam_design.dart:767` | flexure, with stirrups carrying the excess shear |
| `lib/engine/design/column/column_checks.dart:82` | P_u against the section capacity, at {0} % utilisation. |
| `lib/engine/design/column/column_checks.dart:112` | The same comparison in the other direction. |
| `lib/engine/design/layout/layout_engine.dart:647` | The plot boundary crosses itself, so it has no area to lay out. |
| `lib/engine/design/layout/layout_engine.dart:670` | A slope was entered without the direction it falls in. |
| `lib/engine/design/layout/layout_engine.dart:1703` | cl. 4-3-1-3-2, p. 4-66 (Eq 4-82) and cl. 6-2-1-3-2 (p.6-7), p. 6-7 (a/35..45) |
| `lib/engine/design/layout/layout_engine.dart:1762` | engineering origin (fewest supports among the edge directions of the plot) |
| `lib/engine/design/layout/layout_engine.dart:1776` | engineering origin (fewest supports among the edge directions of the plot) |
| `lib/engine/design/layout/layout_engine.dart:1785` | engineering origin (fewest supports among the edge directions of the plot) |
| `lib/engine/design/layout/layout_engine.dart:1799` | engineering origin (fewest supports among the edge directions of the plot) |
| `lib/engine/design/layout/layout_engine.dart:1833` | engineering origin (footing geometry), computed in minColumnSpacingM |
| `lib/engine/design/layout/layout_engine.dart:1853` | ECP 203-2025 Table 4-1 (one-way from 2:1) and lib/slab_two_way.dart |
| `lib/engine/design/layout/layout_engine.dart:1867` | No bay is below {0} m, the smallest bay you set. |
| `lib/engine/design/layout/layout_engine.dart:1908` | engineering origin (edge beam within a bay) |
| `lib/engine/design/layout/layout_engine.dart:1927` | Panel at bay {0}-{1} needs {2} mm of slab against the {3} mm entered. |
| `lib/engine/design/layout/layout_engine.dart:1958` | Panel at bay {0}-{1} has a short span of {2} m, below the {3} m you set. |
| `lib/engine/design/layout/layout_engine.dart:1997` | Two columns are {0} m apart, under the {1} m the footings need: {2}. |
| `lib/engine/design/layout/layout_engine.dart:2041` | Column {0} carries {1} m2. It stands where the boundary needs a support, not to carry floor. |
| `lib/engine/design/layout/layout_engine.dart:2060` | Ground fall {0} m: foundation levels, retaining and steps are not part of this module. |
| `lib/engine/design/seismic/seismic_engine.dart:1079` | The a_g typed matches table (8-2-a) p.116 for this governorate. |
| `lib/engine/design/slab/flat_slab.dart:849` | 6-2-5-6, p.6-24: three rows of panels at least in both directions |
| `lib/engine/design/slab/flat_slab.dart:866` | 6-2-5-6, p.6-24: the longer side over the shorter, 1.3 at most |
| `lib/engine/design/slab/flat_slab.dart:925` | 6-2-5-6, p.6-24: the live load not over twice the dead load |
| `lib/engine/design/stair/stair_detailing.dart:2844` | The sustained share of the live load is not stated for this stair |
| `lib/engine/design/stair/stair_space.dart:68` | Egyptian Building Code 119/2008, art. 100 |
| `lib/engine/input/materials/material_inputs.dart:105` | the internal wall length per square metre |
| `lib/engine/input/tools/bar_schedule.dart:290` | neither product designs it, so there is no gap to close |
| `lib/engine/input/tools/bar_schedule.dart:292` | the element is designed, but its engine chooses no bar for that steel |
| `lib/engine/input/tools/outcome.dart:103` | The project has not entered what this design needs: {0} |
| `lib/engine/input/tools/outcome.dart:105` | Not enough capacity at the spacing the clause allows: needed {0}, the spacing gives {1}, short {2} |
| `lib/engine/input/tools/outcome.dart:107` | The sizing loop did not settle in {0} passes of {1}: the section was still growing, so the load on i |
| `lib/engine/input/tools/outcome.dart:109` | The value {0} is outside the range this design works in, up to {1} |
| `lib/engine/input/tools/outcome.dart:110` | There is nothing to design this member from: {0} |
| `lib/state/project_files.dart:65` | No space left on the phone. Free some space, then save again. |
| `lib/state/project_files.dart:67` | The app is not allowed to write to that folder. |

## Count by file

| file | count |
| --- | --- |
| `lib/engine/design/layout/layout_engine.dart` | 16 |
| `lib/engine/design/beam/beam_design.dart` | 6 |
| `lib/engine/input/tools/outcome.dart` | 5 |
| `lib/engine/design/slab/flat_slab.dart` | 3 |
| `lib/engine/design/column/column_checks.dart` | 2 |
| `lib/engine/input/tools/bar_schedule.dart` | 2 |
| `lib/state/project_files.dart` | 2 |
| `lib/engine/design/analysis/closed_form.dart` | 1 |
| `lib/engine/design/beam/beam_crack.dart` | 1 |
| `lib/engine/design/seismic/seismic_engine.dart` | 1 |
| `lib/engine/design/stair/stair_detailing.dart` | 1 |
| `lib/engine/design/stair/stair_space.dart` | 1 |
| `lib/engine/input/materials/material_inputs.dart` | 1 |

## The four in `const`, which are a different defect

`stair_space.dart:68`, `material_inputs.dart:105`, `outcome.dart:103/105/107/109/110`
and `beam_crack.dart:31` sit in constant expressions. A `tr()` there does not
compile, and that is the point: a sentence computed at compile time cannot
follow the language at run time. These are not a wrapping job. Each one is
either moved out of the constant or turned into a key the reader looks up, and
covering it with a non-const helper would hide the same defect behind a call.

## Two defects in one file

`lib/engine/design/layout/layout_engine.dart` carries sixteen of the sentences
above and `suggestColumnLayout`, which nothing calls. Whoever wires that
function to a screen meets the sixteen sentences on the way; the two are
recorded together here so they are fixed together.
