# Which engines came to `deck/` without their tests

The rebuild moved the engines from `apps/mobile_app/lib/` to
`deck/lib/engine/`. The code arrived; the tests mostly did not. A green suite
in `apps/mobile_app/` therefore says nothing about `deck/`.

Measured on `gh/deck-main` (fetch by URL, see `REPO.md`):

    deck/lib/engine/   160 files
    deck/test/         154 files
    engine files a test imports   119
    engine files no test imports   53

## The 53, by what they are

| kind | files |
|---|---|
| design and its inputs | 27 |
| drawing | 1 |
| quantities | 1 |
| models, helpers, tables | 24 |

## Moved so far

`layout_engine.dart` (2206 lines): the 64 tests from the old tree's
`layout_engine_test.dart` were moved here with one line changed, the import.
All 64 pass on this tree. That is the whole port: nothing else in the file
assumed the old tree's paths.

## The 27 design engines still without a test here, and the tests waiting in the old tree

"old tests" is the number of files under `apps/mobile_app/test/` that import
the same-named file there. A zero means the engine has no test anywhere.

| engine | old tests |
|---|---|
| aggregate_iso_geometry.dart | 0 |
| column_reference.dart | 0 |
| flat_slab.dart | 0 |
| loads_inputs.dart | 0 |
| slab_thickness_verdict.dart | 0 |
| wind_inputs.dart | 0 |
| beam_patterns.dart | 1 |
| slab_load_distribution.dart | 1 |
| slab_two_way_tables.dart | 1 |
| stair_bars.dart | 1 |
| wind_gates.dart | 1 |
| wind_project.dart | 1 |
| wind_special.dart | 1 |
| model_walls.dart | 2 |
| slab_panel_continuity.dart | 2 |
| stair_cover.dart | 2 |
| wall_interaction.dart | 2 |
| column_biaxial_check.dart | 3 |
| column_sections.dart | 3 |
| slab_ribbed_two_way_tables.dart | 3 |
| beam_interaction.dart | 4 |
| slab_deflection.dart | 4 |
| wind_engine.dart | 4 |
| column_interaction.dart | 6 |
| seismic_project.dart | 7 |
| combined_footing_project.dart | 12 |
| load_model.dart | 14 |

## What this means

**27 design engines have no test on the deck side today.** Six of them have no
test anywhere, in either tree. The other 21 have tests in the old tree that
were not moved with the code.

The order to work them is the order of what they decide: beams, columns, slabs,
footings, seismic, loads first; then the drawing; then the quantities. A
quantity that is wrong is a wrong number on a sheet; a section that is wrong is
a wrong building.

## How to check a single engine

    git fetch https://github.com/sneakersx200x-prog/ASTRUCT-.git \
      '+refs/heads/*:refs/remotes/gh/*'
    git grep -l "design/layout/layout_engine.dart" gh/deck-main -- 'deck/test/*'

An empty answer is an engine with no test on the deck side, whatever the old
tree says.
