# The empty pages, and what each one is waiting for

Ten nav ids fall through to `PlaceholderScreen`. One sentence for all ten was
the same lie on every page: the beam engine is thirteen files with eight test
files behind it, and the code-tables page has no module at all. The page now
says which half is missing, and the sentence names the files it rests on.

Written on `deck/crack-width`. Counted on `76ecdad3`, before this change.

| id | label | what is in the repo | files / lines | test files importing it | what is missing |
| --- | --- | --- | --- | --- | --- |
| `layout` | Grid & layout | `lib/engine/design/layout/layout_engine.dart` (`suggestColumnLayout`, :1376) | 1 / 2,191 | **0** | the screen; and nothing calls `suggestColumnLayout` — no screen, no test |
| `loads` | Loads | `lib/engine/design/loads/` (`loads_engine.dart`, `combination_engine.dart`) | 3 / 1,411 | 1 | the screen |
| `slabs` | Slabs | `lib/engine/design/slab/` | 10 / 5,674 | 15 | the screen (the solid-slab screen exists on `deck-main`, not on this branch) |
| `beams` | Beams | `lib/engine/design/beam/` (design, crack, deflection, interaction, patterns) | 13 / 5,322 | 8 | the screen |
| `columns` | Columns | `lib/engine/design/column/` (design, biaxial, circular, seismic detail) | 4 / 2,996 | 3 | the screen |
| `footings` | Footings | `lib/engine/design/foundation/` (isolated, combined, bearing, fence pad, pile cap) | 6 / 4,078 | 13 | the screens for isolated, combined and fence pad; **the pile cap already has one** |
| `boq` | Quantities (BOQ) | `lib/engine/design/quantities/` (concrete parts, takeoff, materials, cost) | 7 / 1,606 | 3 | the screen |
| `mix` | Concrete mix | `lib/engine/design/quantities/mix_design.dart` + `lib/engine/design/aggregate/aggregate_engine.dart` | 2 / — (aggregate 1,206) | 3 (quantities) + 2 (aggregate) | the screen |
| `reports` | Reports | `lib/report/` (sheet builders, shell, fonts, Arabic shaping) | 11 / 4,053 | 6 | the screen: the sheets in one list, and the way out to a file |
| `tables` | Code tables | **no module.** Each table sits in the engine that uses it | — | — | the module *and* the screen |

"Test files importing it" is `grep -rl 'design/<area>/' test --include=*.dart`,
not a count of tests that exercise the area: a test can import an engine and
never call the function this page talks about. The `layout` row needs its own
reading, and the first version of it was too strong: the file is imported by
`slab_engine.dart` (`deflectionWaiver`), `concrete_quantities.dart`
(`polygonArea`) and `building_model.dart`, so parts of it are exercised through
those engines, and `test/engine/clause_promise_inventory.dart` tracks its
promised lines. What is true, and what the page says, is narrower: nothing calls
`suggestColumnLayout` - the suggestion entry point - and the file holds no
`main()` and no `test()`, so the suggestions themselves are unread.

## What the page says, and what checks it

- `lib/data/module_status.dart` — one entry per id: what exists, what is
  missing, in both languages, plus the repo paths the sentence rests on.
- `lib/screens/placeholder_screen.dart` — shows the two lines when the id has an
  entry, and the old generic sentence when it does not (a new nav id lands
  there, and the page still has to read as a page).
- `test/screens/module_status_test.dart` — five checks:
  1. every id that falls to the placeholder has an entry;
  2. every id in the map is still a nav id (a sentence for a page nobody can
     open is a sentence that rots);
  3. **every evidence path still exists** — a page that says "the engine is
     there" about a moved folder is worse than a page that says nothing;
  4. both languages written, and neither is the generic sentence;
  5. the page renders the specific line, and the fallback still renders.

## Deliberately not done

- **The nav was not touched.** `lib/data/nav_items.dart` and
  `lib/shell/app_shell.dart` are the Nav owner's files; this change adds no id
  and registers no screen.
- **No counts on the screen.** A number on the page (thirteen files, eight
  tests) would be stale the first time someone adds a file, and the test would
  either break someone else's build or have to be deleted. The page names the
  folder; the numbers live in this table, with the command that produced them.
