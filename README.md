# ASTRUCT

Clean rebuild of the RC design suite: the engines, the exports and the
dictionary, on the ASTRUCT design deck.

## What is here

- `apps/mobile_app/lib` — the engineering code carried over from the previous
  tree: the design engines, the PDF and DXF exports, and `l10n.dart`. It does
  not include the interface, which is being built again on the deck.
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
