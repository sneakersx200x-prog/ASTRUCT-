# Pile cap crack: the sheet's form against cl. 4-3-2

Measured 2026-12-27 on branch `deck/crack-width`, commit before the change
`52f3557f`, after `9d949b62`.

## What was wrong

`lib/engine/design/foundation/pile_cap_engine.dart` carried the crack width four
times, all with a fixed `0.9 d` lever arm and none with the cracking-moment
term:

- the design pass (`fs = M/(As 0.9 d)`, `wk = 1.7 s_rm f_s/E_s`)
- the bar-option pass (the same equation written out again)
- `_asForCrack`, the closed-form inverse of it
- `wkFlexureOnly`, the fourth copy

[4-85] on p.4-67 is `eps_sm = (f_s/E_s)(1 - b1 b2 (M_cr/M)^2)`. The sheet's form
is that equation with the bracket dropped, so it reports a width for a section
that never cracked.

For a 5200 x 1500 mm cap: `M_cr = f_ctr I_g / y_t ~ 6400 kNm` against a service
moment of ~900 kNm. The section is uncracked by a factor of seven, the bracket
is negative, and there is no width to report. The sheet's form therefore sized
steel for a crack that cannot open.

## The difference, cap by cap

The app designs one cap at a time (`quantity_board` takes a single `pileCap`),
so "the whole building" is a sweep over the positions, pile counts, loads,
thicknesses and bar diameters the engine supports. `columnType` moves punching
(alpha of 4-46-a), not the moment, which is why the three positions print the
same numbers here.

| cap | fs before | fs after | wk before | wk after | As crack before | As provided before | bars before | bars after |
|---|---|---|---|---|---|---|---|---|
| col1/9 piles/Pu 4000 | 138.0 | 264.4 | 0.198 | 0.000 | 18453 | 3564 | 59 | 29 |
| col1/9 piles/Pu 6000 | 162.8 | 264.0 | 0.199 | 0.000 | 23492 | 4531 | 75 | 44 |
| col1/9 piles/Pu 9000 | 190.8 | 267.1 | 0.200 | 0.138 | 30154 | 5800 | 96 | 66 |
| col2/9 piles/Pu 4000 | 138.0 | 264.4 | 0.198 | 0.000 | 18453 | 3564 | 59 | 29 |
| col2/9 piles/Pu 6000 | 162.8 | 264.0 | 0.199 | 0.000 | 23492 | 4531 | 75 | 44 |
| col2/9 piles/Pu 9000 | 190.8 | 267.1 | 0.200 | 0.138 | 30154 | 5800 | 96 | 66 |
| col3/9 piles/Pu 4000 | 138.0 | 264.4 | 0.198 | 0.000 | 18453 | 3564 | 59 | 29 |
| col3/9 piles/Pu 6000 | 162.8 | 264.0 | 0.199 | 0.000 | 23492 | 4531 | 75 | 44 |
| col3/9 piles/Pu 9000 | 190.8 | 267.1 | 0.200 | 0.138 | 30154 | 5800 | 96 | 66 |
| col1/4 piles/Pu 3000 | 129.9 | 263.5 | 0.199 | 0.000 | 16920 | 3262 | 54 | 25 |
| col1/4 piles/Pu 4500 | 152.5 | 262.5 | 0.197 | 0.000 | 21482 | 4169 | 69 | 38 |
| col3/4 piles/Pu 3000 | 129.9 | 263.5 | 0.199 | 0.000 | 16920 | 3262 | 54 | 25 |
| col3/4 piles/Pu 4500 | 152.5 | 262.5 | 0.197 | 0.000 | 21482 | 4169 | 69 | 38 |
| col1/9/Pu 6000, t 1800 | 150.4 | 263.8 | 0.198 | 0.000 | 20931 | 4048 | 67 | 36 |
| col1/9/Pu 6000, phi 25 | 145.0 | 266.0 | 0.194 | 0.000 | 26019 | 5098 | 54 | 28 |

Steel falls by roughly 40 to 55 per cent. The old check was conservative, not
unconservative: it added steel the code does not ask for.

## What the direction was

The `0.9 d` lever arm is the smaller effect and it errs safe: the cracked
section's arm `d(1 - k/3)` is larger than `0.9 d` for the light steel a cap
carries, so the sheet's arm overstates `f_s`. The dominant difference is the
missing bracket, and it runs the other way: it invents a width, so the sheet's
form demanded steel for a crack that does not open.

## Recorded, not fixed

- The engine's header claimed `test/pile_cap_parity_test.dart` existed. It did
  not, so nothing pinned these numbers. The file exists now and holds the crack
  block to the module and the sweep to its table; the geometry and flexure
  blocks still have no cell-by-cell test against the sheet.
- The pile cap has no screen, no report and no dashboard card: `PileCapResult`
  and `designPileCap` are used only inside the engine. A number that is computed
  and displayed nowhere cannot be caught by a reader, which is how a 40 per cent
  steel difference stayed invisible.
- `exposureWmaxMm` still defaults to 0.20 in `PileCapInput`, which is the app
  choosing an exposure section for the engineer. It should be null until
  entered, with the crack row saying so, as the beam's does.

## Recorded, not fixed: the cap's verdict has four states where the deck has seven

`CapVerdict` (`pile_cap_engine.dart`) carries `withinLimit`, `overLimit`,
`notComputed`, `notApplicable`. The deck's own verdict set has seven, including
`review`, `silent` and `notChecked`. The consequence is that a cap's page cannot
express "this row was reviewed and is not a pass", and nothing on the page can
stop a sheet from leaving: `overall` is a sentence, not a gate.

Tracked in `todo-01MAW9XC6C3M2C4YYBYASPEDB3`; not done in this branch.

## Fixed here, recorded because the shape recurs

- **One-way shear judged one direction.** The row took `shearStressX` and a
  sentence that said "the cap is square so both axes give the same figure". The
  engine already had `shearOk` over both ratios, and `shearStressY` was computed
  and read by nobody. A rectangular cap with the larger shear in y printed PASS.
  The row now shows both sections and both stresses, takes the larger demand,
  and its verdict is `shearOk`; the "square" sentence appears only when the
  length equals the width.
- **Quantities assumed a square.** Formwork was `4 L t` (a square's four faces
  whatever the width is) instead of `2 (L + W) t`; bottom steel was one
  direction's bar count twice at the short dimension twice instead of each
  direction at its own length and count; top steel the same. A rectangular cap
  was over-measured in formwork and under-measured in steel. The concrete volume
  was already right, which is how a block of quantities can disagree with itself.
