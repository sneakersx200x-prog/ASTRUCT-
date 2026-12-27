# Member inventory — what the building has, and what the model has

A quantity bill is only as complete as the list of members it was written
against. A member that is missing from the model does not appear as a gap: it
does not appear at all, and the total then reads as complete while it is short.
This file is that list, written down once, so a gap is a recorded fact instead
of a silence.

**The rule.** Nothing here is fixed by being listed. The list is the record; the
order of work is decided after it, by the effect of each gap.

Read on the default building (15 × 12 m, 5 floors, 900 m² of floor, 140 mm slab,
250 mm beams) at `c21bb19c`. Concrete in m³.

| # | Member | In the model | Where it is decided | Concrete |
|---|---|---|---|---|
| 1 | Tie beams (كمرات ربط) | **no** | no such family in `BuildingModel`; the sheet carries 622.50 kg of steel for them | not counted anywhere |
| 2 | Stair (سلم) | **partial** | the model holds a stair cell (`stairI`, `stairJ`) and `lib/engine/design/stair/` designs a flight, but nothing builds a stair from the model and no stair reaches the bill | not counted |
| 3 | Roof slab (بلاطة السطح) | **yes, implicitly** | the model counts `floors` slabs, so the roof is one of them; it is not distinguished as a roof | inside the 126.000 |
| 4 | Parapet | **no** (as concrete) | counted as external wall area in `material_takeoff` (`الكميات BOQ`!D56), not as concrete | not counted as concrete |
| 5 | Water tank (خزان) | **no** | `water_section_engine.dart` is the clause 4-3-2-7 section check against cracking, not a tank's volume | not counted |
| 6 | Lift shaft (بئر أسانسير) | **no** | no element in the model | not counted |
| 7 | Retaining walls (حوائط ساندة) | **no** | `wall_quantities.dart` states it carries no concrete and no steel; `layout_engine.dart` states foundations, slopes and retaining walls are outside the module | not counted |
| 8 | Neck columns (ميدات) | **partial** | inside the column's own volume: the bottom group runs from the footing up | inside the 33.623 |
| 9 | Plain concrete (خرسانة عادية) | **yes** | `footing_engine` `leanM3`, one row per footing | 9.257 |
| 10 | Footings (قواعد) | **yes** | `footing_engine` `concreteM3`, one row per footing | 40.805 |
| 11 | Columns (أعمدة) | **yes** | `column_engine` `ColumnGroupResult.concreteM3`, one row per group, per group's own section | 33.623 |
| 12 | Beams (كمرات) | **yes** | `concrete_rows.beamRows`: the line's designed width × its depth below the slab × the clear length | 45.963 |
| 13 | Slabs (بلاطات) | **yes** | `concrete_rows.slabRows`: panel area × thickness × floors, openings taken out | 126.000 |
| 14 | Openings (فتحات) | **yes**, slabs only | the slab's opening polygons are subtracted; wall openings are handled in the materials | inside the 126.000 |

**What this list implies for the bill.** The bill can say "not counted" only for
a member the model knows. Rows 1, 2, 4, 5, 6 and 7 are not in the model, so no
line of the bill can be short by them — the total reads as complete while it is
missing six members. That is the gap this file exists to keep visible, and the
reason the total line now leads with what it knows is missing.

**One member is a condition, not a line.** A cantilever — a beam with a free end
— cannot be represented at all: `BeamNode` carries no support count, columns are
built at every grid intersection, and every beam line is a span between two of
them. The analysis module does hold a cantilever (`LineShapeKind.cantilever`,
`wL²/2` at the root, and `beam_engine`'s own `cantilever` flag), but nothing
carries one from the building model to the solver. So if a drawing has a
balcony, it is designed and counted as a supported span: the bill subtracts a
column face that is not there and the design uses a quarter of the root moment.
It is not a row in the inventory because a building does not always have one;
it is recorded here because the model cannot say whether it does.

**The question this leaves open.** If the model cannot represent a cantilever,
how is a project that has one designed? The answer today is: as if it had none.
`BeamNode` has no field that says an end is free - `id`, `axis`, `spanM`,
`tributaryWidthM`, the loads, the slab share, and a `fromPanels` flag, and
nothing else - so a beam with a free end is carried as a span between two
supports. The beam then takes `wL²/8` in mid-span and no root moment at all,
where the cantilever has `wL²/2` at the root. So the line is not "the cantilever
is missing": it is **"the cantilever takes zero moment and nothing says so"**,
which is the worst of the three states, because a missing member shows as a gap
and this one shows as a design.

**How many today: none.** On the default building all 12 grid intersections
carry a column and the model makes 17 spans over 7 lines, so no beam end is
free and the item is dormant rather than active. It is dormant in the same way
a missing fire door is dormant: the first plan with a balcony makes it live, and
nothing in the app will say so. A column is skipped when its intersection falls
outside the site polygon or inside an opening, which is the only way a beam end
can lose its support - and in that case the design still treats it as
supported, so the count above is the count of free ends the model would produce,
not the count of ends that have a column under them.

**Not in this list on purpose.** Formwork, earthwork, masonry and plaster are
carried by their own sections of the bill and are not concrete members; the
inventory is about the concrete a building has and the model does not.
