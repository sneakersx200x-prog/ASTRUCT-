# Findings

What was looked at, what was decided, and why - so the next sweep does not
re-do the looking.

## One input, one home, one author

Found while working on something else, which is how this kind of thing is
usually found: the stair's `StairSpaceInput.floorHeightMm` defaults to 3000,
and the project already carries the same number as `model.storeyHeightM`,
defaulting to 3.1 m. Two homes for one datum, and they already disagree out of
the box: a stair on a fresh project prints `STOREY 3.00 m` while the project
says 3.10.

The project model has the machinery to do this properly: `Project.has(module,
key)` tells "he entered 12.500" from "the app opened on 12.500", and a number
computed on a default is a number nobody set. So the storey height belongs to
the project, the stair reads it, and `additionalRiseMm` stays with the stair
because it is the stair's own. When the project has no storey height, the stair
says it cannot compute - it does not take 3000.

Where to look next, in the same module: any field on `StairSpaceInput` that the
project also holds. `openingLengthMm`, `openingWidthMm`, `unitsPerFloor` and
`waistMm` are the stair's own; `floorHeightMm` is not.

**Status (2026-12-27):** not mine to fix. `lib/engine/design/stair/stair_space.dart`
belongs to the stair module's owner and `lib/screens/` to another agent. The
defect was reported to main and handed on: known, not forgotten.

**The same class, in the report path.** The reports print numbers the project
may never have been given:

- `lib/state/app_state.dart` reads the model with fallbacks - `floors` 1,
  `storeyHeightM` 3.1, `columnSideM` 0.50, `beamWidthM` 0.25,
  `slabThicknessM` 0.14 - and those numbers reach printed sheets.
- `lib/engine/input/project/project_inputs.dart` takes `aggregateSizeMm` with a
  fallback of 20 mm, which sets the cover rule.

`Project.has(module, key)` answers "was this entered?", and no report path asks
it. A sheet that prints a fallback as if it were a design input is the same
fault as two homes for the storey height, one step further from the source.

## 3D and isometric views in the old app (`release/v1.18.5-40`, `apps/mobile_app/lib`)

The rule: a 3D view has to serve a structural decision — it has to show something
a plan cannot. A view that only shows the shape is decoration that costs time and
breaks.

| Old file | Lines | Draws | In the deck | Decision it serves |
| --- | --- | --- | --- | --- |
| `design/building_3d.dart` | 1780 | the building as boxes from the model | **not ported, refused** | none: massing, and the plan and the elevation carry the same information |
| `design/model_3d.dart` | 436 | the building as one solid, prisms with culling | **not ported, refused** | none, as above |
| `design/iso_frame.dart` | 379 | the frame as a section with hatching, grid bubbles, dimension chains | `painters/frame_section_painter.dart` (ported from `influence/frame_painter`) | member sizes: which is bigger than which |
| `influence/building_frame_view.dart` | 579 | the frame from the project grid, every number from a full solve | engine ported (`engine/design/frame/frame3d.dart`), view not | which member carries what |
| `influence/frame_view.dart` | 1004 | the frame editor | not ported, deferred | editor, not a drawing — one editor is enough |
| `influence/hall_frame_view.dart` | 1561 | the hall frame screen | not ported, deferred | as above |
| `design/stair_view.dart` | 284 | the stair on a canvas from `stair_drawings` | ported: `painters/stair_view_painter.dart`, drawing the geometry the stair agent wrote | the flight in profile, which a plan does not show |
| `aggregate_iso.dart` + `aggregate_iso_geometry.dart` | 400 + 149 | a grain against a known cube | geometry ported; painter ported as `painters/aggregate_iso_painter.dart` | the aggregate's size by eye, not by reading a number |
| `slab_panel_3d.dart` | — | the panel opened out, cover and thickness | ported: `painters/slab_panel_3d_painter.dart` | how far the steel sits from the face |
| `design/site_plan.dart`, `design/polygon_plan.dart` | 461 + 383 | the site and its boundary with the columns at their coordinates | partial: `painters/plan_painter.dart`, `engine/input/project/site_geometry.dart` | column positions on a plot that is not a rectangle |

