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
| 8-4-1-1 | built 26 December (V_S,30) | `vs30()`, `:1320`, `:1351` | **Fixed 26 December**: eq (8-1) is computed with the page's own rock rule (five metres of an extensive rock layer at the end of the profile, not its full depth), printed as a step when a profile is entered, and tested against hand numbers. The screen does not ask for the profile yet. **The citation is right and my first reading of it was wrong**: table (8-2-a), which holds the zone and a_g values, is printed on p.116 under 8-4-1-1, and 8-4-1-4 on p.117 is the rule to design for the maximum value of a zone, not the values. Withdrawn on the citation owner's reading of both pages. |
| 8-4-1-4 | built | `:1300`–`:1370` | Zone and a_g from table (8-2-a) p.116 and the map, a typed a_g winning over the table, and both shown when they differ. |
| 8-4-2-1-3 | built | `:1449`–`:1478` | Every structure designed for seismic; the Mediterranean coast within 40 km computed on both spectrum types, the worse governing. |
| 8-4-2-1-4 | built | `:1305`–`:1315` | The Red Sea coast floor of a_g not less than 0.15 g, applied as a floor over the table. |
| 8-4-2-2 | built 26 December | `elasticSd()`, `:1330` | **Fixed 26 December**: eqs (8-2) to (8-5) are computed with table (8-4)'s damping correction, tested against hand numbers on all four branches, and printed beside the design value as a step. A null soil class returns null rather than a spectrum on a guessed ground type, and past four seconds the print has no equation so the answer is null. 8-7-4's elastic floor is still not compared: it binds only where R < 1.43. |
| 8-4-2-5 | built | `:873`–`:900`, `:1130` | Eqs (8-11) to (8-14) with the [0.20] a_g γ_I floor on both long-period branches, and the item-3 refusal for a base-isolated or damped structure before any number. |
| 8-4-2-6 | built 27 December | `annexDesignSd()`, the run's annex step and note | **Fixed 27 December**: the annex (8-ج) p.158 was read (its three branches are printed in the readings file) and computed. Read against eq (8-12) to (8-14), the annex is the same three expressions, so on T > T_B the two spectra are one curve: the run computes both, prints both with the difference, keeps 8-4-2-5 as the default, and says the real difference is the period's source. The 90 % participating-mass gate was already built and still refuses a period from an analysis without it. |
| 8-4-2-7 | built 26 December | `verticalDesignFactor()`, `seismic_screen.dart:2255` | **Fixed 26 December**: the page says the vertical design spectrum is the vertical elastic one with R = 1.0, and water tanks take chapter ten. The factor is 1.0 for everything else, so the number the screen already showed is the design value - and the row now says so, because a reader who does not see «R = 1.0» will divide it by the structure's R. A tank gets null and the row says chapter ten is not carried. |
| 8-4-3 | not built | `:1430` (a gate naming it) | Time-history representation. The engine stops and names it as the way out; it does not implement it. |
| 8-6-3-2 | criteria built 26 December | `planRegularity()`, `:1179`, `:1220` | **Fixed 26 December**: the four criteria printed on p.130 are computed from a storey's plan — L_x/L_y ≤ 4.00, projections ≤ 5 % of the storey area, e_o ≤ 15 % of the dimension, and the diaphragm declaration — and the verdict is `irregular` if any fails, `unknown` if any cannot be computed, `regular` only when all pass. Two of the four are geometry the model has; the centre of rigidity and the diaphragm are not, and a null is never a pass. What is left is the plan the criteria are fed from: the model carries one plan for every storey. |
| 8-6-3-3 | looks built | `:1183` | Same, for regularity in elevation. Item 1 (the continuity of the lateral system from foundation to top or setback) needs a plan per storey, and the model has one plan for all of them — so the row says the criteria cannot be judged yet rather than judging a single plan as a uniform building. |
| 8-7-1 | theirs | `:1667` (quoted in a message) | The frame owner's. The seismic module never reduces a stiffness; it takes the elastic drift as an input and quotes the clause in the P-Δ stop. |
| 8-7-3 | built | `:1485` | The methods of calculating the effect: the equivalent static method runs, and the two alternatives are named as refusals. |
| 8-7-3-2-1 | built | `:1220`–`:1240`, `:1485`–`:1500` | Regularity in both plans as a condition, and T₁ ≤ 4 T_C **or** T₁ ≤ 2.0 s read as the print's «or». |
| 8-7-3-2-2 | built | `:1510` | λ = 0.85 only for T₁ ≤ 2 T_C and more than two storeys, 1.0 otherwise. |
| 8-7-3-2-3 | built | `:1555`–`:1580` | Eq (8-18) distribution, with the sum checked against F_b and the mismatch printed. |
| 8-7-3-2-4 | looks built | `:1552`, `:2038` | The 0.05 L eccentricity is built. Eq (8-20)'s 1 + 0.6 x/L_c amplification exists as a function with no caller, and item 3 — the torsional effect taken with alternating signs, the same sign on every storey — is not built at all. One sign is carried. |
| 8-7-3-3 | not built | `:1232` (a gate naming it) | Multi-modal response spectrum. Named as the way out, not built. |
| 8-7-3-5-1 | not called, and that is right | `:2025`, `column_engine.dart:898`–`:899` | SRSS against 100 % + 0.30 is implemented and tested and nothing calls it — **because the column design applies both directions at their own peaks at the same time** (both eccentricities enter the section, `share * loc.mxKNm` and `share * loc.myKNm`). That is more onerous than 1.41 or 1.30 of one direction, so calling the combination at the member would lower a design the clause does not lower. The exception is written in `test/clause_functions_reachable_test.dart` with this evidence. |
| 8-7-3-5-2 | built, items 1 and 2 | `:653`, `:612`, `seismic_screen.dart:2250` | **Fixed 26 December**: the cantilever threshold was 50.0 m and printed 145 reads 5.0 m («تزيد على ٥٫٠ متر»), so a building with a six-metre cantilever was told the vertical component did not apply. It now reads 5.0 m, and the test holds 6.0 m as applying and 5.0 m as not. Item 2's three-component combinations are built as `combineWithVertical` with hand numbers, and the screen prints the governing value and the case that governs beside the three formulas. |
| 8-7-4 | built 26 December, both floors visible | `:1584` | **Fixed 26 December**: d_s = 0.7 R d_e is printed as a statement of the ratio (0.7 R, i.e. 2.975 × d_e at R = 4.25) with «متحقق ومش حاكم» — it cannot fail for any R in table (8-8), and a check that cannot fail is worse than no check, so it is a statement and not a check. The 85 % floor of item 3 is a named blank: it belongs to a multi-modal or time-history analysis, and this module performs neither. |
| 8-8-2-2 | built | `:1600`–`:1700` | θ per storey, the four bands, 1/(1−θ) for 0.10–0.20, a P-Δ stop for 0.20–0.30 that names what P-Δ needs, and a refusal above 0.30. |
| 8-8-2-4 | built | `:1740`–`:1830` | Equilibrium: overturning and sliding under 0.90 D + S, with the missing plan width and the missing friction coefficient reported as gaps rather than zeros. |
| 8-8-2-6 | built, with two defaults named | `:1730`, `:935`–`:950` | **Wired 26 December**: the report now takes both numbers from the clause's own functions instead of writing them a second time. The footing is still taken as tied and the pile as having no declared plastic hinges, because the screen asks neither question — and the run now says both in a note rather than leaving them implicit. |
| 8-8-3-2 | built, and the kind is asked | `:1712`, `DriftElementKind` | **Fixed 26 December**: the 0.0050 h limit for brittle adjacent non-structural elements was not in the code at all, so a masonry-infilled building was allowed 50 % more drift than the clause permits. All three limits now exist as `DriftElementKind`, the screen asks which one applies, and a building whose kind nobody chose gets a named gap instead of the middle limit. |

