# The steel bill of his workbook, row by row

Read from `formula_cells.csv.gz` in this directory: every formula cell of his
workbook with the value the file stored, dumped from `build280-c9e52218.xlsx`
(sha256 7f22a1d0b4bed9aadcf4b0ff3caac11a08e3f8cd11e382c952e9cc7ab7513cc5),
which is the file whose `BOQ!E32` is 22,427.9234772994 kg.

A name is not evidence of what a file holds, and neither is a total: every
figure below carries the cell it was read from.

## The comparison, line by line

The app's figures are the ones the schedule page prints on the building it
opens on (15 x 12 m, five storeys). "Before" is what the page printed before the
storey fix; "after" is that number times five for the two families the plan
holds one of, and is arithmetic, not a run.

| Line | App before | App after (computed) | His bill, net | Difference | Where it comes from |
|---|---|---|---|---|---|
| Slabs | 2,361.7 | ~11,808 | 8,649.14 | +3,159 | one storey, then the top strip: span/4 + 0.15 m each side (~0.5L) against his 0.4L, and a per-panel design against his per-m2 mass |
| Beams | 1,793.9 | ~8,970 | 6,009.09 | +2,961 | one storey, then the section and the bars: 105.5 kg a span against his 70.7 at the same 17 spans |
| Columns | 4,485.4 | 4,485.4 | 3,940.90 | +544.5 | the splice row, 2 x 1.3 Ld, against his 0.6 m a bar in CR |
| Footings | 3,425.7 | 3,425.7 | 1,544.96 | +1,880.7 | q_allow 150 against his 250: 1.77x the area and the concrete, and the steel follows; the dowel is 1.27 m against 0.824 |
| Tie beams | 0 | 0 | 622.50 | -622.5 | the app designs no tie beam, and says so on the cost page |
| Waste 8 % | named, not added | named, not added | +1,661.33 | | his E rows carry it; the app's schedule total is net and says so |
| **Total** | **12,066.7** | **~28,689** | **20,766.59 / 22,427.92 gross** | | |

Three of the five differences are basis (storeys, waste, soil), not errors.
The two that are engineering are the slab top-strip length and the beam's
section-and-bars, and both need the run that prints the rows.

## The bill's rows

| Cell | Element | kg, net | Formula |
|---|---|---|---|
| D20 | slabs, all diameters | 8,649.14 | `IF(sys_i=3,SUMPRODUCT(fl_mass,sl_apan),SUMPRODUCT(sl_mass,sl_apan))*n_floors` |
| D21 | hollow-block topping mesh (0 on a solid slab) | 0.00 | `(A_plan-A_bstrip)*2*(1000/hb_mesh_s)*d_s2^2/162.2*n_floors` |
| D22 | beam bottom bars | 2,310.63 | `SUM(bm_mbot)*n_floors` |
| D23 | beam top bars | 916.20 | `SUM(bm_mtop)*n_floors` |
| D24 | beam extra top bars | 1,154.80 | `SUM(bm_mext)*n_floors` |
| D25 | beam links | 1,627.46 | `SUM(bm_mstr)*n_floors` |
| D26 | column main bars | 2,596.87 | `SUM(co_mbar)` |
| D27 | column links | 1,344.03 | `SUM(co_mtie)` |
| D28 | footing mesh | 1,414.91 | `SUM(ft_mf)` |
| D29 | footing dowels | 130.05 | `SUM(ft_mdw)` |
| D30 | tie beams | 622.50 | `tb_mass` |
| D31 | stairs, from the schedule | 0.00 | `Schedules!J65` |
| D32 | **total net**, `SUM(stl_net)` | **20,766.60** | `SUM(stl_net)` |
| E32 | **total gross**, `SUM(stl_gross)` | **22,427.92** | `SUM(stl_gross)` |