The two refused files are 2216 lines between them. They are recorded here so the
sweep is not run again and the refusal is not reopened by accident.

## `design/iso_frame.dart` against `painters/frame_section_painter.dart`

Looked at both before porting anything.

`iso_frame.dart` is an illustration of a frame, not a drawing of one: its bay,
storey, beam, column and slab sizes are constants in the file (6.0 m, 3.0 m,
0.6 m, 0.4 m, 0.2 m), and the rest of it is presentation - a glow from the top,
line work that fades towards the base, a soil hatch, grid bubbles, a bay chain.

`frame_section_painter.dart` draws the model: every member at its own b×h, the
joints cast, the supports, the nodal loads, and the envelope's numbers written on
it.

**Nothing ported.** The deck's painter already carries the decision - which
member is bigger than which, and what it carries - and what is left in the old
file is a picture with dimensions that came from nowhere. Porting it would put
6.00 m bays on a screen for a building whose bays are not 6.00 m.

## `stair_view`: what the five views are for, and what the painter may compute

The geometry is the stair agent's `engine/design/stair/stair_drawings.dart`
(pure Dart, millimetres, y up). The painter draws it and computes the fit:
the scale, the centring, the y-flip, a circle's radius from its own diameter,
and a dimension tick's midpoint. **Every number on the drawing is already in
the geometry** - a painter that multiplies two model numbers to find a position
is a second source of truth for the same drawing.

The decision each view serves, in one line each:

| view | the decision it serves |
| --- | --- |
| plan | how the stair is walked, and which way the steel runs, from above |
| side view | how deep the waist is and where the bars sit inside it - the two numbers a plan cannot show and a builder cannot guess |
| elevation | which flights exist and how they turn, at the storey's own height |
| section | the thickness and the cover the bars are laid to, cut across the flight |
| detail | one step at 1:10, where the waist, the cover and the bar are big enough to measure |

Three things the painter had to settle that are presentation, not design:

1. **A label's size is clamped.** The geometry gives a label its height in model
   millimetres so that at one paper scale every view reads the same. A card fits
   one view to its own box, so the step detail drew `t 150` across a third of
   the card. Clamped to 7-15 px, the detail and the plan read the same way.
2. **Notes go in a numbered block.** `isNote` texts are sentences about the
   drawing, not marks on it; at a card's scale their anchors land in whatever
   corner. They print numbered below the drawing, as the geometry's own doc says
   the sheet prints them.
3. **A label is pulled back onto the canvas** rather than cut by its edge: the
   section's `t 150` printed as `t 15` when it stood outside the last tick.

## Two defects in the stair geometry, for the stair agent

Found by looking at the render, not by reading the code:

