# Findings

What was looked at, what was decided, and why — so the next sweep does not
re-do the looking.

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
| `design/stair_view.dart` | 284 | the stair on a canvas from `stair_drawings` | not ported — the stair agent owns it | the flight, which a plan does not show |
| `aggregate_iso.dart` + `aggregate_iso_geometry.dart` | 400 + 149 | a grain against a known cube | geometry ported; painter ported as `painters/aggregate_iso_painter.dart` | the aggregate's size by eye, not by reading a number |
| `slab_panel_3d.dart` | — | the panel opened out, cover and thickness | ported: `painters/slab_panel_3d_painter.dart` | how far the steel sits from the face |
| `design/site_plan.dart`, `design/polygon_plan.dart` | 461 + 383 | the site and its boundary with the columns at their coordinates | partial: `painters/plan_painter.dart`, `engine/input/project/site_geometry.dart` | column positions on a plot that is not a rectangle |

The two refused files are 2216 lines between them. They are recorded here so the
sweep is not run again and the refusal is not reopened by accident.