Every E row is `D*(1+bq_misc/100)*(1+st_waste/100)`. E32/D32 is 1.08 exactly, so
`st_waste` (Tables!C81) is 8 % and `bq_misc` (Inputs!C88) is 0: **his 22.43 t is his
20.77 t net with his own 8 % waste on it**, not a different quantity.

## The slab panels

`Slabs!AU`, kg per m2, is `((BH+BJ) + 0.4*(BI+BK)) * 0.00785`: the two bottom
directions at full length, the two top directions at 0.4 of the span. That is a
designed mesh, not a full mesh top and bottom.

| Panel | Span | Area m2 | AU kg/m2 | kg a floor | As B/T x2 (mm2/m) | Bars |
|---|---|---|---|---|---|---|
| S1 | 5x6 | 30 | 10.011 | 300.3 | 437/549/346/517 | Φ10@175, Φ10@200, Φ10@140, Φ10@150 |
| S2 | 5x6 | 30 | 10.011 | 300.3 | 437/549/346/517 | Φ10@175, Φ10@200, Φ10@140, Φ10@150 |
| S3 | 5x6 | 30 | 8.808 | 264.2 | 346/449/230/391 | Φ10@200, Φ10@200, Φ10@175, Φ10@200 |
| S4 | 5x6 | 30 | 8.808 | 264.2 | 346/449/230/391 | Φ10@200, Φ10@200, Φ10@175, Φ10@200 |
| S5 | 5x6 | 30 | 10.011 | 300.3 | 437/549/346/517 | Φ10@175, Φ10@200, Φ10@140, Φ10@150 |
| S6 | 5x6 | 30 | 10.011 | 300.3 | 437/549/346/517 | Φ10@175, Φ10@200, Φ10@140, Φ10@150 |
| | | | | **1,729.83 a floor** | | |

Times `n_floors` = 5: **8,649.14 kg**, which is BOQ D20.

## The beams, a storey

`Beams!G6 = SUM(bm_mass)/1000` is **one storey**: the BOQ multiplies the four
components by `n_floors`. A comparison of a five-storey total against G6 is short
by a factor of five.

| Row | Beam | Span m | Section mm | M+ kNm | M- kNm | bottom | top | extra | links | kg |
|---|---|---|---|---|---|---|---|---|---|---|
| 8 | B1 (X1-1) | 5 | 250x500 | 62.5 | 84.2 | 26.52 | 9.94 | 9.57 | 14.98 | **61.01** |
| 9 | B2 (X1-2) | 5 | 250x500 | 84.2 | 84.2 | 17.68 | 9.94 | 11.48 | 14.98 | **54.08** |
| 10 | B3 (X1-3) | 5 | 250x500 | 84.2 | 62.5 | 26.52 | 9.94 | 9.57 | 14.98 | **61.01** |
| 14 | B4 (X2-1) | 5 | 250x550 | 72.5 | 99.1 | 26.52 | 9.94 | 9.73 | 16.62 | **62.81** |
| 15 | B5 (X2-2) | 5 | 250x550 | 99.1 | 99.1 | 17.68 | 9.94 | 11.79 | 16.62 | **56.03** |
| 16 | B6 (X2-3) | 5 | 250x550 | 99.1 | 72.5 | 26.52 | 9.94 | 9.73 | 16.62 | **62.81** |
| 20 | B7 (X3-1) | 5 | 250x500 | 62.5 | 84.2 | 26.52 | 9.94 | 9.57 | 14.98 | **61.01** |
| 21 | B8 (X3-2) | 5 | 250x500 | 84.2 | 84.2 | 17.68 | 9.94 | 11.48 | 14.98 | **54.08** |
| 22 | B9 (X3-3) | 5 | 250x500 | 84.2 | 62.5 | 26.52 | 9.94 | 9.57 | 14.98 | **61.01** |
| 50 | B10 (Y1-1) | 6 | 250x650 | 100.3 | 150.5 | 31.25 | 11.72 | 15.44 | 22.22 | **80.63** |
| 51 | B11 (Y1-2) | 6 | 250x650 | 150.5 | 100.3 | 31.25 | 11.72 | 15.44 | 22.22 | **80.63** |
| 56 | B12 (Y2-1) | 6 | 250x700 | 122.1 | 183.2 | 31.25 | 11.72 | 19.17 | 24.22 | **86.36** |
| 57 | B13 (Y2-2) | 6 | 250x700 | 183.2 | 122.1 | 31.25 | 11.72 | 19.17 | 24.22 | **86.36** |
| 62 | B14 (Y3-1) | 6 | 250x700 | 122.1 | 183.2 | 31.25 | 11.72 | 19.17 | 24.22 | **86.36** |
| 63 | B15 (Y3-2) | 6 | 250x700 | 183.2 | 122.1 | 31.25 | 11.72 | 19.17 | 24.22 | **86.36** |
| 68 | B16 (Y4-1) | 6 | 250x650 | 100.3 | 150.5 | 31.25 | 11.72 | 15.44 | 22.22 | **80.63** |
| 69 | B17 (Y4-2) | 6 | 250x650 | 150.5 | 100.3 | 31.25 | 11.72 | 15.44 | 22.22 | **80.63** |
| | | | | | | | | | | **1,201.82 a storey** |