## The count, as the inventory stood on 26 December before the fixes

**10 built · 11 look built · 5 not built · 1 built and never called · 1 the frame
owner's.** Twenty-eight rows, and eleven of them were the dangerous kind: a reader
who saw the clause cited would believe it was covered.

Three of the eleven were not a matter of interpretation: the cantilever threshold
in 8-7-3-5-2 was off by a factor of ten, the drift limit in 8-8-3-2 was missing
its strictest of three, and the two-direction combination in 8-7-3-5-1 was a
tested function no report called.

## What changed after the inventory

1. **8-7-3-5-2's cantilever: 50.0 m → 5.0 m.** One comparison and two sentences.
   A six-metre cantilever now gets the vertical component the clause requires.
2. **8-8-3-2's third limit.** `DriftElementKind` carries 0.0050 / 0.0075 / 0.010,
   the screen asks which applies, and a null answer is a named gap rather than
   the middle limit. Projects saved before this carry a boolean and are read as
   what it meant.
3. **8-8-2-6 wired.** The report calls the clause's own two functions instead of
   repeating their numbers, and names the two defaults it still assumes.
4. **8-7-3-5-1 is not wired, on purpose.** The column applies both directions at
   full value at once, which is stricter than the clause; the reason and its
   evidence are in the reachability test.
