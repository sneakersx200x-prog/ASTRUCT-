# The plate kernel

A plate engine in `deck/lib/plate_kernel/`. Pure Dart, no Flutter, no packages.
It draws engineering plates in real millimetres and writes them as vector PDF,
DXF R2000 and SVG.

## The six layers

| Layer | Files | What it owns |
|---|---|---|
| Drawing core | `geom` · `layer` · `entity` | Points, boxes, the eleven entity kinds, layers with pen weights from the printed set (0.13 to 0.70 mm) and four line types. Model millimetres only; nothing here knows a scale. |
| Paper | `paper` · `scale` | A0 to A4, ISO margins, the title block, and the fixed scale list 1:5 to 1:200. |
| Views | `plate_view` | `PlateView`: extent, smallest and modal text, marks, entities with their layer and weight - all measured from the entities, never written beside them. `PaperMap` is the only place model becomes paper. |
| Composer | `layout` | Packs views at a standard scale, both ways up, and takes the fuller sheet. A scale that prints any word under 2 mm is not a candidate: it splits into another sheet, and refuses by name when nothing fits. |
| Generators | `generators/stair_plate` | One element each. Takes the engine's own design record and derives the views, the marks and the schedule from it. |
| Export and check | `emit` · `export/{pdf,dxf,svg}` · `verify` | One primitive list feeds all three writers, so a sheet is one drawing three times. `SelfCheck` measures what came out. |

## What is built

* The kernel, all six layers, 12 tests in `deck/test/plate_kernel`.
* The stair generator: plan, section along each flight, transverse section, bar
  schedule. ST1 on A1 portrait at 1:10, 64.5 per cent fill.

## What is not

* Seven generators: slab, beam, column, footing, wall, frame, truss. The stair is
  the template; each takes its design record and produces plan, both sections,
  detailing and marks.
* Hatch patterns for earth and steel are defined and unused.
* A landing detail view for the stair.
* The bar schedule lives in a view placed by the composer rather than in a
  column of the sheet frame.

## Rules the code enforces

* A printed dimension is computed from the points its geometry is drawn from.
* One record per element, consumed by every view of it.
* A field the model does not hold prints as a ruled line.
* No scale that prints a word under 2 mm. Split or refuse; never shrink.