`AF` and `AG` are the design moments the row's own steel is sized on
(`'تحليل Calc'!B14697` and `C14697`); `AH`, `AI`, `AJ` are the other three
the row reads. `BW` prints the bottom call (`3Φ16`), `BX` the top, `BY`/`BZ`
the two extra bars and `CA` the links.

Per bar, from the row's own formulas: bottom `AW*(M+0.6)` m (the span plus 0.3 m
into each support, no lap); top `2*(M+0.6)`; extra `BD*(BE+0.15) + BI*(BJ+0.15)`;
links `BU*BV` with `BV = (2((T-2cov)+(AA-2cov)) + 2*max(10d,75))/1000`, no bend
allowance. The beam lap is `FM8 = 800` mm and no beam row uses it.

## The column groups

| Row | Group | Section mm | Bars | Height m | Main kg | Links kg | kg |
|---|---|---|---|---|---|---|---|
| 10 | C1-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 11 | C1-G2 | 450 | 8 | 6.00 | 88.89 | 47.78 | **136.67** |
| 18 | C2-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 19 | C2-G2 | 450 | 6 | 6.00 | 66.67 | 26.47 | **93.14** |
| 26 | C3-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 27 | C3-G2 | 450 | 8 | 6.00 | 88.89 | 47.78 | **136.67** |
| 66 | C4-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 67 | C4-G2 | 450 | 8 | 6.00 | 88.89 | 47.78 | **136.67** |
| 74 | C5-G1 | 500 | 10 | 9.50 | 166.35 | 79.19 | **245.55** |
| 75 | C5-G2 | 450 | 4 | 6.00 | 44.44 | 19.68 | **64.13** |
| 82 | C6-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 83 | C6-G2 | 450 | 8 | 6.00 | 88.89 | 47.78 | **136.67** |
| 122 | C7-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 123 | C7-G2 | 450 | 8 | 6.00 | 88.89 | 47.78 | **136.67** |
| 130 | C8-G1 | 500 | 10 | 9.50 | 166.35 | 79.19 | **245.55** |
| 131 | C8-G2 | 450 | 4 | 6.00 | 44.44 | 19.68 | **64.13** |
| 138 | C9-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 139 | C9-G2 | 450 | 8 | 6.00 | 88.89 | 47.78 | **136.67** |
| 178 | C10-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 179 | C10-G2 | 450 | 8 | 6.00 | 88.89 | 47.78 | **136.67** |
| 186 | C11-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 187 | C11-G2 | 450 | 6 | 6.00 | 66.67 | 26.47 | **93.14** |
| 194 | C12-G1 | 500 | 8 | 9.50 | 133.08 | 71.11 | **204.19** |
| 195 | C12-G2 | 450 | 8 | 6.00 | 88.89 | 47.78 | **136.67** |
| | | | | | | | **3,940.90** |

