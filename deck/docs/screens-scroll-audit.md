# Every screen, and whether it scrolls

The frame tab was reported as a bare `Column` with the `Base` row below the edge
at 1080x2400. It is not: `lib/screens/frame/portal_frame_screen.dart:141-144`
returns `Material(type: MaterialType.transparency, child: ListView(...))`, and
the shell gives the page `Expanded` inside a `Column`
(`lib/shell/app_shell.dart:56`), so the list gets a bounded height and scrolls.

The audit below is the whole of `lib/screens/`. Seventeen `*_screen.dart` files,
two section widgets that are not pages, and no screen without a scroll view
except the placeholder, which is centered with `mainAxisSize.min` and is not in
the nav.

| file | scrolls | root | inputs on the page |
| --- | --- | --- | --- |
| `lib/screens/dashboard_screen.dart` | `return ListView(` :74 | ListView | none |
| `lib/screens/flat_slab_screen.dart` | `child: ListView(` :191 | Scaffold | 1 chip row |
| `lib/screens/inputs_screen.dart` | `return SingleChildScrollView(` :120 | Center | none (fields live in the sections) |
| `lib/screens/model_3d_screen.dart` | `SingleChildScrollView(` :146 | Center | none |
| `lib/screens/pile_cap_screen.dart` | `child: ListView(` :133 | Material | 1 field |
| `lib/screens/plan_editor_screen.dart` | `child: ListView(` :1079 | Scaffold | 3 fields |
| `lib/screens/projects_screen.dart` | `child: ListView(` :162 | Column | 2 fields |
| `lib/screens/walls_clause_guide_screen.dart` | `child: ListView.builder(` :33 | Material | none |
| `lib/screens/beams/beams_screen.dart` | `return ListView(` :56 | ListView | none |
| `lib/screens/column/columns_screen.dart` | `return ListView(` :234 | ListView | 1 field |
| `lib/screens/foundation/footings_screen.dart` | `return ListView(` :154 | Padding | 1 field |
| `lib/screens/foundation/tie_beams_screen.dart` | `return ListView(` :166 | Padding | 1 field |
| `lib/screens/frame/portal_frame_screen.dart` | `child: ListView(` :143 | Material | 1 field, 1 chip row, 4 chip groups |
| `lib/screens/project_data/project_data_screen.dart` | `return ListView(` :267 | Padding | 5 fields |
| `lib/screens/seismic/seismic_screen.dart` | `child: ListView(` :194 | Material | 5 fields, 3 chip groups |
| `lib/screens/slab/slab_screen.dart` | `return ListView(` :281 | ListView | 1 field |
| `lib/screens/placeholder_screen.dart` | no | Center, `mainAxisSize.min` | none, not in the nav |
| `lib/screens/inputs/floors_section.dart` | no | SectionCard inside `inputs_screen`'s scroll | 2 fields |
| `lib/screens/inputs/soil_section.dart` | `body: SingleChildScrollView(` :225 | Scaffold (a sheet) | 1 field |

## What was actually broken

The one page whose input could sit under the keyboard was the sheet-cell editor
in `lib/screens/inputs/soil_section.dart`: a `Scaffold` whose body was a bare
`Column` with an `autofocus: true` field. With the keyboard up the body is
shorter than the column and the Save button goes under it. Its body is now a
`SingleChildScrollView` (:225).

## What this table cannot say

The count of widgets below the edge at a given viewport is a measurement, and
this box has no Flutter SDK, so nothing here is measured. The measurement is
`test/screens_360_test.dart`, which now pumps every screen at 360x780 and at
1080x2400 and fails by nav id and size when a screen overflows;
`test/screens_scroll_guard_test.dart` catches the static half, a screen file
with no scroll widget at all.
