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

A model reads `input/`, never the other way round. Where an input file still
reaches into `design/` — a project object with a `design()` convenience on it —
that edge is listed in the porting notes and is the next thing to cut.