A column group's height is the whole shaft: `Columns!M10 = h_gf + (L-1)*h_fl`,
so the column rows carry the building and not a storey. Its main bar is
`CR = BX*(M + MAX(0.6, Inputs!C2173/1000))`: the height plus 0.6 m, not the two
laps the app carries (2 x 1.3 Ld = 2.08 m at phi16), which is most of the app's
+14 % on columns.

## The footings

| Row | Pad | Pu kN | Column | Size m | t mm | Bars | Bar length | Mesh kg | Dowels kg | kg |
|---|---|---|---|---|---|---|---|---|---|---|
| 11 | F1 | 1041 | 450 | 2.05x2.05 | 714 | 11 | 2.33 | 81.04 | 10.40 | **91.45** |
| 12 | F2 | 1880 | 450 | 2.60x2.60 | 714 | 14 | 2.88 | 127.45 | 10.40 | **137.85** |
| 13 | F3 | 1041 | 450 | 2.05x2.05 | 714 | 11 | 2.33 | 81.04 | 10.40 | **91.45** |
| 18 | F4 | 1648 | 450 | 2.50x2.50 | 714 | 13 | 2.78 | 114.24 | 10.40 | **124.65** |
| 19 | F5 | 2634 | 500 | 3.05x3.05 | 714 | 18 | 3.33 | 189.43 | 13.01 | **202.44** |
| 20 | F6 | 1648 | 450 | 2.50x2.50 | 714 | 13 | 2.78 | 114.24 | 10.40 | **124.65** |
| 25 | F7 | 1648 | 450 | 2.50x2.50 | 714 | 13 | 2.78 | 114.24 | 10.40 | **124.65** |
| 26 | F8 | 2634 | 500 | 3.05x3.05 | 714 | 18 | 3.33 | 189.43 | 13.01 | **202.44** |
| 27 | F9 | 1648 | 450 | 2.50x2.50 | 714 | 13 | 2.78 | 114.24 | 10.40 | **124.65** |
| 32 | F10 | 1041 | 450 | 2.05x2.05 | 714 | 11 | 2.33 | 81.04 | 10.40 | **91.45** |
| 33 | F11 | 1880 | 450 | 2.60x2.60 | 714 | 14 | 2.88 | 127.45 | 10.40 | **137.85** |
| 34 | F12 | 1041 | 450 | 2.05x2.05 | 714 | 11 | 2.33 | 81.04 | 10.40 | **91.45** |
| | | | | | | | | | | **1,544.96** |

The pads' concrete is `ft_vol_t = 52.79 m3` (BOQ D12) and the soil
they are sized on is 250 kPa, net 218.80 (Footings!M11).

## Where the app's figures differ, and why

1. **Storeys.** The app's schedule walked one floor's panels and beam lines and
   added them as the building's. His bill multiplies exactly those two families by
   `n_floors` (D20, D22). Fixed in `bar_schedules_screen.dart` (`perStorey`, line 985).
2. **Waste.** His E32 already carries his own 8 %; the app's schedule total is net.
   A comparison of the two must say which is which.
3. **Soil.** The app's project fixture enters `qAllow: 150` where his sheet sizes on
   250, so the app's pads are 1.77x his in area and concrete, and their steel
   follows. Two soils are two buildings, and the difference is the input's.
4. **Dowels.** The app's dowel is `thickness - cover - 2phi + Ld(compression)`
   (~1.27 m at 714 mm) against his 0.824 m: +54 % on the dowels, about +6 % on a
   pad.
5. **Link bend.** His `BV` has no bend allowance; the app carries `2*hookBend` as
   its own row, about +7 % on the links. An addition to his bill, not an error in
   it.