1. **The elevation's labels collide.** `HALF LANDING 1.50` and `FLIGHT 1 · 9
   risers` are anchored a few millimetres apart and print as
   `HALF LANDING 1.5FLIGHT 1 · 9 risers`. The anchors are geometry's.
2. **`phi12` is printed where `Ø12` is meant** (`S1 phi12 @ 200` on the detail).
   A symbol, spelled out, on a shop drawing.

## `influence/building_frame_view.dart` — what is in it, and what is mine

Read before porting anything. The file is **579 lines of screen**, not a
drawing: a `StatefulWidget` holding an axis picker (`X`/`Y`), a line picker, a
support picker, chips and a `setState` on every change, and it hands the picture
to `frame_painter.dart` (already ported here as `painters/frame_section_painter`)
plus the influence painters (also ported). Its own header says what it does:
the project's own grid, its members at their real sections, turned into a frame
the frame engine solves, and every number on it the result of a full solve.

So the split is the usual one: the **screen** belongs to whoever owns screens,
and the **drawing** is what this branch owes. The drawing's decision, in one
line: *which member carries what* - the grid line's frame with each member at
its own b x h and the solved envelope written on it, which a single beam's line
cannot show.

What is already here for it: `engine/design/frame/frame3d.dart` (the frame
engine), `engine/design/frame/frame_envelope.dart`, and
`painters/frame_section_painter.dart`. What is not: the step that turns the
building's grid into a `Frame` - the old app did it in `building_frame.dart`,
which has not been looked at yet.

Not started. The next run reads `building_frame.dart` first, writes the decision
line above into a commit, and only then draws.

## The guard that is not green yet: a label on a line

Written and run, and it found one: on the plan, `2.37 m` sits across a step
line. The check is the intersection of every label's box with every concrete,
rebar and hidden line - a dimension may break its own dimension line (its
background does that on purpose), but it may not break a structural one.

It is not committed as a passing test, because it is not passing: the plan's run
dimension has to move clear of the step lines before the guard can be turned on.
The painter already records what the check needs (`paintedLabelRects`,
`paintedLabelTexts`, `paintedLines`).

## The line-weight rule needs one more distinction

`concrete is heavy, everything else light` holds on the detail and not on the
plan: a plan's step lines are concrete edges and they are light on purpose - a
plan with every going drawn heavy is a black rectangle. The geometry has one
`concrete` layer for both the outline and the divisions, so the rule is tested
on the detail, where every concrete line is a face. Before it can be global the
layer set needs an outline and a division, and that is the stair agent's
contract, not this branch's.

## The label-on-a-line guard: the list it found

Run over the five stair views on A3, it reports thirteen collisions:

First run: thirteen. After the painter steps a label off a line (up first, then
down, then sideways, sixteen tries), seven are left:

| view | label |
| --- | --- |
| side view | `S2 TOP` (twice), `SLOPE 29.3 deg` (three times) |
| elevation | `HALF LANDING 1.50 m` |
| section | `RISER 167` |

The plan and the detail are clean. Each of these is a label whose box crosses a concrete or bar
line - the fault that put `2.37 m` across a step line, fixed by moving the
dimension rather than the label. They are geometry anchors, so they are the
stair agent's to place; the painter moves a label a few pixels off a line but it
cannot invent room the anchor does not have.

The guard is not committed until the list is empty.

## A dimension measures inside the entity; the dimension line may sit outside it

The distinction a test needs, or it fails on every correct dimension: the two
points a dimension measures are features, and they lie inside the drawing. The
line the number is printed on is offset outside the drawing on purpose, so it
is not a thing to check against the drawing's bounds.

What is worth checking, and now is: both measured points lie inside the box the
view's solid marks occupy, and both ends of the dimension line reach that box
along a witness. A dimension that measures nothing - the sample stair's `RUN`
and `RISE` in the side view, `STOREY` in the elevation, `t 150` and `c 20` in
the section - is dropped and named on the sheet rather than moved to look
right. Moved, it would be a number a builder cuts to.

Two causes, and they are not the same fault:

- The section's `t 150` and `c 20` sit at x = 1480 and x = 1220 in a section
  1100 wide: coordinates left over from a wider section. A stale number reads
  as a right one, which is worse than a line in the air.
- The side view's `RUN` and `RISE` end on the ground level at x = 5043, where
  the stair has risen to y = 2833. The point is a projection onto a level line
  the geometry does not draw out that far. The fix is an extension line from
  the feature, in `stair_drawings.dart` - the painter already reads
  `SheetLayer.dim` segments as guides and will draw the dimension again the
  moment they exist.

## A pale sheet is a rejected sheet: check at print size, never on a thumbnail

The rule, in his words: a pale, unclear sheet is rejected. A line that shows at
100% disappears at 40%, so a thumbnail is evidence of nothing - and a downscaled
preview is what made a hairlined sheet look acceptable for a whole session.

Checked at 300 dpi on A3, three things, in `test/painters/print_size_test.dart`:
the thinnest line is at least 1.5 px (0.127 mm), the smallest text is at least
the 2.5 mm floor, and the raster is dark ink rather than a ghost (darkest pixel
under 60 of 255, and enough of the page carrying ink to be a drawing).

What the check found, the moment it ran: `DrawingScale` held one number for two
units. `pxPerMm` was pixels per **model** millimetre and `strokePx`/`textPx`
multiplied **paper** millimetres by it, so at 1:30 a 0.18 mm pen came out
0.07 px - a hairline, invisible on paper, which is exactly the complaint. The
type now carries both: `pxPerMm` for model, `paperPxPerMm` for paper, and `px()`
is paper because that is the unit a pen weight and a text height are written in.

The consequence, and the next thing to fix: text now prints at its paper size,
and the composed sheet's cells are still laid out around text measured as if it
were drawn at its model size. The extents are measured with a real `TextPainter`
now, but the notes and captions need to be a measured block under each drawing
rather than free labels inside the cell - until they are, the sheet is crowded.

---

# ملاحظات مفتوحة — مكتوبة عشان تتعرف، مش عشان تتصلح دلوقتي

## ١) التطبيق لسه بيطبع أرقام محدش دخلها — وده مش عيب شاشة واحدة

**الملاحظة:** فيه قيم افتراضية بتتحط بدل قيمة مش مدخلة، والقيمة دي بتوصل ورق التنفيذ. المستخدم بيفتح مشروع جديد، بيدخل حاجة واحدة، والتطبيق بيطبع ورقة مليانة أرقام — مش أرقامه.

**اللي اتصلح:**
- `lib/engine/input/project/project.dart` — الـmigration كانت بتكتب `floors ?? 5` و`storeyHeightM ?? 3.1`. اتشالت (`839f992`).
- `lib/state/app_state.dart` — `model` كان بياخد `floors ?? 1` · `storeyHeightM ?? 3.1` · `columnSideM ?? 0.50` · `beamWidthM ?? 0.25` · `slabThicknessM ?? 0.14`. الستة اتشالوا، و`model` بقى `null`، و`modelGaps` بيسمّي كل ناقص (`b0bc57c`).

**اللي لسه:**
- `lib/engine/input/project/project_inputs.dart`: `slabPlasterMm` · `beamPlasterMm` · `columnPlasterMm` · `footingPlasterMm` · `durabilityCoverMm` — كلهم `a.number('cover', ..., 0)`، و`aggregateSizeMm` = `a.number('cover', 'aggregateSize', 20)`.
- **والرقم الكامل مش معروف.** فيه موديولات تانية (الأحمال، الزلازل، الكمرات، القواعد) غالبًا فيها نفس النوع. **اللي محتاج يتعرف: كام قيمة افتراضية بتوصل مخرَج، وفي أي موديول.**

**الإصلاح المطلوب:** الحقل يبقى `double?`، والقيمة الناقصة تروح `Check` بحالة `notComputed` مع اسم الناقص — مش صفر ومش رقم بديل. و`Project.has(module, key)` هو اللي يقرر، مش `??`.

**والتست المطلوب:** مشروع جديد بلا أي إدخال → الورقة تطلع فاضية **بسبب مكتوب**، مش مليانة أرقام.

## ٢) `not computed` مقابل `FAIL`
شاشات لسه بتعرض `FAIL` على حقل مش مدخل. الحقل الناقص مش فشل: هو «مش محسوب». يتصلح في كل شاشة، مش في البلاطة بس.

## ٣) `beams` لسه مش منقولة
القالب (`lib/widgets/design_screen.dart`) والرسمة (`beam_section_drawing.dart`) جاهزين. الشاشة نفسها لسه.

## ٤) `98deb384` مش في الريبو
مذكور في نقاش، ومش موجود كـobject. ماتدفعش.
