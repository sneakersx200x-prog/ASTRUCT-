# ASTRUCT

Clean rebuild of the RC design suite: the engines, the exports and the
dictionary, on the ASTRUCT design deck.

## What is here

- `deck/lib/engine` — the design engines, the clause tables, the dictionary and
  the verdict shapes. This is the only copy: the carried-over tree that the
  engines were ported out of (`apps/mobile_app`) was deleted once nothing under
  `deck/` imported it, because two copies of a design engine with nothing
  comparing them is how a correct number on one screen and a wrong one on
  another ships.
- `deck/lib` — the interface, rebuilt on the ASTRUCT design deck.
- `packages/` — the workspace the app already declared: engineering_core,
  engineering_units and validation carry code; the rest are placeholders.

## What the carry-over actually cost

The engines do not stand alone. Taking the 20 design engines, the PDF/DXF
exporters and the dictionary pulled 372 of the previous tree's 429 library
files: the engines import project models, stores and screens, and those import
more. `flutter analyze` reports 0 errors on what is here.

## Gate

`.github/workflows/analyze.yml` runs `flutter pub get` and
`flutter analyze --no-fatal-infos`, then fails if any `error •` line appears.
