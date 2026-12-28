# Measurements

Numbers this repository measured, with the date they were measured and the test that measures them.

A measurement test writes its block here under its own marker, so re-running it
updates its entry instead of appending a second copy. This file is a record: it
is read by a person. The numbers that must not move have a guard test beside
them - `alpha_at_pinned_base_test` and `report_line_matches_alpha_test` are the
two, and both were proved to fail when the number they hold was changed.

## Running the engine suite

Run whole, it dies in flutter_tools at about two minutes ("Bad state: Cannot
close sink while adding stream"). That is a crash in the tool, and it hides
whatever ran after it - a red test past the crash is never reported. So the
suite runs in halves: `deck/tool/test_engine.sh`, which prints both counts.

<!-- alpha-635 -->
### Eq 6-35 alpha on the five-storey model

Measured 2026-12-28 by `test/engine/*_test.dart`.

Building 3x5 m by 2x6 m, 5 storeys, 250x500 column, fcu 30. The hand-entered alpha was 2 at the top and 3 at the base.

- C1 at (0.0, 0.0): alpha top 0.801 / bottom 10.000
- C2 at (0.0, 6.0): alpha top 0.551 / bottom 10.000
- C3 at (0.0, 12.0): alpha top 0.801 / bottom 10.000
- C4 at (5.0, 0.0): alpha top 0.518 / bottom 10.000
- C5 at (5.0, 6.0): alpha top 0.400 / bottom 10.000
- C6 at (5.0, 12.0): alpha top 0.518 / bottom 10.000
- C7 at (10.0, 0.0): alpha top 0.518 / bottom 10.000
- C8 at (10.0, 6.0): alpha top 0.400 / bottom 10.000
- C9 at (10.0, 12.0): alpha top 0.518 / bottom 10.000
- C10 at (15.0, 0.0): alpha top 0.801 / bottom 10.000
- C11 at (15.0, 6.0): alpha top 0.551 / bottom 10.000
- C12 at (15.0, 12.0): alpha top 0.801 / bottom 10.000

<!-- /alpha-635 -->

<!-- columns-halving -->
### The sheet x0.5 against the frame

Measured 2026-12-28 by `test/engine/*_test.dart`.

Rows: 24, section changed in 18, grew in 18.
Steel: 3215 -> 4580 kg (42.4%).
Concrete: 28.80 -> 36.71 m3 (27.5%).
Largest step: C1-G2: 350x350 -> 450x450.
C1-G1: sheet 31.25 -> frame 62.51 kNm, mdX 62.51, 450x450, steel 237 kg.

<!-- /columns-halving -->

<!-- base-alpha-steel -->
### What alpha = 10 at the base costs the whole building

Measured 2026-12-28 by `test/engine/*_test.dart`.

Five storeys, 3x5 m by 2x6 m, 250x500 column, fcu 30, ends case 2.
Steel with the foundations designed for moment: 3957 kg.
Steel with every base end at alpha = 10: 5810 kg (+46.8%).
Sections bigger in 20 of 24 groups.

- C1-G1: pinned 500x500 342 kg (H_e/H_o 2.24) · resisting 450x450 204 kg (H_e/H_o 1.24)
- C1-G2: pinned 450x450 159 kg (H_e/H_o 2.24) · resisting 450x450 137 kg (H_e/H_o 1.24)
- C2-G1: pinned 500x500 375 kg (H_e/H_o 2.17) · resisting 450x450 204 kg (H_e/H_o 1.17)
- C2-G2: pinned 400x400 131 kg (H_e/H_o 2.17) · resisting 350x350 90 kg (H_e/H_o 1.17)
- C3-G1: pinned 500x500 342 kg (H_e/H_o 2.24) · resisting 450x450 204 kg (H_e/H_o 1.24)
- C3-G2: pinned 450x450 159 kg (H_e/H_o 2.24) · resisting 450x450 137 kg (H_e/H_o 1.24)
- C4-G1: pinned 550x550 331 kg (H_e/H_o 2.16) · resisting 450x450 204 kg (H_e/H_o 1.16)
- C4-G2: pinned 450x450 137 kg (H_e/H_o 2.16) · resisting 400x400 131 kg (H_e/H_o 1.16)
- C5-G1: pinned 550x550 331 kg (H_e/H_o 2.12) · resisting 500x500 246 kg (H_e/H_o 1.12)
- C5-G2: pinned 400x400 131 kg (H_e/H_o 2.12) · resisting 300x300 86 kg (H_e/H_o 1.12)
- C6-G1: pinned 550x550 331 kg (H_e/H_o 2.16) · resisting 450x450 204 kg (H_e/H_o 1.16)
- C6-G2: pinned 450x450 137 kg (H_e/H_o 2.16) · resisting 400x400 131 kg (H_e/H_o 1.16)
- C7-G1: pinned 550x550 331 kg (H_e/H_o 2.16) · resisting 450x450 204 kg (H_e/H_o 1.16)
- C7-G2: pinned 450x450 137 kg (H_e/H_o 2.16) · resisting 400x400 131 kg (H_e/H_o 1.16)
- C8-G1: pinned 550x550 331 kg (H_e/H_o 2.12) · resisting 500x500 246 kg (H_e/H_o 1.12)
- C8-G2: pinned 400x400 131 kg (H_e/H_o 2.12) · resisting 300x300 86 kg (H_e/H_o 1.12)
- C9-G1: pinned 550x550 331 kg (H_e/H_o 2.16) · resisting 450x450 204 kg (H_e/H_o 1.16)
- C9-G2: pinned 450x450 137 kg (H_e/H_o 2.16) · resisting 400x400 131 kg (H_e/H_o 1.16)
- C10-G1: pinned 500x500 342 kg (H_e/H_o 2.24) · resisting 450x450 204 kg (H_e/H_o 1.24)
- C10-G2: pinned 450x450 159 kg (H_e/H_o 2.24) · resisting 450x450 137 kg (H_e/H_o 1.24)
- C11-G1: pinned 500x500 375 kg (H_e/H_o 2.17) · resisting 450x450 204 kg (H_e/H_o 1.17)
- C11-G2: pinned 400x400 131 kg (H_e/H_o 2.17) · resisting 350x350 90 kg (H_e/H_o 1.17)
- C12-G1: pinned 500x500 342 kg (H_e/H_o 2.24) · resisting 450x450 204 kg (H_e/H_o 1.24)
- C12-G2: pinned 450x450 159 kg (H_e/H_o 2.24) · resisting 450x450 137 kg (H_e/H_o 1.24)

<!-- /base-alpha-steel -->

<!-- column-lateral-cases -->
### Column steel on gravity alone against the lateral cases

Measured 2026-12-28 by `test/engine/*_test.dart`.

The building of lateral_column_wiring_test: 3 storeys, 3x5 m by 2x6 m, ends case 1, Cairo seismic.
Cases: seismic x, seismic x (e negative), seismic y, seismic y (e negative).
Gravity only: 4399 kg.
With the cases: 6242 kg (+41.9%).
Sections bigger in 12 of 12 groups.

<!-- /column-lateral-cases -->

<!-- beam-lateral-cases -->
### Beam steel on gravity alone against the frame moments

Measured 2026-12-28 by `test/engine/*_test.dart`.

The same building as the column measurement: 3 storeys, 3x5 m by 2x6 m, Cairo seismic, four cases.
Required steel area, gravity solve only: 10639 mm2.
With the frame's own beam end moments handed in: 20114 mm2 (+89.1%).
Lines that grew: 7 of 7.

<!-- /beam-lateral-cases -->
