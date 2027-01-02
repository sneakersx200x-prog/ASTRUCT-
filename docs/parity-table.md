# Engine parity — code and wiring

**Head: `fa2db3f73` (`integ/staging`, 2027-01-02 10:09 +0200).**
Every number here was measured on that tree. A number without a head is a number about a
tree that no longer exists; this file carries its head so it cannot be read as current
after the next commit.

## What is counted

Two things per engine, and they are different questions:

- **Implements the code** — its numbers rest on a clause with a printed page (**C**), a
  clause without a page or not read (**C\***), a mix of the clause and the workbook's cells
  (**M**), or a printed code table as data (**T**). Engines that copy the workbook, compute
  with no clause, solve a structure, or only glue are *not* code engines and are not in
  these counts.
- **Wired** — a chain of real references reaches it from `lib/main.dart`, where an import
  counts only if the importing file also names one of the imported file's declarations.
  An unused import is not an edge. A file called only from `test/` is **not** wired.

**A C mark means the file cites a clause and a printed page. It does not mean the clause
matches the code, and it does not mean the number was re-derived from the clause's text.**
This file records where a number comes from and whether the app can reach it. It does not
verify the arithmetic.

## The two numbers

| | engines |
|---|---|
| **Code engines that are wired** | **73** |
| **Code engines that are not wired** | **12** |

## The twelve, with why

| engine | clause | why it is still unwired |
|---|---|---|
| Corbel | 4-2-2-5 ص.4-34…4-35 | **needs an input that does not exist** — `CorbelInput` is hand-built; the project has no corbel element and no screen asks for one |
| Deep beam | 4-2-2-7-1 ص.4-40…4-42 | **needs an input that does not exist** — `DeepBeamInput`; no deep-beam element in the model |
| Fence pad | one clause, no page | **needs an input that does not exist** — no fence post in the building model |
| Wind special cases | 7-6-5…7-6-11 | **needs an input that does not exist** — each case sits behind its own parameter and the wind screen asks for none of them |
| Element combinations | Table 3-1 / 3-2-1-1 | **deferred** — `element_combinations.dart` is new on this head and no path calls it yet |
| Clear spacing | 7-3-3-1(ب) p.7-6 | **deferred** — zero calls in `lib/`; the requirement it would apply is already `spacingRequirement` |
| Slab yield line | 6-2-1-4 p.6-10 | **needs a design decision** — an alternative to the coefficient method; when it may govern is a product choice, and it must never be the default |
| Column seismic detailing | 6-8-2-2-3 / 6-8-2-3-2 | **deferred** — the ductility level is already in the project (`seismic_inputs.hasDuctilityLevels`); the column path never calls it |
| Cases for a line | eq 3-1 + wind/seismic | **deferred** — the line is still designed on one load number (1.4 D + 1.6 L) |
| Wind gates | table-use conditions | **deferred** — the gates exist and nothing asks them before a table is read |
| Joint design | 6-8-2-3-2 p.6-87 | **deferred** — the joint painter draws it, and the painter is not reached from `main.dart` |
| Combined-footing rigidity | 6-7-3-1/6-7-3-2 | **the whole path is dark** — `combined_footing_engine` calls it, but **nothing in `lib/` ever constructs a `CombinedFootingDesign`**: `tryFrom` has no caller, and `combinedFootingPlate` / `combinedFootingElementSchedule` have none either |

## File counts on this head

`deck/lib`: **557** `.dart` files.

| | files | of which under `lib/engine/` (264) |
|---|---|---|
| reached from `main.dart` | **457** | 211 |
| reached only from a screen / report / painter | 17 | 3 |
| called from `test/` only | 63 | 39 |
| zero calls in `lib/` | 20 | 11 |

Not wired = 63 + 20 = **83** files; wired = **474**. (Platform-conditional `*_web.dart`
files are part of the web build and are counted as wired, not dead.)

## How this was measured

- Parsed all 557 `lib/` files and the `test/` tree: imports, exports, parts, top-level
  declarations, and identifiers with comments and string literals stripped.
- Edge A→B requires A to import B **and** name one of B's declarations (a call or a type).
  Duplicate names across files resolve to the one the importing file actually imports.
- Roots: `lib/main.dart`; then `lib/screens/`, `lib/report/`, `lib/painters/` as the `ui`
  roots the brief allows.
- **Limit of the method:** a file that is only *named* by a function nobody calls still
  counts as reached, because the reference is real. `combined_footing_engine` is the case
  that exposed it: the DXF and the schedule both take a `CombinedFootingDesign`, so the
  engine is reached, but nothing ever builds the object. Read "wired" as "a live path names
  it", and treat an engine whose only callers are parameter types as suspect.
- Cross-checks: every not-wired file was re-tested for a text reference from a wired file,
  and the flagged cases were read and settled by hand. `beam/section_properties.dart` is
  imported by `beam_design.dart` and never used; `quantity_reasons.dart`'s only public
  function has no caller; `engine/input/project/project_store.dart` and
  `storage/project_files*.dart` are a second copy of the store the app actually uses
  (`lib/state/project_store.dart`, `lib/state/project_files.dart`).

## Moved since the `33eebac88` cut

- Wired in: panelled beams (new `panelled` screen), α at a column (from `column_engine`),
  pile-cap rows as checks (from `checks_for_model`), torsion input, the site resolver.
- The combined-footing pair went the other way: it was counted wired and is not, for the
  reason in the table above.
- Per-element row tables from the earlier cuts are **not** carried over. They listed 244
  files whose status changed on this head (18 files added, 2 removed), and a row that was
  true at `33eebac88` is not a row a reader can act on at `fa2db3f73`. The engine-level
  counts above are the part that is measured on this tree.
