# The 28 rows against the engine: what is built, what only looks built

One line per row of `seismic-201-readings.md`, written on 26 December after
reading the chapter. **No code was changed for this inventory.** Line numbers are
`apps/mobile_app/lib/…` at head `21b62f04`.

The four verdicts, and the fourth one is the reason this file exists:

- **built** — the clause's own computation runs, and its number reaches the report.
- **looks built** — something runs under that clause's name, but the clause says
  something else, or says more than the code does.
- **not built** — no code.
- **built and never called** — the function exists, has a test, and nothing the
  engineer sees uses it. This is the worst of the four: a test passing on a
  function no report calls is a green light with no road under it.

| clause | verdict | where | what the clause says, and what the code does |
| --- | --- | --- | --- |
| 8-1-1 | not built | — | The chapter's loads are design loads and are reduced by 1.40 for allowable-stress design. No occurrence of that division anywhere in the seismic module. |
| 8-1-2 | not built | — | Scope. Nothing to compute; the engine's own scope stops (base isolation, H > 60 m) rest on other clauses. |
| 8-4-1 | not built | — | V_S,30 by eq (8-1) from layer thicknesses and shear-wave velocities. The soil class is a picker; nothing computes V_S,30. |
| 8-4-1-1 | looks built | `seismic_engine.dart:1320`, `:1351` | The clause is V_S,30. The code cites it for a_g and the zone, which is 8-4-1-4 p.117. A real clause number on the wrong subject, twice. |
| 8-4-1-4 | built | `:1300`–`:1370` | Zone and a_g from table (8-2-a) p.116 and the map, a typed a_g winning over the table, and both shown when they differ. |
| 8-4-2-1-3 | built | `:1449`–`:1478` | Every structure designed for seismic; the Mediterranean coast within 40 km computed on both spectrum types, the worse governing. |
| 8-4-2-1-4 | built | `:1305`–`:1315` | The Red Sea coast floor of a_g not less than 0.15 g, applied as a floor over the table. |
| 8-4-2-2 | looks built | `:1330` (table 8-3), `:82`–`:86` | Table (8-3)'s S, T_B, T_C, T_D is read correctly. The elastic spectrum itself, eqs (8-2) to (8-5), is never computed — the file says so at line 82 — so 8-7-4's floor «d_s not less than the elastic displacement» has nothing to compare against. |
| 8-4-2-5 | built | `:873`–`:900`, `:1130` | Eqs (8-11) to (8-14) with the [0.20] a_g γ_I floor on both long-period branches, and the item-3 refusal for a base-isolated or damped structure before any number. |
| 8-4-2-6 | looks built | `:1202`–`:1218` | The 90 % participating-mass gate is built and refuses. The clause's own subject — the alternative spectrum of annex (8-ج) for T > T_B — is not built. |
| 8-4-2-7 | looks built | `:737`, `:765`, `seismic_screen.dart:2255` | The clause makes the vertical design spectrum the horizontal one with R = 1.0. The code builds a vertical *elastic* spectrum and a base shear with no R, and shows that number on the screen. Elastic and design are not the same quantity. |
| 8-4-3 | not built | `:1430` (a gate naming it) | Time-history representation. The engine stops and names it as the way out; it does not implement it. |
| 8-6-3-2 | looks built | `:1179`, `:1220` | The criteria of plan regularity are not computed. The engine asks a yes/no and refuses the simplified method on «no». The consequence is enforced; the check is the engineer's. |
| 8-6-3-3 | looks built | `:1183` | Same, for regularity in elevation. |
| 8-7-1 | theirs | `:1667` (quoted in a message) | The frame owner's. The seismic module never reduces a stiffness; it takes the elastic drift as an input and quotes the clause in the P-Δ stop. |
| 8-7-3 | built | `:1485` | The methods of calculating the effect: the equivalent static method runs, and the two alternatives are named as refusals. |
| 8-7-3-2-1 | built | `:1220`–`:1240`, `:1485`–`:1500` | Regularity in both plans as a condition, and T₁ ≤ 4 T_C **or** T₁ ≤ 2.0 s read as the print's «or». |
| 8-7-3-2-2 | built | `:1510` | λ = 0.85 only for T₁ ≤ 2 T_C and more than two storeys, 1.0 otherwise. |
| 8-7-3-2-3 | built | `:1555`–`:1580` | Eq (8-18) distribution, with the sum checked against F_b and the mismatch printed. |
| 8-7-3-2-4 | looks built | `:1552`, `:2038` | The 0.05 L eccentricity is built. Eq (8-20)'s 1 + 0.6 x/L_c amplification exists as a function with no caller, and item 3 — the torsional effect taken with alternating signs, the same sign on every storey — is not built at all. One sign is carried. |
| 8-7-3-3 | not built | `:1232` (a gate naming it) | Multi-modal response spectrum. Named as the way out, not built. |
| 8-7-3-5-1 | built and never called | `:2025` | SRSS against 100 % + 0.30 is implemented and tested, and no report calls it: the two horizontal directions are never combined in the numbers the engineer receives. |
| 8-7-3-5-2 | looks built | `:640`, `:612`, `seismic_screen.dart:2250` | The gate is built and shown. **The cantilever threshold is coded 50.0 m, marked «as printed»; the page prints 5.0 m** (printed 145). A building with a 6 m cantilever is told the vertical component does not apply. Item 2's three-component combinations with 0.30 E_Fz are not built. |
| 8-7-4 | looks built | `:1584` | d_s = 0.7 R d_c is computed, under 8-8-2-2's name and never under this clause's. The clause's two floors — not less than the elastic displacement, and not less than 85 % of the equivalent static method — are not built. |
| 8-8-2-2 | built | `:1600`–`:1700` | θ per storey, the four bands, 1/(1−θ) for 0.10–0.20, a P-Δ stop for 0.20–0.30 that names what P-Δ needs, and a refusal above 0.30. |
| 8-8-2-4 | built | `:1740`–`:1830` | Equilibrium: overturning and sliding under 0.90 D + S, with the missing plan width and the missing friction coefficient reported as gaps rather than zeros. |
| 8-8-2-6 | looks built | `:1730`, `:935`–`:950` | The 60 % / never below 1.0 rule reaches the report. The untied-isolated-footing exception and the pile 2.0 / 1.5 case exist as functions with no caller. |
| 8-8-3-2 | looks built | `:1712` | Two of the clause's three limits are reachable, 0.0075 h and 0.010 h. **The 0.0050 h limit for brittle adjacent non-structural elements is not in the code at all**, so a masonry-infilled building is allowed 50 % more drift than the clause permits. |

## The count

**10 built · 11 look built · 5 not built · 1 built and never called · 1 the frame
owner's.** Twenty-eight rows, and eleven of them are the dangerous kind: a reader
who sees the clause cited will believe it is covered.

Three of the eleven are not a matter of interpretation:

- the cantilever threshold in 8-7-3-5-2 is off by a factor of ten;
- the drift limit in 8-8-3-2 is missing its strictest of three;
- the two-direction combination in 8-7-3-5-1 is a tested function no report calls.
