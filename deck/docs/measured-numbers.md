# Measured numbers

Every number this project quotes about the app is written here with the head it
was measured on, the fixture and the load that fixture carried, and the number
itself. A number without its fixture is a number that misleads: on 30 December
2026 a column section of 700 mm was reported as the reference building's, and it
was a fixture carrying 4200 kN of dead load a storey where the building carries
1772 - 2.4 times its own weight.

A number measured on a branch is that branch's, not the product's. It is written
with the branch it came from, and it is not repeated as the product's until it
has been measured on the product's own head.

## The reference building

15 x 12 m, three storeys, 3 x 2 bays, 500 mm columns, fcu 30 MPa, fy 400 MPa,
slab 140 mm, live load 2.0 kN/m2, dead load 6.895 (slab) + 3.395 (finishes,
plaster, partitions) = 10.29 kN/m2. Its own dead load is 1772 kN a storey.

| number | what it is | head | fixture and load | measured |
| --- | --- | --- | --- | --- |
| 12.853 kN/m2 | the factored design load, 1.4 x 6.895 + 1.6 x 2.000, the sheet's C32 | `9b79d7d20` (product) | the reference building's own dead and live | read from `LoadModel.factoredKnm2`, `load_model.dart:132` |
| 13.342 kN/m2 | (3-2) 1.50 (D + L) on the same dead and live: 3.8 % above (3-1) | port, commit `866e45df1` | the reference building's own dead and live | port branch, not the product |
| 600 -> 650 mm | the exterior Y beam lines' section when the design load moves from (3-1) to (3-2) | port, commit `866e45df1` | the reference building, its own loads | port branch, not the product |
| 650 -> 700 mm | C8-G1 when the column design moment stops being halved | port, commit `1ecaf0bd7` | a fixture carrying 4200 kN of dead load a storey, 2.4 x the building's own | **retracted** by `c2760ed12`: the section was the fixture's |
| 600 x 600 mm | the worst column on the building's own weight | port, commit `c2760ed12` | the reference building, its own loads: W = 9186.4 kN, Fb = 607.92 kN, worst column 3148.3 kN | port branch, not the product |
| 200.5 vs 12.31 kNm | C8's seismic moment at the base against its gravity moment | port, commit `c2760ed12` | the reference building, its own loads | port branch, not the product |
| 17 ties, 10 over the minimum | the tie beams of the reference building, designed on the frame's axial | port, commit `a1bf8fa76` | 3 x 2 bays, 500 mm columns, fcu 30, fy 400 | port branch, not the product |
| 137.81 kN -> 396 mm2 a face | the worst tie's axial and the steel it asks for, against 188 mm2 on cl 6-7-1's minimum | port, commit `a1bf8fa76` | the reference building | port branch, not the product |
| 1477.39 kN | the base shear the tie axials are checked against | port, commit `4d2c594b8` | the reference building | port branch, not the product |

## Not measured yet

- The column design moment share's effect on the product's own head. The three
  sites are `column_engine.dart:2418`, `:2555`, `:2649` at `9b79d7d20`; no
  section has been read back on the product.
- The governing gravity combination's effect on the product. Fourteen test files
  pin numbers that move with it, and 290 goldens exist; how many of those move
  is counted by a run, not by reading.

## Numbers said in the 30 December review, and where each stands

| number | what it is | head | fixture and load | measured |
| --- | --- | --- | --- | --- |
| 0.5 / 1.0 | the share of its own end moment a column group is designed on | `9b79d7d20` (product) | none: read from `column_engine.dart:2418`, `:2555`, `:2649` | read, not measured |
| 44 / 826 | commits the port is ahead of the common ancestor / the product is | `c2760ed12` vs `9b79d7d20` | merge base `fc41146ba` | counted with `git rev-list --count` |
| 73 files, +3513 / -221 | the 44-commit range | same | `git diff --stat fc41146ba..c2760ed12` | counted |
| 385 files, +6020 / -17418 | a range quoted on 30 December | unknown | does not reproduce on `ASTUCT-` | **retracted**: measured on an older copy of the repository |
| 599 commits | the product's lead over the common ancestor, as quoted | unknown | does not reproduce | **retracted**: the product is 826 ahead of `fc41146ba` |
| 290 | golden PNGs under `deck/test` | `9b79d7d20` | none | counted with `git ls-tree` |
| 14 / 4 | test files pinning `12.853` or `factoredKnm2` / pinning `designLoadKnm2` | `9b79d7d20` | none | counted with `git grep -l` |

## The rule

1. A number goes in this file with its head, its fixture, the fixture's load and
   the number.
2. A number copied from a commit message keeps that commit's fixture and is
   marked as that branch's.
3. A number whose fixture turns out to be wrong is struck through and the
   correction is written beside it. It is not deleted: whoever read the old
   number needs to find it and the reason it changed.

## Lost: the beam branch

`beam/table410-row` (36 commits, head `6333dd259b3f53cabebb1a970bd4e0aa7f9630a7`)
is not on the remote and not in any copy here: `git ls-remote origin` returns
no such ref, `git cat-file -e 6333dd259` fails, and the bundle
`beam-table410-row-5be44a4e.bundle` is not on this machine.

What is lost is presentation and edge work, not the core: the capacity check
itself is on the head - `beam_design.dart:726`, `saggingOk = r.muLimBottom >=
mu` and `hoggingOk = r.muLimTop >= asNeg`, applied as an acceptance condition
in the sizing loop. What the sheet prints is a different question (see the
row-labelling item), and that is a report change, not 36 commits of engine.
