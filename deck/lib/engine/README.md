# The engine layer

The calculation code, carried onto the deck and laid out in the three layers the
app is built around. Nothing here draws: there is no import of Flutter, of the
material library or of `dart:ui` anywhere under this directory, and the deck's
own screens are untouched by it.

- `input/` — what the models read. The project's own values (the building model,
  the site, the loads, the covers), and the shared tools every model uses: unit
  and number handling, the code tables, development and lap lengths, bar areas,
  spacing, and the workbook's expression evaluator.
- `design/` — the models that turn those inputs into results, one directory per
  element: beam, slab, column, foundation, stair, walls, wind, seismic, torsion,
  punching, geotech, loads and combinations, layout, aggregate, frame and the
  influence-line solvers, and the line analysis they share.
- `results/` — the verdict and citation shapes a design hands back.
- `section/` — the section itself, which is neither an input nor an element: the
  properties of a shape, the cracked and transformed stiffness of a
  reinforced-concrete one, and its moment-curvature curve. It reads nothing and
  is read by whatever needs a section; its own README says what it verifies.

`design/quantities/` is the takeoff, and it is held by two rules that are not
style preferences:

- **One source per quantity.** The bill's concrete total is the sum of its own
  parts, by construction, so it cannot disagree with the lines printed beside
  it. The footings, the columns and the pile cap are read from their own
  designs and never re-derived; the slabs and the beams - the two no design
  rolled up - are measured once, in `concrete_quantities.dart`. The materials
  takeoff is handed the bill's concrete figure and applies the sheet's 3 % to
  it, and the cost card multiplies what the bill printed. Nothing else in the
  tree knows a volume, and the old app's two concrete totals for one project are
  the reason.
- **An absent input is absent.** The material inputs are read from the project
  and named, one by one, when the project does not hold them. There is no
  fallback to the workbook's values, and one is not to be added back as a
  convenience: a bill for a building nobody described is worse than a screen
  that says what to enter. A member with no design is a line with no amount and
  the reason it has none - never a zero, which is a number somebody computed.

A model reads `input/`, never the other way round, and that holds with no
exceptions left: nothing under `input/` imports anything under `design/`. The
shared rules live in `input/tools` (the bar spacing rule, the concrete's tensile
strength, the wind tables), the verdict state a text names lives in `results/`,
the input classes and the enums they are made of live in `input/` beside the
values they hold, and the one `design()` a project object used to carry is an
extension on the design side. `test/engine/layer_guard_test.dart` holds both
rules: it fails on a widget import anywhere in this tree, and on any
`input`-to-`design` line at all.
