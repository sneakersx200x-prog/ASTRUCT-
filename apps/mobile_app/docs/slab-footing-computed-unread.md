# The slab and the footing: numbers computed, and who reads them

The same table as `docs/beam-computed-unread.md`, for the other two elements the
element status reads. The rule is the same: a number that is computed and has no
reader is either shown or deleted.

## The slab

The one-way panel's state is `slabs_screen.dart` `_statusOf`; the two-way
panel's is the `ElementStatus.forPanel` branch beside it.

| value | computed at | readers | the state reads it |
| --- | --- | --- | --- |
| `flexureOk` (one-way) | `slab_engine.dart` | `panel_screen`, `report/slab_pdf`, `slabs_screen` (display) | **no - fixed** |
| `flexureOk` (two-way) | `slab_two_way.dart` | `slabs_screen` | yes |
| `deflectionOk` (two-way) | `slab_two_way.dart:240` | `slabs_screen`, `report/slab_pdf` | was `thicknessOk` - fixed |
| `dLongMm` | `slab_two_way.dart` | none | no |
| `mMinTop` | `slab_two_way.dart` | none | no |
| `shearShare`, `shearFactor` | `slab_two_way.dart` | `report/slab_pdf` (printed) | no, and that is right: they are the reproduction of the shear number |
| `asMinPerMetreMm2` | `slab_engine.dart` | schedules, dxf, `element_checks`, reports | no - the design takes the larger of flexure and the floor, so the provided area cannot be under it; it is asserted here rather than read |

The one-way state read the thickness and the shear and stopped. A panel whose
thickness is the project's - which it always is - has its `muLim` set by that
thickness, so a slab entered thinner than its moment needs came back WORKING on
its shear alone while `mPos` was over `muLim`. The two-way branch had read
`flexureOk` all along; the one-way branch now does too, and the panel's first
reason names the moment and the limit.

## The footing

The footing's state is `footing_screen.dart` `_statusOf`.

| value | computed at | readers | the state reads it |
| --- | --- | --- | --- |
| `utilisation` (bearing) | `footing_engine.dart` | screen, report, `element_checks` | yes |
| `fullContact` (kern) | `footing_engine.dart:773` | `element_checks` (`full_contact`) | **no - fixed** |
| `dRequired` against `thicknessMm` | `footing_engine.dart` | `element_checks` (`thickness`), screen | **no - fixed** |
| `asB` against `asMinTotalMm2` | `footing_engine.dart` | `element_checks` (`steel_min`), schedules | **no - fixed** |
| `anchorageSatisfied` | `footing_engine.dart:755` | `element_checks` (`dowel_anchorage`) | no - the check is `notComputed` when it fails, so it is a missing row, not a failed one |
| `psKN` (service axial) | the column chain | `crackLine`, `serviceFromChain` | it was never supplied - fixed by the column service chain |
| `crackLine` | `footing_engine.dart:1259` | screen, report | refused on every footing before `psKN` arrived |

A footing that is not in full contact has one face in tension: the resultant is
outside the kern. That is statics, not a clause, and the check sheet said FAIL
while the strip said "REVIEW: bearing pressure only". The state now reads the
four computed checks, failure first, and keeps the bearing sentence for a
footing whose other checks all pass - the settlement gap is still stated there,
because it is still true.