5. **`test/clause_functions_reachable_test.dart`.** It walks the engine for every
   public static function whose doc comment names a clause, and requires each one
   to be called somewhere that is not its declaration or its forwarder, or to
   carry a written reason with evidence that must still be in the file it names.
   The five functions that were dead on 26 December are its first entries, and
   the walk's own silence is guarded by two assertions so a broken regex fails
   instead of passing.

Still open in the eleven: 8-4-2-2's elastic spectrum, 8-4-2-7's design-versus-elastic vertical spectrum, 8-6-3-2 and 8-6-3-3's
criteria, 8-7-3-2-4's alternating signs and its amplification, 8-7-4's two
floors, 8-7-3-5-2's three-component combination, and 8-4-1-1's V_S,30.

## What each of the remaining eleven needs before a line can be written

The reachability work answers the question the inventory could not: for each of
the eleven that still look built, is there anything on the path to a number for
the clause to be wired into? For all of them the answer is no, and what is
missing is not a line of code.

- **8-4-2-2, the elastic spectrum.** Its only consumer in this chapter is 8-7-4's
  floor, «d_s not less than the elastic displacement». d_s is 0.7 R d_e and the
  engine's d_e is already the elastic drift, so the floor binds only where
  R < 1.43 — no structure in table (8-8). Implementing S_e today would be a
  function no number depends on, which is the defect this file exists to name.
- **8-4-2-6, the alternative spectrum.** Closed on 27 December: the annex (8-ج)
  is read and computed, and its three branches turned out to be eq (8-12) to
  (8-14) verbatim — see the row above.
- **8-4-2-7, the vertical design spectrum.** The screen shows a vertical *elastic*
  base shear. Turning it into the design spectrum the clause names needs a
  decision on whether the vertical component is ever designed with R = 1.0 or the
  structure's R, and that decision belongs to the engineer, not the engine.
- **8-6-3-2 and 8-6-3-3, regularity.** Needs the geometric inputs the criteria are
  computed from: plan dimensions and setbacks per storey. The model carries
  storey heights and loads, not plan geometry per storey.
- **8-7-3-2-4, the alternating signs.** The storey moment is applied in one sign.
  The envelope of ±T has the same magnitude, so at the member nothing changes
  numerically; what changes is the frame having to be run twice and the design
  taking the worse of the two, which is a frame change, not a seismic one.
- **8-7-4's two floors.** The 85 % floor is for a modal or time-history analysis,
  and neither exists (8-7-3-3 and 8-4-3 are refusals). The elastic floor is
  vacuous as above.
- **8-7-3-5-2 item 2, the three components.** Needs the vertical base shear inside
  `SeismicReport` — it lives on the screen only — and then a place where a member
  carries both a horizontal and a vertical seismic effect. That place is the
  element stage, which waits on the frame distribution the module already names
  as its third gap.
- **8-4-1-1, V_S,30.** The computation is built (`vs30`, eq 8-1 with the five
  metre rock rule) and the run prints it when a profile is entered. What is left
  is the screen field that enters the layers: until it exists, nothing can feed
  it. The class the screen asks for is the answer V_S,30 gives, so the field and
  a class-versus-V_S,30 note belong together.
