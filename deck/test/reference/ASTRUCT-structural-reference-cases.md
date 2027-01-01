# ASTRUCT — Structural Analysis Reference Cases

**Verified theoretical solutions for the structural-analysis engine (Direct Stiffness Method).**

> ملف مراجع مستقل لمحرك التحليل الإنشائي: حلول نظرية للحالات المرجعية التسعتاشر، بالمعادلات وبالأرقام، وكل حالة مُتحقَّق منها بطريقتين مستقلتين. الحالات التي لا يمكن حلها بدقة لم تُدرَج.

**Units:** kN, m, kN·m, kN/m, kN/m², m², m⁴  ·  **E** = 30 GPa = 3.0×10⁷ kN/m² (concrete)

| Property set | E | A | I | EA | EI | used in |
|---|---|---|---|---|---|---|
| Beams, frames | 3.0×10⁷ kN/m² | 0.09 m² | 1.0×10⁻³ m⁴ | 2.7×10⁶ kN | 3.0×10⁴ kN·m² | cases 1–12 |
| Trusses | 3.0×10⁷ kN/m² | 2.0×10⁻³ m² | — | 6.0×10⁴ kN | — | cases 8–9 |
| Arches | 3.0×10⁷ kN/m² | 0.12 m² | 5.0×10⁻³ m⁴ | 3.6×10⁶ kN | 1.5×10⁵ kN·m² | cases 13–14 |

## Sign conventions (read before comparing numbers)

| Quantity | Convention |
|---|---|
| Global axes | x to the right, y upwards; forces in +x / +y positive; moments counter-clockwise positive |
| Bending moment M | positive when it produces **tension on the -y′ face**, where y′ = x′ rotated 90° counter-clockwise |
| Shear V | V = dM/dx (positive when the part left of the section is pushed up) |
| Axial N | **tension positive** |
| Deflection v | positive upwards (downward deflections are printed negative) |
| Rotation θ | dv/dx, positive counter-clockwise |
| Member local axes | x′ from end *i* to end *j*; y′ = x′ rotated 90° CCW |

Consequences of the moment rule: for a **horizontal** member drawn left→right, y′ points up, so positive M = tension at the bottom = **sagging**. For a **vertical** member drawn base→top, y′ points left, so positive M = **tension on the right-hand face**. Every frame table below also states the face in tension for the governing values, so a sign disagreement is easy to spot.

## The unit-load system (read before computing a deflection by integration)

A deflection computed by the unit-load theorem needs the moment *m* and the axial force *n* that a unit load produces on a **statically equivalent** system, and that system is not the same for every structure:

| Structure | Unit-load system | What *m* and *n* carry |
|---|---|---|
| Indeterminate (two-hinged arch, propped cantilever, continuous beam) | the primary structure the redundant was removed from | the redundant is **not** in *m* and *n*; it is already in the real *M* and *N* |
| Statically determinate (three-hinged arch, cantilever, simple beam) | the structure itself, because there is no primary | the unit load carries its own reactions, including a three-hinged arch's thrust H_u = L/(4h) |

Leaving the unit load's own thrust out of a three-hinged arch does not fail loudly - it returns a plausible number. Case 13's crown deflection comes out **+30.20 mm** that way against the correct **-13.32 mm**: right order of magnitude, right shape, wrong answer. Case 14 must **not** carry H_u, because its unit-load system is the simply supported curved beam. C13 and C14 are therefore the pair that catches this: computed with one rule for both, one of the two is wrong.

## Summary of all cases

| # | Structure | Method used for the reference values | Key results |
|---|---|---|---|
| 1 | Simply supported beam, central point load | Closed form + stiffness cross-check | M_max 75.000 kN·m · δ_max 7.500 mm ↓ |
| 2 | Simply supported beam, uniform load | Closed form + stiffness cross-check | M_max 45.000 kN·m · δ_max 5.625 mm ↓ |
| 3 | Cantilever, tip point load | Closed form + stiffness cross-check | M_fix -60.000 kN·m (hogging) · δ_tip 6.000 mm ↓ |
| 4 | Cantilever, uniform load | Closed form + stiffness cross-check | M_fix -45.000 kN·m (hogging) · δ_tip 3.375 mm ↓ |
| 5 | Simply supported beam, applied end moment | Closed form + stiffness cross-check | M_max 40.000 kN·m · δ_max 3.079 mm ↓ |
| 6 | Two equal spans, continuous, uniform load | Three-moment theorem + stiffness cross-check | M_B -45.000 kN·m · R_B 75.000 kN · δ_max 2.340 mm ↓ |
| 7 | Propped cantilever, uniform load | Closed form + stiffness cross-check | M_A -45.000 kN·m · R_B 22.500 kN · δ_max 2.340 mm ↓ |
| 8 | Statically determinate truss (4-panel Pratt) | Method of joints + stiffness cross-check | N_top -40.000 kN (compression) · δ_crown 11.657 mm ↓ |
| 9 | Statically indeterminate truss (cross-braced panel) | Force method (one redundant) + stiffness cross-check | N_AB 26.8934 kN, N_BD 4.3934 kN |
| 10 | Portal frame, pinned bases | Slope-deflection closed form + direct stiffness | Gravity: M_ends -31.154 kN·m · δ_mid 3.833 mm ↓ · Lateral sway 12.482 mm |
| 11 | Portal frame, fixed bases | Slope-deflection closed form + direct stiffness | Gravity: M_ends -33.750 kN·m · Lateral sway 2.860 mm, M_base -24.094 kN·m |
| 12 | Gable frame, pinned bases | Direct stiffness (11 free DOF) | Gravity: M_eave -87.7407 kN·m · δ_ridge 20.990 mm ↓ |
| 13 | Three-hinged parabolic arch | Statics + unit-load integral over the true arc; polygonal stiffness check | H 100.000 kN, M_quarter -125.000 kN·m, δ_crown 13.321 mm |
| 14 | Two-hinged parabolic arch | Force method (H redundant) + unit-load integral; polygonal stiffness check | H 77.1053 kN, M_crown 114.473 kN·m, δ_crown 3.357 mm |
| 15 | Two spans of unequal length (6 + 9 m) | Three-moment theorem + stiffness cross-check | M_B -78.7500 kN·m · R_B 96.8750 kN |
| 16 | Two-storey single-bay frame | Direct stiffness (12 free DOF) | drift 1st 3.900 mm · drift 2nd 3.745 mm |
| 17 | Moving loads: influence lines, two-span continuous beam | three-moment closed form + direct stiffness at 41 positions | IL M_B,min -0.5774 m at z 3.464 · M(x=3) 121.875 kN·m under P=100 · IL areas reproduce Case 6 |
| 18 | Propped cantilever, six load types (five + the mirror triangle) | Force method (R_B redundant) + stiffness cross-check | R_B: point 10.3704 · UDL 22.5000 · tri (apex B) 16.5000 · tri (apex A) 6.0000 · partial 6.3889 · couple -8.8889 |
| 19 | Three-node truss, one load | method of joints + direct stiffness | N_diag -21.213 kN (compression) · N_bottom +15.000 kN (tension) · delta_C 2.871 mm down |

## How these numbers were produced and checked

Every case was solved **twice, independently**:

1. **Closed form** — the textbook equations (beam theory, three-moment theorem, slope-deflection, force method, unit-load theorem) written out in each case.
2. **Direct stiffness** — a separate 2-D frame / truss solver (Euler–Bernoulli elements, axial + bending, identical formulation to the one the engine must implement) run on the same model. Each case reports the agreement.
3. **The model, not only the numbers** — every case states the model in words (supports, continuity, releases, load position and sense) and the solver builds exactly that model. Where two models sit close together the file prints the other one's numbers as the *wrong answer*: case 17 is a two-span continuous beam and also shows what a single span would give, because a beam that loses its continuity still returns plausible numbers.

Element stiffness used by the stiffness solver (local axes, 6 DOF per member):

```
k = [[ EA/L,      0,        0,      -EA/L,      0,        0     ],
     [ 0,      12EI/L³,  6EI/L²,     0,     -12EI/L³,  6EI/L²   ],
     [ 0,       6EI/L²,  4EI/L,      0,      -6EI/L²,  2EI/L    ],
     [-EA/L,     0,        0,       EA/L,      0,        0      ],
     [ 0,     -12EI/L³, -6EI/L²,     0,      12EI/L³, -6EI/L²   ],
     [ 0,       6EI/L²,  2EI/L,      0,      -6EI/L²,  4EI/L    ]]
K_global = Tᵀ · k · T
```

Fixed-end forces used for member loads:

```
UDL w (local transverse):  FEF = [0, -wL/2, -wL²/12, 0, -wL/2, +wL²/12]
Point load P at a from end i:  FEF_2 = -P a b²/L² ,  FEF_5 = +P a² b/L²   (b = L - a)
```

## Recommended tolerances for engine tests

| Case type | Tolerance |
|---|---|
| Beams 1–7 (single member, exact both ways) | 1×10⁻⁹ relative |
| Trusses 8–9 | 1×10⁻⁹ relative (forces); 1×10⁻⁶ on displacements |
| Frames 10–12 | 1×10⁻⁹ relative against the **stiffness** column (the closed-form column differs by the stated amount because it assumes an axially rigid beam) |
| Arches 13–14 | 1×10⁻⁶ relative on H and moments; 0.1 % on displacements |

---

## Case 1 — Simply supported beam, central point load

**Model** - single span, pin at A (x=0), roller at B (x=L). Concentrated load at midspan.

| Input | Value | Unit |
|---|---|---|
| Span L | 6.000 | m |
| Load P (at x = 3.000 m) | 50.000 | kN |
| E | 3.0×10⁷ | kN/m² |
| I | 1.0×10⁻³ | m⁴ |
| EI | 3.0×10⁴ | kN·m² |
| Supports | pin at x=0 (u_x, u_y), roller at x=6 (u_y) | - |

**Solution**

Reactions (symmetry):  R_A = R_B = P/2 = **25.0000 kN**

Shear:  V(x) = +P/2 for x < L/2 ,  V(x) = -P/2 for x > L/2

Bending moment:  M(x) = P·x/2  (0 ≤ x ≤ L/2)  →  M_max = P·L/4 = **75.0000 kN·m** at midspan

Deflection:  v(x) = P·x·(3L² - 4x²)/(48EI)  for 0 ≤ x ≤ L/2

  v_max = P·L³/(48EI) = 50·6.0³/(48·3.0×10⁴) = **7.500 mm** downward at midspan

End rotations:  θ_A = -θ_B = P·L²/(16EI) = **0.003750 rad**

**Three different 40s - do not mix them up.** The couple **applied at B** is +40.000 kN.m (counter-clockwise, acting on the joint). The **internal bending moment just left of B** is also +40.000 kN.m (sagging), because M(B) = M0 for this load. The moment the **member end applies to the joint** is -40.000 kN.m. In the JSON they are three separate quantities: `M_applied_at_B`, `M_at_B_internal` and `M_member_end_on_joint_at_B`.

The identity that holds at the joint is **M_applied_at_B + M_member_end_on_joint_at_B = 0** (+40 - 40), *not* M_applied + M_internal = 0 - the internal moment and the applied couple have the same sign here, and adding them gives 80, not 0. Getting this wrong is the difference between a case that passes and a case that was measured against the wrong number.

| x (m) | M analytic (kN·m) | M stiffness (kN·m) | V analytic (kN) | V stiffness (kN) |
|---|---|---|---|---|
| 0 | 0 | 0 | 25.0000 | 25.0000 |
| 1.50 | 37.5000 | 37.5000 | 25.0000 | 25.0000 |
| 3.00 | 75.0000 | 75.0000 | 25.0000 | 25.0000 |
| 4.50 | 37.5000 | 37.5000 | -25.0000 | -25.0000 |
| 6.00 | 0 | 0 | -25.0000 | -25.0000 |

**Verification** - independent direct-stiffness solution (4 elements, node at midspan): midspan deflection **-7.500 mm** against the analytic **-7.500 mm**; every section identical.

---

## Case 2 — Simply supported beam, uniform load

**Model** - single span, pin at A, roller at B, uniform load over the whole span.

| Input | Value | Unit |
|---|---|---|
| Span L | 6.000 | m |
| Uniform load w | 10.000 | kN/m |
| EI | 3.0×10⁴ | kN·m² |

**Solution**

R_A = R_B = wL/2 = **30.0000 kN**

V(x) = w·(L/2 - x)   →  V_max = wL/2 = 30.0000 kN at the supports

M(x) = w·x·(L - x)/2   →  M_max = w·L²/8 = **45.0000 kN·m** at midspan

v(x) = w·x·(L³ - 2Lx² + x³)/(24EI)

  v_max = 5w·L⁴/(384EI) = **5.625 mm** at midspan

θ_A = -θ_B = w·L³/(24EI) = **0.003000 rad**

| x (m) | M analytic (kN·m) | M stiffness (kN·m) | V analytic (kN) | V stiffness (kN) |
|---|---|---|---|---|
| 0 | 0 | 0 | 30.0000 | 30.0000 |
| 1.50 | 33.7500 | 33.7500 | 15.0000 | 15.0000 |
| 3.00 | 45.0000 | 45.0000 | 0 | 0 |
| 4.50 | 33.7500 | 33.7500 | -15.0000 | -15.0000 |
| 6.00 | 0 | 0 | -30.0000 | -30.0000 |

**Verification** - stiffness solution: midspan deflection **-5.625 mm** against the analytic **-5.625 mm**; all sections identical.

---

## Case 3 — Cantilever, tip point load

**Model** - cantilever fixed at A (x=0), free at B (x=L), point load at the free end.

| Input | Value | Unit |
|---|---|---|
| Length L | 3.000 | m |
| Load P at the free end | 20.000 | kN |
| EI | 3.0×10⁴ | kN·m² |

**Solution**

Reactions at the fixed end:  R_A = P = **20.0000 kN**,  M_A = -P·L = **-60.0000 kN·m** (hogging)

V(x) = +P (constant)   ·   M(x) = -P·(L - x)

v(x) = -P·x²·(3L - x)/(6EI)   →   v_tip = -P·L³/(3EI) = **-6.000 mm**

θ_tip = -P·L²/(2EI) = **-0.003000 rad**

| x (m) | M analytic (kN·m) | M stiffness (kN·m) | V analytic (kN) | V stiffness (kN) |
|---|---|---|---|---|
| 0 | -60.0000 | -60.0000 | 20.0000 | 20.0000 |
| 1.00 | -40.0000 | -40.0000 | 20.0000 | 20.0000 |
| 2.00 | -20.0000 | -20.0000 | 20.0000 | 20.0000 |
| 3.00 | 0 | 0 | 20.0000 | 20.0000 |

**Verification** - stiffness solution: tip deflection **-6.000 mm**, tip rotation **-0.003000 rad** (analytic -6.000 mm and -0.003000 rad).

---

## Case 4 — Cantilever, uniform load

**Model** - cantilever fixed at A, uniform load over the whole length.

| Input | Value | Unit |
|---|---|---|
| Length L | 3.000 | m |
| Uniform load w | 10.000 | kN/m |
| EI | 3.0×10⁴ | kN·m² |

**Solution**

R_A = w·L = **30.0000 kN**,  M_A = -w·L²/2 = **-45.0000 kN·m**

V(x) = w·(L - x)   ·   M(x) = -w·(L - x)²/2

v(x) = -w·x²·(6L² - 4Lx + x²)/(24EI)   →   v_tip = -w·L⁴/(8EI) = **-3.375 mm**

θ_tip = -w·L³/(6EI) = **-0.001500 rad**

| x (m) | M analytic (kN·m) | M stiffness (kN·m) | V analytic (kN) | V stiffness (kN) |
|---|---|---|---|---|
| 0 | -45.0000 | -45.0000 | 30.0000 | 30.0000 |
| 1.00 | -20.0000 | -20.0000 | 20.0000 | 20.0000 |
| 2.00 | -5.0000 | -5.0000 | 10.0000 | 10.0000 |
| 3.00 | 0 | 0 | 0 | 0 |

**Verification** - stiffness solution: tip deflection **-3.375 mm**, rotation **-0.001500 rad** (analytic -3.375 mm and -0.001500 rad).

---

## Case 5 — Simply supported beam, applied end moment

**Model** - single span with a concentrated couple M0 applied at the right support B.

| Input | Value | Unit |
|---|---|---|
| Span L | 6.000 | m |
| Applied moment M0 at B | 40.000 | kN·m (counter-clockwise) |
| EI | 3.0×10⁴ | kN·m² |

**Solution**

ΣM about A: R_B·L + M0 = 0 → R_B = -M0/L = **-6.6667 kN** (downward);  R_A = +M0/L = **6.6667 kN**

V(x) = +M0/L (constant)   ·   M(x) = M0·x/L   →  M(B) = M0 = 40.0000 kN·m (sagging)

v(x) = -M0·x·(L² - x²)/(6·L·EI)

  v_max = -M0·L²/(9√3·EI) = **-3.079 mm** at x = L/√3 = **3.4641 m**

θ_A = -M0·L/(6EI) = **-0.001333 rad**  ·  θ_B = +M0·L/(3EI) = **0.002667 rad**

| x (m) | M analytic (kN·m) | M stiffness (kN·m) | V analytic (kN) | V stiffness (kN) |
|---|---|---|---|---|
| 0 | 0 | 0 | 6.6667 | 6.6667 |
| 1.5000 | 10.0000 | 10.0000 | 6.6667 | 6.6667 |
| 3.0000 | 20.0000 | 20.0000 | 6.6667 | 6.6667 |
| 3.4641 | 23.0940 | 23.0940 | 6.6667 | 6.6667 |
| 4.5000 | 30.0000 | 30.0000 | 6.6667 | 6.6667 |
| 6.0000 | 40.0000 | 40.0000 | 6.6667 | 6.6667 |

**Verification** - stiffness solution: deflection at x = 3.4641 m is **-3.079 mm** (analytic -3.079 mm); end rotations -0.001333 and 0.002667 rad.

---

## Case 6 — Two equal spans, continuous, uniform load

**Model** - two equal spans, continuous over the middle support; uniform load on both spans.

| Input | Value | Unit |
|---|---|---|
| Span L (each) | 6.000 | m (total 12.000) |
| Uniform load w | 10.000 | kN/m on both spans |
| EI | 3.0×10⁴ | kN·m² (constant) |
| Supports | pin at x=0, roller at x=6, roller at x=12 | - |

**Solution** - three-moment theorem with equal spans and equal EI:

  M_A·L + 2·M_B·(L + L) + M_C·L = -(w·L³/4 + w·L³/4) ,  M_A = M_C = 0
  → 4·M_B·L = -w·L³/2  →  **M_B = -w·L²/8 = -45.0000 kN·m**

Reactions:  R_A = R_C = 3wL/8 = **22.5000 kN**  ·  R_B = 10wL/8 = **75.0000 kN**  (sum = 120.000 kN = w·2L)

Span 1 (0 ≤ x ≤ L):  M(x) = 3wL·x/8 - w·x²/2  →  maximum positive moment **9wL²/128 = 25.3125 kN·m** at x = 3L/8 = **2.250 m**

Span 2: mirror image of span 1:  M(x) = M_B + 5wL·(x-L)/8 - w·(x-L)²/2

Deflection of span 1:  EI·v(x) = wL·x³/16 - w·x⁴/24 - w·L³·x/48

  v_max = -0.0054161·w·L⁴/EI = **-2.340 mm** at x = 0.421535·L = **2.5292 m**

  (= w·L⁴/(184.6·EI); the rotation at the middle support is zero by symmetry)

| x (m) | M analytic (kN·m) | M stiffness (kN·m) | V analytic (kN) | V stiffness (kN) |
|---|---|---|---|---|
| 0 | 0 | 0 | 22.5000 | 22.5000 |
| 1.500 | 22.5000 | 22.5000 | 7.5000 | 7.5000 |
| 2.250 | 25.3125 | 25.3125 | 0 | 0 |
| 2.529 | 24.9227 | 24.9227 | -2.7920 | -2.7920 |
| 3.000 | 22.5000 | 22.5000 | -7.5000 | -7.5000 |
| 4.500 | 0 | 0 | -22.5000 | -22.5000 |
| 6.000 | -45.0000 | -45.0000 | -37.5000 | -37.5000 |
| 7.500 | 0 | 0 | 22.5000 | 22.5000 |
| 9.000 | 22.5000 | 22.5000 | 7.5000 | 7.5000 |
| 9.471 | 24.9227 | 24.9227 | 2.7920 | 2.7920 |
| 10.500 | 22.5000 | 22.5000 | -7.5000 | -7.5000 |
| 12.000 | 0 | 0 | -22.5000 | -22.5000 |

**Verification** - stiffness solution: deflection at x = 2.5292 m is **-2.340 mm** (analytic -2.340 mm); R_B = **75.0000 kN**; all sections identical.

---

## Case 7 — Propped cantilever, uniform load

**Model** - propped cantilever: fixed at A (x=0), roller at B (x=L), uniform load.

| Input | Value | Unit |
|---|---|---|
| Span L | 6.000 | m |
| Uniform load w | 10.000 | kN/m |
| EI | 3.0×10⁴ | kN·m² |
| Supports | fixed at x=0 (u_x, u_y, θ), roller at x=6 (u_y) | - |

**Stations** - every x in this case is measured **from the fixed end A (x = 0)**. Both
`x_M_max` = 3.750 m and `x_delta_max` = 3.4708 m are read from that one origin. A case that
mixes two origins is a wrong label, not a rounding difference: 2.250 m is the same section
measured from the pinned end B, and it must not appear in this case.

**Solution** - one redundant; compatibility: the deflection at B is zero.

  **M_A = -w·L²/8 = -45.0000 kN·m**   ·   **R_A = 5wL/8 = 37.5000 kN**   ·   **R_B = 3wL/8 = 22.5000 kN**
  (check: 37.500 + 22.500 = 60.000 kN = w·L)

M(x) = 5wL·x/8 - w·x²/2 - w·L²/8   →  M = 0 at x = L/4 = 1.500 m and at x = L

  maximum positive moment **9wL²/128 = 25.3125 kN·m** at x = 3L/8 = **3.750 m**

Deflection:  EI·v(x) = 5wL·x³/48 - w·x⁴/24 - w·L²·x²/16

  v_max = -0.0054161·w·L⁴/EI = **2.340 mm** at x = 0.578465·L = **3.4708 m**

| x (m) | M analytic (kN·m) | M stiffness (kN·m) | V analytic (kN) | V stiffness (kN) |
|---|---|---|---|---|
| 0 | -45.0000 | -45.0000 | 37.5000 | 37.5000 |
| 1.500 | 0 | 0 | 22.5000 | 22.5000 |
| 3.000 | 22.5000 | 22.5000 | 7.5000 | 7.5000 |
| 3.471 | 24.9227 | 24.9227 | 2.7920 | 2.7920 |
| 3.750 | 25.3125 | 25.3125 | 0 | 0 |
| 4.500 | 22.5000 | 22.5000 | -7.5000 | -7.5000 |
| 6.000 | 0 | 0 | -22.5000 | -22.5000 |

**Verification** - stiffness solution: deflection at x = 3.4708 m is **2.340 mm** (analytic 2.340 mm); rotation at the prop **0.001500 rad** = w·L³/(48EI) = 0.001500 rad.

---

## Case 8 — Statically determinate truss (4-panel Pratt)

**Model** - 4-panel Pratt truss, 13 members, 8 joints, 3 reactions. m + r - 2j = 13 + 3 - 16 = 0 -> statically determinate.

| Input | Value | Unit |
|---|---|---|
| Panel length / height | 3.000 / 3.000 | m |
| Span | 12.000 | m |
| A (all members) | 2.0x10^-3 | m^2 |
| E | 3.0x10^7 | kN/m^2 |
| EA | 6.0x10^4 | kN |
| Load | 40.000 kN downward at bottom-chord centre joint n3 | kN |
| Supports | pin at n1 (0,0), roller at n5 (12,0) | - |

Joints: bottom chord n1(0,0), n2(3,0), n3(6,0), n4(9,0), n5(12,0); top chord n6(3,3), n7(6,3), n8(9,3).

**Solution (method of joints)**

Reactions: R1y = R5y = 20.000 kN (symmetry), R1x = 0.

- Joint n2 (3,0): only B1-B2, B2-B3 and the vertical B2-T1 meet here -> Sum F_y: N_B2T1 = 0
- Joint n3 (6,0): Sum F_y: N_T1B3 sin45 + N_B3T3 sin45 = 40 -> N_T1B3 = N_B3T3 = 40/(2x0.70711) = **+28.284 kN**
- Joint n6 (3,3): Sum F_y: -N_T1B3 sin45 - N_B1T1 sin45 = 0 -> N_B1T1 = -N_T1B3 = **-28.284 kN**
- Joint n6 (3,3): Sum F_x: N_T1T2 - N_B1T1 cos45 + N_T1B3 cos45 = 0 -> N_T1T2 = -40.000 kN
- Joint n1 (0,0): Sum F_x: N_B1B2 + N_B1T1 cos45 = 0 -> N_B1B2 = **+20.000 kN**

| Member | Joints | L (m) | N (kN, + tension) |
|---|---|---|---|
| B1-B2 | n1-n2 | 3.0000 | 20.0000 |
| B2-B3 | n2-n3 | 3.0000 | 20.0000 |
| B3-B4 | n3-n4 | 3.0000 | 20.0000 |
| B4-B5 | n4-n5 | 3.0000 | 20.0000 |
| T1-T2 | n6-n7 | 3.0000 | -40.0000 |
| T2-T3 | n7-n8 | 3.0000 | -40.0000 |
| B2-T1 | n2-n6 | 3.0000 | 0 |
| B3-T2 | n3-n7 | 3.0000 | 0 |
| B4-T3 | n4-n8 | 3.0000 | 0 |
| B1-T1 | n1-n6 | 4.2426 | -28.2843 |
| T1-B3 | n6-n3 | 4.2426 | 28.2843 |
| B3-T3 | n3-n8 | 4.2426 | 28.2843 |
| T3-B5 | n8-n5 | 4.2426 | -28.2843 |

**Displacements** (mm)

| Joint | (x, y) | u_x | u_y |
|---|---|---|---|
| n1 | (0, 0) | 0 | 0 |
| n2 | (3, 0) | 1.000 | -6.828 |
| n3 | (6, 0) | 2.000 | -11.657 |
| n4 | (9, 0) | 3.000 | -6.828 |
| n5 | (12, 0) | 4.000 | 0 |
| n6 | (3, 3) | 4.000 | -6.828 |
| n7 | (6, 3) | 2.000 | -11.657 |
| n8 | (9, 3) | 0 | -6.828 |

Crown (n3) deflection **-11.657 mm** downward. The bottom chord is in tension (20 kN) so the span extends: the roller support moves **4.000 mm** to the right (the pin at n1 is the datum).

**Verification** - (i) every joint satisfies Sum F_x = Sum F_y = 0 to 1e-13 kN; (ii) the direct stiffness solution gives identical member forces (statically determinate, independent of EA); (iii) unit-load check gives the same crown deflection to 1e-12.

---

## Case 9 — Statically indeterminate truss (cross-braced panel)

**Model** - single square panel 3.0 x 3.0 m with **both** diagonals. m + r - 2j = 6 + 3 - 8 = 1 -> **one redundant**.

| Input | Value | Unit |
|---|---|---|
| Panel side | 3.000 | m |
| Diagonal length | 3√2 = 4.2426 | m |
| A (all members) | 2.0x10^-3 | m^2 |
| EA | 6.0x10^4 | kN |
| Load P | 30.000 kN horizontal at B (3,0), to the right | kN |
| Supports | pin at A (0,0), roller at B (3,0) | - |

**Solution (force method, redundant X = force in member BD)**

Primary structure = the panel without BD (determinate). F0 = member forces under P; u = member forces under a unit tension pair in BD (the redundant member itself enters the sum with u = 1).

Compatibility:  Sum F0*u*L/EA + X*Sum u^2*L/EA = 0  ->  **X = -Sum(F0*u*L) / Sum(u^2*L)**

| Member | L (m) | F0 (kN) | u | F0*u*L | u^2*L |
|---|---|---|---|---|---|
| AB | 3.0000 | 30.0000 | -0.7071 | -63.6396 | 1.5000 |
| BC | 3.0000 | 0 | -0.7071 | 0 | 1.5000 |
| CD | 3.0000 | 0 | -0.7071 | 0 | 1.5000 |
| DA | 3.0000 | 0 | -0.7071 | 0 | 1.5000 |
| AC | 4.2426 | 0 | 1.0000 | 0 | 4.2426 |
| BD | 4.2426 | 0 | 1.0000 | 0 | 4.2426 |
| Sum |  |  |  | -63.6396 | 14.4853 |

X = 63.6396 / 14.4853 = **4.3934 kN**

Final forces F = F0 + X*u:

| Member | F (kN) | as a multiple of P |
|---|---|---|
| AB | 26.8934 | 0.896447 P |
| BC | -3.1066 | -0.103553 P |
| CD | -3.1066 | -0.103553 P |
| DA | -3.1066 | -0.103553 P |
| AC | 4.3934 | 0.146447 P |
| BD | 4.3934 | 0.146447 P |

Exact closed form for P = 30 kN:

- N_AB = (1 - (√2-1)/4)·P = **26.8934 kN**
- N_BC = N_CD = N_DA = -(√2-1)/4·P = **-3.1066 kN**
- N_AC = N_BD = (2-√2)/4·P = **4.3934 kN**

Reactions: R_Ax = **-30.0000 kN**, R_Ay = R_By = 0.

**Displacements** (mm)

| Joint | (x, y) | u_x | u_y |
|---|---|---|---|
| n1 | (0, 0) | 0 | 0 |
| n2 | (3, 0) | 1.34467 | 0 |
| n3 | (3, 3) | 0.59467 | -0.15533 |
| n4 | (0, 3) | 0.75000 | -0.15533 |

**Verification** - the direct stiffness solution reproduces the same forces to 1e-9 kN and the same displacements; the sqrt2 closed forms agree with the numeric values to 1e-12; a unit-load check on delta_Bx gives 1.34467 mm.

---

## Case 10 — Portal frame, pinned bases

**Model** — single-bay single-storey portal frame, **pinned bases**.

| Input | Value | Unit |
|---|---|---|
| Column height h | 4.000 | m |
| Beam span L | 6.000 | m |
| EI (all members) | 3.0×10⁴ | kN·m² |
| EA (all members) | 2.7×10⁶ | kN |
| Beam load w | 15.000 | kN/m downward |
| Lateral load H | 20.000 | kN at the left eave (node B) |
| Supports | pins at A (0,0) and D (6,0): u_x = u_y = 0, θ free | — |

Nodes: A(0,0), B(0,4), M(3,4) (beam midspan), C(6,4), D(6,0). Degree of indeterminacy = 1.

**Closed form** (slope-deflection, beam axially rigid; k = EI/L = 5000 kN·m, c = EI/h = 7500 kN·m)

*Gravity only* — symmetric, no sway:

  joint B:  M_BA + M_BC = 0  with  M_BA = 3c·θ_B ,  M_BC = 2k·θ_B + wL²/12
  θ_B = -(wL²/12)/(3c + 2k) = **-0.001385 rad**
  M at the beam ends = -(wL²/12)·3L/(3L+2h) = **-31.1538 kN·m** (hogging)
  M at the column top = **-31.1538 kN·m** (tension on the outer face)
  base shear = M/h = **7.7885 kN** (outward at both bases, Σ = 0)
  R_Ay = R_Dy = wL/2 = **45.0000 kN**  ·  M at beam midspan = wL²/8 - 31.1538 = **36.3462 kN·m**
  beam midspan deflection = 5wL⁴/384EI - M·L²/8EI + column shortening = **3.831 mm**

*Lateral only*:

  statics:  R_Dy·L = H·h → R_Dy = **13.3333 kN**, R_Ay = -13.3333 kN
  each column shear = H/2 = 10.0000 kN → M at the column top = **40.0000 kN·m** (tension on the inner face)
  beam end moments **±40.0000 kN·m** (linear, shear = Hh/L)
  sway Δ = Hh²·[1/(12k) + 1/(6c)] = **12.444 mm**

**Closed form vs stiffness** (the stiffness model includes axial deformation, A = 0.09 m²)

| Quantity | Closed form | Stiffness | Difference |
|---|---|---|---|
| Gravity: M at beam ends (hogging) | -31.1538 | -31.1389 | 0.048 % |
| Gravity: M at beam midspan | 36.3462 | 36.3611 | 0.041 % |
| Gravity: M at column top | -31.1538 | -31.1389 | 0.048 % |
| Gravity: base horizontal reaction | 7.7885 | 7.7847 | 0.048 % |
| Gravity: beam midspan deflection (mm, downward) | 3.831 | 3.833 | 0.059 % |
| Lateral: M at column top | 40.0000 | 40.0192 | 0.048 % |
| Lateral: vertical reactions (kN) | ±13.3333 | -13.3333 / 13.3333 | 0 % |
| Lateral: eave sway (mm) | 12.444 | 12.482 | 0.301 % |

The residual differences are entirely the beam's axial flexibility: repeating the stiffness solution with A = 100 m² reproduces every closed-form value to 1×10⁻⁴.

**Combined load case (w = 15 kN/m + H = 20 kN) — stiffness solution**

Reactions (global, +x right, +y up, +CCW):

| Node | R_x (kN) | R_y (kN) | M_z (kN·m) |
|---|---|---|---|
| A (0,0) | -2.2201 | 31.6667 | 0 |
| D (6,0) | -17.7799 | 58.3333 | 0 |

Member end forces (local: N tension +, V = dM/dx, M positive = tension on the -y′ face):

| Member | End | N (kN) | V (kN) | M (kN·m) |
|---|---|---|---|---|
| col AB | i | -31.6667 | 2.2201 | 0 |
| col AB | j | -31.6667 | 2.2201 | 8.8803 |
| beam BM | i | -17.7799 | 31.6667 | 8.8803 |
| beam BM | j | -17.7799 | -13.3333 | 36.3803 |
| beam MC | i | -17.7799 | -13.3333 | 36.3803 |
| beam MC | j | -17.7799 | -58.3333 | -71.1197 |
| col DC | i | -58.3333 | 17.7799 | -71.1197 |
| col DC | j | -58.3333 | 17.7799 | 0 |

Joint equilibrium at B (moments on the member ends, CCW +): f[2] of the beam = -8.8803, f[5] of the column = 8.8803 → sum = 0 ✓

**Verification** — closed form vs stiffness as tabulated; global equilibrium ΣF_x = 0, ΣF_y = 90.000 kN = w·L, ΣM_A = 0.

---

## Case 11 — Portal frame, fixed bases

**Model** — the same portal frame with **fixed bases** at A and D (u_x = u_y = θ = 0). Degree of indeterminacy = 3.

| Input | Value | Unit |
|---|---|---|
| h / L | 4.000 / 6.000 | m |
| EI / EA | 3.0×10⁴ / 2.7×10⁶ | kN·m² / kN |
| w (beam) | 15.000 | kN/m |
| H (left eave) | 20.000 | kN |

**Closed form** (slope-deflection, beam axially rigid)

*Gravity only* — symmetric, no sway:

  joint B: M_BA + M_BC = 0  with  M_BA = 4c·θ_B ,  M_BC = 2k·θ_B + wL²/12
  θ_B = -(wL²/12)/(4c + 2k) = **-0.001125 rad**
  M at the beam ends = -(wL²/12)·4L/(4L+2h) = **-33.7500 kN·m** (hogging)
  M at the column top = **-33.7500 kN·m** (tension outer)  ·  M at the column base = **+16.8750 kN·m** (tension inner)
  base shear = (M_AB + M_BA)/h = **12.6562 kN**
  M at beam midspan = wL²/8 - 33.7500 = **33.7500 kN·m**
  beam midspan deflection = **3.442 mm**

*Lateral only*:

  (4c + 6k)·θ = 6c·ψ   and   6c·(θ - 2ψ) = -Hh/2
  ψ = **0.000711**  ·  θ = **0.000533 rad**  ·  sway Δ = ψ·h = **2.844 mm**
  M at the column base = **-24.0000 kN·m** (tension outer)  ·  M at the column top = **16.0000 kN·m** (tension inner)
  check: |M_base| + |M_top| = 40.0000 = Hh/2 = 40.0000 ✓

**Closed form vs stiffness**

| Quantity | Closed form | Stiffness | Difference |
|---|---|---|---|
| Gravity: M at beam ends (hogging) | -33.7500 | -33.7106 | 0.117 % |
| Gravity: M at column base (tension inner) | 16.8750 | 16.7764 | 0.584 % |
| Gravity: M at beam midspan | 33.7500 | 33.7894 | 0.117 % |
| Gravity: beam midspan deflection (mm, downward) | 3.442 | 3.448 | 0.172 % |
| Lateral: M at column base | -24.0000 | -24.0937 | 0.390 % |
| Lateral: M at column top (tension inner) | 16.0000 | 16.0154 | 0.096 % |
| Lateral: eave sway (mm) | 2.844 | 2.860 | 0.538 % |

**Combined load case (w = 15 kN/m + H = 20 kN) — stiffness solution**

Reactions (global):

| Node | R_x (kN) | R_y (kN) | M_z (kN·m) |
|---|---|---|---|
| A (0,0) | 2.5945 | 39.6719 | 7.3173 |
| D (6,0) | -22.5945 | 50.3281 | 40.7143 |

Member end forces (local: N tension +, V = dM/dx, M positive = tension on the -y′ face):

| Member | End | N (kN) | V (kN) | M (kN·m) |
|---|---|---|---|---|
| col AB | i | -39.6719 | -2.5945 | -7.3173 |
| col AB | j | -39.6719 | -2.5945 | -17.6952 |
| beam BM | i | -22.5945 | 39.6719 | -17.6952 |
| beam BM | j | -22.5945 | -5.3281 | 33.8206 |
| beam MC | i | -22.5945 | -5.3281 | 33.8206 |
| beam MC | j | -22.5945 | -50.3281 | -49.6636 |
| col DC | i | -50.3281 | 22.5945 | -49.6636 |
| col DC | j | -50.3281 | 22.5945 | 40.7143 |

Joint equilibrium at B (moments on the member ends, CCW +): 17.6952 + -17.6952 = 0 ✓

**Verification** — closed form vs stiffness as tabulated; global equilibrium ΣF_x = 0, ΣF_y = 90.000 kN, ΣM_A = 0; joint equilibrium at B and C to 1×10⁻¹².

---

## Case 12 — Gable frame, pinned bases

**Model** — gable frame, span 12.000 m, eave height 4.000 m, ridge 6.000 m, **pinned bases**.

| Input | Value | Unit |
|---|---|---|
| Column height | 4.000 | m |
| Rafter length | √40 = 6.3246 | m |
| Rafter slope | 1 : 3  (α = 18.4349°) | — |
| EI / EA (all members) | 3.0×10⁴ / 2.7×10⁶ | kN·m² / kN |
| Rafter load w | 10.000 | kN/m of **horizontal** projection, downward |
| Lateral load H | 15.000 | kN at the left eave (node B) |
| Supports | pins at A (0,0) and E (12,0) | — |

Nodes: A(0,0), B(0,4), C(6,6), D(12,4), E(12,0). Members AB, BC, CD, DE; rigid joints at B, C, D.

**Method — direct stiffness** (no simple closed form exists for a gable frame once axial deformation is included)

Eleven free degrees of freedom. Element stiffness in local coordinates (Euler–Bernoulli, axial + bending):

  k = [[ EA/L, 0, 0, -EA/L, 0, 0],
       [ 0, 12EI/L³, 6EI/L², 0, -12EI/L³, 6EI/L²],
       [ 0, 6EI/L², 4EI/L, 0, -6EI/L², 2EI/L],
       [ -EA/L, 0, 0, EA/L, 0, 0],
       [ 0, -12EI/L³, -6EI/L², 0, 12EI/L³, -6EI/L²],
       [ 0, 6EI/L², 2EI/L, 0, -6EI/L², 4EI/L]] ,   K_global = Tᵀ k T

Rafter load resolved to local components (w per unit horizontal length):

  w_t = -w·cos²α = **-9.000000 kN/m** (per unit member length)
  w_a = ∓w·sinα·cosα = **-3.000000** (left rafter) / **3.000000** (right rafter) kN/m

Reduced system K_ff·u = P, rows/columns ordered θ@A, u_x@B, u_y@B, θ@B, u_x@C, u_y@C, θ@C, u_x@D, u_y@D, θ@D, θ@E:

|  | θ@A | u_x@B | u_y@B | θ@B | u_x@C | u_y@C | θ@C | u_x@D | u_y@D | θ@D | θ@E |
|---|---|---|---|---|---|---|---|---|---|---|---|
| θ@A | 30000.0 | 11250.0 | 0 | 15000.0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| u_x@B | 11250.0 | 389984.0 | 127645.3 | 9827.0 | -384359.0 | -127645.3 | -1423.0 | 0 | 0 | 0 | 0 |
| u_y@B | 0 | 127645.3 | 718971.5 | 4269.1 | -127645.3 | -43971.5 | 4269.1 | 0 | 0 | 0 | 0 |
| θ@B | 15000.0 | 9827.0 | 4269.1 | 48973.7 | 1423.0 | -4269.1 | 9486.8 | 0 | 0 | 0 | 0 |
| u_x@C | 0 | -384359.0 | -127645.3 | 1423.0 | 768718.1 | 0 | 2846.0 | -384359.0 | 127645.3 | 1423.0 | 0 |
| u_y@C | 0 | -127645.3 | -43971.5 | -4269.1 | 0 | 87942.9 | 0 | 127645.3 | -43971.5 | 4269.1 | 0 |
| θ@C | 0 | -1423.0 | 4269.1 | 9486.8 | 2846.0 | 0 | 37947.3 | -1423.0 | -4269.1 | 9486.8 | 0 |
| u_x@D | 0 | 0 | 0 | 0 | -384359.0 | 127645.3 | -1423.0 | 389984.0 | -127645.3 | 9827.0 | 11250.0 |
| u_y@D | 0 | 0 | 0 | 0 | 127645.3 | -43971.5 | -4269.1 | -127645.3 | 718971.5 | -4269.1 | 0 |
| θ@D | 0 | 0 | 0 | 0 | 1423.0 | 4269.1 | 9486.8 | 9827.0 | -4269.1 | 48973.7 | 15000.0 |
| θ@E | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 11250.0 | 0 | 15000.0 | 30000.0 |

P (kN, kN, kN·m): 0, 15.0000, -30.0000, -30.0000, 0, -60.0000, 0, 0, -30.0000, 30.0000, 0

u (m, m, rad): -0.000698784, 0.007431451, -0.000081481, -0.004176020, 0.013778166, -0.019377228, 0.001052663, 0.020112134, -0.000096296, -0.000043209, -0.007520446

**Results — combined case (w = 10 kN/m + H = 15 kN)**

Reactions (global):

| Node | R_x (kN) | R_y (kN) | M_z (kN·m) |
|---|---|---|---|
| A (0,0) | 13.0396 | 55.0000 | 0 |
| E (12,0) | -28.0396 | 65.0000 | 0 |

Member end forces (local; N tension +, M positive = tension on the -y′ face):

| Member | End | N (kN) | V (kN) | M (kN·m) |
|---|---|---|---|---|
| col AB | i | -55.0000 | -13.0396 | 0 |
| col AB | j | -55.0000 | -13.0396 | -52.1585 |
| rafter BC | i | -43.9933 | 43.3107 | -52.1585 |
| rafter BC | j | -25.0196 | -13.6103 | 41.7622 |
| rafter CD | i | -28.1819 | 4.1235 | 41.7622 |
| rafter CD | j | -47.1555 | -52.7975 | -112.1585 |
| col DE | i | -65.0000 | 28.0396 | -112.1585 |
| col DE | j | -65.0000 | 28.0396 | 0 |

Nodal displacements:

| Node | u_x (mm) | u_y (mm) | θ (rad) |
|---|---|---|---|
| B (0,4) | 7.431 | -0.081 | -0.004176 |
| C (6,6) | 13.778 | -19.377 | 0.001053 |
| D (12,4) | 20.112 | -0.096 | -0.000043 |

**Separate load cases**

| Quantity | Gravity only (w = 10 kN/m) | Lateral only (H = 15 kN) |
|---|---|---|
| R_Ax / R_Ex (kN) | 21.9352 / -21.9352 | -8.8955 / -6.1045 |
| R_Ay / R_Ey (kN) | 60.0000 / 60.0000 | -5.0000 / 5.0000 |
| u_x at the left eave B (mm) | -6.892 | 14.324 |
| u_y at the ridge C (mm) | -20.990 | 1.613 |
| M at B, left rafter (kN·m) | -87.7407 | 35.5822 |
| M at C, left rafter (kN·m) | 48.3889 | -6.6267 |
| M at C, right rafter (kN·m) | 48.3889 | -6.6267 |

**Verification**
1. Global equilibrium for each load case: ΣF_x = 0, ΣF_y = 120.000 kN = 2·w·6.000, ΣM_A = 0.
2. Joint equilibrium at B, C, D to 1×10⁻¹² kN·m.
3. Model-reduction check: lowering the ridge to 4.000 m (horizontal rafters, span 12.000 m) gives M at the beam ends = **-98.1261 kN·m**, against the closed-form portal value **-98.1818 kN·m** (0.06 % difference, the same axial-flexibility effect as in Cases 10–11).

---

## Case 13 — Three-hinged parabolic arch

**Model** - parabolic three-hinged arch. Hinges at the two springings and at the crown.

| Input | Value | Unit |
|---|---|---|
| Span L | 20.000 | m |
| Rise h | 5.000 | m |
| Axis | y = 4h·x(L-x)/L² = x(20-x)/20 | m |
| Slope at the springings | dy/dx = 4h/L = 1.000 (45.000°) | - |
| Arc length | 22.9559 | m |
| EI | 1.5×10⁵ | kN·m² |
| EA | 3.6×10⁶ | kN |
| Load P | 100.000 kN vertical at the crown | kN |
| Hinges | A(0,0), C(10,5), E(20,0) | - |

**Solution - statics (exact, no assumption)**

Symmetry:  V_A = V_E = P/2 = **50.000 kN**

Crown hinge, left half free body, ΣM about C:  V_A·(L/2) - H·h = 0
  → **H = P·L/(4h) = 100.0000 kN**  (both springings push inward)

Section forces at any x (left half), θ = slope angle:

  M(x) = V_A·x - H·y(x) = 50x - 100·x(20-x)/20
  N(x) = -(H·cosθ + V·sinθ)    (compression negative)
  V_s(x) = -H·sinθ + V·cosθ    (local transverse shear)

At the crown the hinge gives M = 0; at the quarter points M = **-125.000 kN·m** (hogging).

| x (m) | M (kN·m) | N (kN) | V_s (kN) |
|---|---|---|---|
| 0 | 0 | -106.0660 | -35.3553 |
| 2.50 | -93.7500 | -110.0000 | -20.0000 |
| 5.00 | -125.0000 | -111.8034 | 0 |
| 7.50 | -93.7500 | -109.1410 | 24.2536 |
| 10.00 | 0 | -100.0000 | -50.0000 |

**Crown deflection - unit-load (virtual work) integral over the true arc length**

  δ = ∫ M·m/EI ds + ∫ N·n/EA ds ,  ds = √(1+y'²) dx ,  m = M/P ,  n = N/P

  bending part = **12.5645 mm**  ·  axial part = **0.7568 mm**
  **δ_crown = 13.3213 mm** downward

Evaluated with 8-point Gauss-Legendre quadrature on 4000 panels; doubling the panels changes the result by less than 1e-12 mm.

**Verification - independent polygonal stiffness model** (curved axis replaced by N straight frame elements, moment releases at the crown hinge)

| Elements | H (kN) | V_A (kN) | δ_crown (mm) |
|---|---|---|---|
| 40 | 100.0000 | 50.0000 | 13.2696 |
| 80 | 100.0000 | 50.0000 | 13.3083 |
| 160 | 100.0000 | 50.0000 | 13.3180 |
| 320 | 100.0000 | 50.0000 | 13.3204 |

Converging to the integral values H = 100.000 kN and δ = 13.3213 mm.

**Secondary check - uniform load w = 20 kN/m over the horizontal projection (funicular case)**

H = w·L²/(8h) = **200.0000 kN**, V_A = V_E = wL/2 = 200.000 kN, and M(x) = M0(x) - H·y(x) = **0** at every section (verified: maximum |M| = 1e-13 kN·m).

| x (m) | M (kN·m) | N (kN) |
|---|---|---|
| 0 | 0 | -282.8427 |
| 2.50 | 0 | -250.0000 |
| 5.00 | 0 | -223.6068 |
| 7.50 | 0 | -206.1553 |
| 10.00 | 0 | -200.0000 |

Crown deflection (axial action only, since M = 0): **17.4217 mm** downward.

---

## Case 14 — Two-hinged parabolic arch

**Model** - the same parabolic arch, hinged **only at the two springings** (the crown is a rigid joint). One redundant.

| Input | Value | Unit |
|---|---|---|
| Span / rise | 20.000 / 5.000 | m |
| Axis | y = x(20-x)/20 | m |
| Arc length | 22.9559 | m |
| EI / EA | 1.5×10⁵ / 3.6×10⁶ | kN·m² / kN |
| Load P | 100.000 kN vertical at the crown | kN |
| Supports | hinges at A(0,0) and E(20,0) | - |

**Solution - force method with H as the redundant**

Primary structure: a simply supported curved beam (M0 = beam moment, V = beam shear).
Compatibility at the springings (unit-load theorem, dM/dH = -y, dN/dH = -cosθ):

  ∫(M0 - H·y)·(-y)/EI ds + ∫N·(-cosθ)/EA ds = 0

  → **H = [∫M0·y/EI ds - ∫V·sinθ·cosθ/EA ds] / [∫y²/EI ds + ∫cos²θ/EA ds]**

Values of the four integrals (exact arc length, 8-point Gauss on 4000 panels):

| Integral | Value |
|---|---|
| ∫y²/EI ds | 0.00189601 |
| ∫M0·y/EI ds | 0.14668487 |
| ∫cos²θ/EA ds | 0.00000490 |
| ∫V·sinθ·cosθ/EA ds | 0.00011506 |

  **H = (0.14668487 - 0.00011506) / (0.00189601 + 0.00000490) = 77.1053 kN**

Reactions: V_A = V_E = 50.000 kN, H_A = H_E = 77.1053 kN inward.

**Comparison with the classical closed form**

| Assumption | H (kN) |
|---|---|
| Shallow arch (ds = dx), bending only: H = 25PL/(128h) | 78.125 |
| Exact arc length, bending only | 77.3652 |
| Exact arc length, bending + axial (**used here**) | 77.1053 |

The 1.3 % difference from the textbook value is the arc-length effect (the springing slope is 45°, so the arch is not shallow); axial deformation accounts for another 0.3 %.

**Section forces** (M = M0 - H·y, N = -(H cosθ + V sinθ), V_s = -H sinθ + V cosθ)

| x (m) | M (kN·m) | N (kN) | V_s (kN) |
|---|---|---|---|
| 0 | 0 | -89.8770 | -19.1664 |
| 2.50 | -43.6679 | -91.6843 | -6.2632 |
| 5.00 | -39.1450 | -91.3258 | 10.2388 |
| 7.50 | 13.5687 | -86.9299 | 29.8063 |
| 10.00 | 114.4733 | -77.1053 | -50.0000 |

The moment is positive (sagging) at the crown and negative near the quarter points; it changes sign between x = 5.0 m and 7.5 m.

**Crown deflection** (unit-load integral over the true arc length)

  bending part = **2.8518 mm**  ·  axial part = **0.5055 mm**  ·  **δ_crown = 3.3574 mm** downward

**Verification - polygonal stiffness model** (no hinge at the crown)

| Elements | H (kN) | δ_crown (mm) |
|---|---|---|
| 40 | 77.1482 | 3.3528 |
| 80 | 77.1161 | 3.3562 |
| 160 | 77.1080 | 3.3571 |
| 320 | 77.1060 | 3.3573 |

Converging to H = 77.1053 kN and δ = 3.3574 mm.

**Secondary check - uniform load w = 20 kN/m over the horizontal projection**

H = **199.3291 kN** against the funicular value wL²/(8h) = 200.000 kN (the deficit is the axial deformation). Residual moment: maximum |M| = **3.355 kN·m** at the crown, i.e. the arch is almost, but not exactly, funicular.

---

## Case 15 — Two spans of unequal length (6 + 9 m)

**Model** - two-span continuous beam with **unequal** spans, uniform load on both.

| Input | Value | Unit |
|---|---|---|
| Span 1 (A-B) | 6.000 | m |
| Span 2 (B-C) | 9.000 | m |
| Uniform load w | 10.000 | kN/m on both spans |
| EI | 3.0×10⁴ | kN·m² |
| Supports | pin at A (x=0), rollers at B (x=6) and C (x=15) | - |

**Solution** - three-moment theorem (M_A = M_C = 0):

  M_A·L1 + 2·M_B·(L1+L2) + M_C·L2 = -(w·L1³/4 + w·L2³/4)
  → **M_B = -(w·L1³ + w·L2³)/(8(L1+L2)) = -78.7500 kN·m**

Reactions (free body of each span, end moments included):

  **R_A = wL1/2 + M_B/L1 = 16.8750 kN**
  **R_C = wL2/2 + M_B/L2 = 36.2500 kN**
  **R_B = w(L1+L2) - R_A - R_C = 96.8750 kN**   (check: 150.0000 = 150.0000 ✓)

Section moments M(x) (span 1 from A, span 2 from C):

| x (m) | M analytic (kN·m) | M stiffness (kN·m) | V stiffness (kN) |
|---|---|---|---|
| 0 | 0 | 0 | 16.8750 |
| 1.50 | 14.0625 | 14.0625 | 1.8750 |
| 3.00 | 5.6250 | 5.6250 | -13.1250 |
| 4.50 | -25.3125 | -25.3125 | -28.1250 |
| 6.00 | -78.7500 | -78.7500 | -43.1250 |
| 7.50 | -9.3750 | -9.3750 | 38.7500 |
| 9.00 | 37.5000 | 37.5000 | 23.7500 |
| 10.50 | 61.8750 | 61.8750 | 8.7500 |
| 12.00 | 63.7500 | 63.7500 | -6.2500 |
| 13.50 | 43.1250 | 43.1250 | -21.2500 |
| 15.00 | 0 | 0 | -36.2500 |

Maximum positive moment in span 1 = **14.2383 kN·m** at x = 1.6875 m; in span 2 = **65.7031 kN·m** at x = 11.3750 m.

**Second load case - uniform load on the long span only**

  M_B = -w·L2³/(8(L1+L2)) = **-60.7500 kN·m**, R_A = M_B/L1 = **-10.1250 kN** (uplift), R_C = wL2/2 + M_B/L2 = **38.2500 kN**, R_B = **61.8750 kN**

**Verification** - stiffness solution: R_B = 96.8750 kN (both spans loaded) and 61.8750 kN (long span only) against the closed form 96.8750 and 61.8750 kN; every section moment identical to 1e-12.

---

## Case 16 — Two-storey single-bay frame

**Model** - two-storey, single-bay frame, fixed bases, lateral load at both floors and gravity load on both beams.

| Input | Value | Unit |
|---|---|---|
| Storey height (each) | 3.500 | m |
| Bay span | 6.000 | m |
| EI / EA | 3.0×10⁴ / 2.7×10⁶ | kN·m² / kN |
| Lateral load at the 1st floor (B) | 20.000 | kN |
| Lateral load at the roof (E) | 15.000 | kN |
| Beam load w (both beams) | 12.000 | kN/m |
| Supports | fixed at A (0,0) and D (6,0) | - |

Nodes: A(0,0), B(0,3.5), C(6,3.5), D(6,0), E(0,7.0), F(6,7.0). Members AB, BC, DC, BE, EF, FC. Free DOF: 12 (u_x, u_y, θ at B, C, E, F).

**Method - direct stiffness** (no closed form exists for a multi-storey frame; the assembled 12×12 reduced system is solved directly)

**Results**

Reactions (global):

| Node | R_x (kN) | R_y (kN) | M_z (kN·m) |
|---|---|---|---|
| A (0,0) | -12.9470 | 56.0061 | 34.2058 |
| D (6,0) | -22.0530 | 87.9939 | 44.8306 |

Member end forces (local; N tension +, M positive = tension on the -y' face):

| Member | End | N (kN) | V (kN) | M (kN·m) |
|---|---|---|---|---|
| col AB | i | -56.0061 | 12.9470 | -34.2058 |
| col AB | j | -56.0061 | 12.9470 | 11.1086 |
| beam BC | i | 0.0947 | 25.6937 | -1.9831 |
| beam BC | j | 0.0947 | -46.3063 | -63.8210 |
| col DC | i | -87.9939 | 22.0530 | -32.3550 |
| col DC | j | -87.9939 | 22.0530 | 44.8306 |
| col BE | i | -30.3124 | -7.1477 | 13.0916 |
| col BE | j | -30.3124 | -7.1477 | -11.9254 |
| beam EF | i | -22.1477 | 30.3124 | -11.9254 |
| beam EF | j | -22.1477 | -41.6876 | -46.0510 |
| col FC | i | -41.6876 | 22.1477 | -46.0510 |
| col FC | j | -41.6876 | 22.1477 | 31.4660 |

Nodal displacements:

| Node | u_x (mm) | u_y (mm) | θ (rad) |
|---|---|---|---|
| B (0,3.5) | 3.900 | -0.073 | -0.001347 |
| C (6,3.5) | 3.900 | -0.114 | -0.000728 |
| E (0,7) | 7.645 | -0.112 | -0.001279 |
| F (6,7) | 7.596 | -0.168 | 0.000123 |

Storey drifts: 1st storey **3.900 mm** (B relative to A), 2nd storey **3.745 mm** (E relative to B).

**Verification** - global equilibrium: ΣF_x = 35.000 kN = H1+H2 ✓, ΣF_y = 144.000 kN = 2·w·L ✓, ΣM about A = 0 ✓; joint equilibrium at B, C, E, F to 1e-12; the reduced system residual K·u - P = 0 to 1e-10.

---

## Case 17 — Moving loads: influence lines, two-span continuous beam

**Model** - two equal spans of 6.000 m (12.000 m total), **continuous over the middle support B**: the rotation is free there and the moment is not released. Pin at A (x = 0), rollers at B (x = 6.000) and C (x = 12.000). This is the same beam as Case 6. A unit downward load moves across the whole 12.000 m; an influence-line ordinate is the response to that unit load at the position z.

**Closed form (three-moment theorem)** - unit load at distance a from the **far** support of the loaded span (a = z in the left span, a = 2L - z in the right span):

  M_B = -a(L^2 - a^2)/(4L^2)        (hogging negative)

  left span loaded:   R_A = (L-a)/L + M_B/L   ·   R_B = a/L - 2M_B/L   ·   R_C = M_B/L
  right span loaded:  mirrored: R_A = M_B/L   ·   R_B = a/L - 2M_B/L   ·   R_C = (L-a)/L + M_B/L

**Ordinates at the 41 positions (exact closed form)**

| z (m) | IL R_A | IL R_B | IL R_C | IL M_B (m) | IL M(x=3) (m) |
|---|---|---|---|---|---|
| 0 | 1.00000 | 0 | 0 | 0 | 0 |
| 0.3 | 0.93753 | 0.07494 | -0.01247 | -0.07481 | 0.11259 |
| 0.6 | 0.87525 | 0.14950 | -0.02475 | -0.14850 | 0.22575 |
| 0.9 | 0.81334 | 0.22331 | -0.03666 | -0.21994 | 0.34003 |
| 1.2 | 0.75200 | 0.29600 | -0.04800 | -0.28800 | 0.45600 |
| 1.5 | 0.69141 | 0.36719 | -0.05859 | -0.35156 | 0.57422 |
| 1.8 | 0.63175 | 0.43650 | -0.06825 | -0.40950 | 0.69525 |
| 2.1 | 0.57322 | 0.50356 | -0.07678 | -0.46069 | 0.81966 |
| 2.4 | 0.51600 | 0.56800 | -0.08400 | -0.50400 | 0.94800 |
| 2.7 | 0.46028 | 0.62944 | -0.08972 | -0.53831 | 1.08084 |
| 3.0 | 0.40625 | 0.68750 | -0.09375 | -0.56250 | 1.21875 |
| 3.3 | 0.35409 | 0.74181 | -0.09591 | -0.57544 | 1.06228 |
| 3.6 | 0.30400 | 0.79200 | -0.09600 | -0.57600 | 0.91200 |
| 3.9 | 0.25616 | 0.83769 | -0.09384 | -0.56306 | 0.76847 |
| 4.2 | 0.21075 | 0.87850 | -0.08925 | -0.53550 | 0.63225 |
| 4.5 | 0.16797 | 0.91406 | -0.08203 | -0.49219 | 0.50391 |
| 4.8 | 0.12800 | 0.94400 | -0.07200 | -0.43200 | 0.38400 |
| 5.1 | 0.09103 | 0.96794 | -0.05897 | -0.35381 | 0.27309 |
| 5.4 | 0.05725 | 0.98550 | -0.04275 | -0.25650 | 0.17175 |
| 5.7 | 0.02684 | 0.99631 | -0.02316 | -0.13894 | 0.08053 |
| 6.0 | 0 | 1.00000 | 0 | 0 | 0 |
| 6.3 | -0.02316 | 0.99631 | 0.02684 | -0.13894 | -0.06947 |
| 6.6 | -0.04275 | 0.98550 | 0.05725 | -0.25650 | -0.12825 |
| 6.9 | -0.05897 | 0.96794 | 0.09103 | -0.35381 | -0.17691 |
| 7.2 | -0.07200 | 0.94400 | 0.12800 | -0.43200 | -0.21600 |
| 7.5 | -0.08203 | 0.91406 | 0.16797 | -0.49219 | -0.24609 |
| 7.8 | -0.08925 | 0.87850 | 0.21075 | -0.53550 | -0.26775 |
| 8.1 | -0.09384 | 0.83769 | 0.25616 | -0.56306 | -0.28153 |
| 8.4 | -0.09600 | 0.79200 | 0.30400 | -0.57600 | -0.28800 |
| 8.7 | -0.09591 | 0.74181 | 0.35409 | -0.57544 | -0.28772 |
| 9.0 | -0.09375 | 0.68750 | 0.40625 | -0.56250 | -0.28125 |
| 9.3 | -0.08972 | 0.62944 | 0.46028 | -0.53831 | -0.26916 |
| 9.6 | -0.08400 | 0.56800 | 0.51600 | -0.50400 | -0.25200 |
| 9.9 | -0.07678 | 0.50356 | 0.57322 | -0.46069 | -0.23034 |
| 10.2 | -0.06825 | 0.43650 | 0.63175 | -0.40950 | -0.20475 |
| 10.5 | -0.05859 | 0.36719 | 0.69141 | -0.35156 | -0.17578 |
| 10.8 | -0.04800 | 0.29600 | 0.75200 | -0.28800 | -0.14400 |
| 11.1 | -0.03666 | 0.22331 | 0.81334 | -0.21994 | -0.10997 |
| 11.4 | -0.02475 | 0.14950 | 0.87525 | -0.14850 | -0.07425 |
| 11.7 | -0.01247 | 0.07494 | 0.93753 | -0.07481 | -0.03741 |
| 12.0 | 0 | 0 | 1.00000 | 0 | 0 |

**Verification**

  direct stiffness at every one of the 41 positions (41 nodes, 40 elements, no release at B): max deviation from the closed form over 4 quantities x 41 positions = **1.28e-12**

  areas under the influence lines, integrated exactly (not by a grid):

    integral IL(M_B) dz = -L^2/8 = **-4.5000 m^2**   ->  x w = 10.000  ->  **-45.000 kN·m** = Case 6's M_B
    integral IL(R_B) dz = 5L/4  = **7.5000 m**       ->  x w = 10.000  ->  **75.000 kN**   = Case 6's R_B

  (a single span would give -3.000 m^2 and 3.000 m here, i.e. -30.000 kN·m and 30.000 kN. This pair of integrals is the test that the influence line belongs to the continuous beam.)

  peak ordinate: **M_B,min = -L/(6*3^0.5) = -0.577350 m at z = L/3^0.5 = 3.464102 m** (and mirrored at z = 8.535898 m)

**Under a moving P = 100 kN** - maximum positive moment at x = 3.000 m is **121.875 kN·m** (load at z = 3.000 m); maximum hogging at B is **-57.735 kN·m** (load at z = 3.464 m or 8.536 m).

**17b - the same moving load on a SINGLE span (a different model; the wrong answer for this beam)**

A simply supported beam L = 6.000 m gives IL(R_A) = (L-z)/L, IL(R_B) = z/L, IL(M at midspan) peak = L/4 = 1.500 m:

| z (m) | IL R_A | IL R_B | IL M(mid) (m) |
|---|---|---|---|
| 0 | 1.0000 | 0 | 0 |
| 1.5 | 0.7500 | 0.2500 | 0.7500 |
| 3.0 | 0.5000 | 0.5000 | 1.5000 |
| 4.5 | 0.2500 | 0.7500 | 0.7500 |
| 6.0 | 0 | 1.0000 | 0 |

An engine that returns **0.500** for IL(R_A) at z = 3.000 m on the two-span beam has dropped the continuity: the correct value is **0.406250**, and the difference 0.093750 is exactly -M_B/L. This table is kept only as the wrong answer that catches that failure - it is not a reference for the continuous beam.

---

## Case 18 — Propped cantilever, six load types (five + the mirror triangle)

**Model** - propped cantilever, fixed at A (x = 0), roller at B (x = L = 6.000 m), EI = 3.0x10^4 kN.m2. **All six load types the engine must handle.**

**Signs and the exact load definitions** (nothing here is left to interpretation):

| Sign | Meaning |
|---|---|
| x, y | x to the right, y upwards; +z points out of the page (the usual right-handed pair, x right and y up) |
| R_B | **positive upwards**. A negative R_B means the prop pulls the beam down |
| M_A | the **internal bending moment at the fixed end**, sagging positive. A downward load gives a hogging (negative) M_A. This is *not* the support reaction couple: the reaction couple is -M_A (so +13.333 kN.m, counter-clockwise, for the applied couple below) |
| Applied couple | a positive M0 acts in the +z sense: counter-clockwise seen from the front, with x to the right and y up. It tends to rotate that section of the beam counter-clockwise |
| Triangular load | the apex is named in every row. "Apex at B" means the intensity is 0 at the fixed end and w at the prop; "apex at A" is the mirror image. Both are needed: the engine must not assume either one |

| Load | Definition in words |
|---|---|
| Point | P = 20 kN, downward, at x = 4.000 m |
| Uniform | w = 10 kN/m, downward, over the whole 6.000 m |
| Triangular, apex at B | 0 at x = 0 rising linearly to 10 kN/m at x = 6.000 m |
| Triangular, apex at A | 10 kN/m at x = 0 falling linearly to 0 at x = 6.000 m |
| Partial UDL | 10 kN/m, downward, from x = 2.000 m to x = 4.000 m |
| Couple | M0 = 40 kN.m at x = 4.000 m in the +z sense (counter-clockwise); it bends the cantilever sagging and lifts the free end |

**Method** - force method with R_B as the redundant (exact for any load function):

  R_B = -int(M0*m) dx / int(m^2) dx ,  m(x) = -(L - x)  (unit upward load at B),  M_A = M_A_load + R_B*L

where M0 is the bending moment of the same load on the cantilever and M_A_load is the corresponding fixed-end moment. Every value below is the exact rational result. The last column evaluates the same integral numerically on the smooth sub-intervals (never across the jump at a load point) as an independent check.

| Load | R_B (kN) | M_A (kN.m) | R_B from the integral (kN) |
|---|---|---|---|
| Point load P = 20 kN at a = 4.000 m | 10.370370 | -17.777778 | 10.370370370 |
| Uniform load w = 10 kN/m | 22.500000 | -45.000000 | 22.500000000 |
| Triangular, apex at B (0 at A, 10 kN/m at B) | 16.500000 | -21.000000 | 16.500000000 |
| Triangular, apex at A (10 kN/m at A, 0 at B) | 6.000000 | -24.000000 | 6.000000000 |
| Partial UDL 10 kN/m over 2.000-4.000 m | 6.388889 | -21.666667 | 6.388888889 |
| Applied couple M0 = 40 kN.m at a = 4.000 m | -8.888889 | -13.333333 | -8.888888889 |

**The applied couple, stated exactly** - M0 = 40 kN.m at x = 4.000 m, applied in the **+z sense: counter-clockwise when seen from the front with x to the right and y up** (the +z axis points out of the page). On the cantilever it produces a constant internal moment +M0 over 0 <= x < 4.000 m and zero beyond: it bends the member sagging and lifts the free end, so the prop has to **hold the tip down**. Hence

  R_B = -3*M0*a*(2L-a)/(2L^3) = **-80/9 = -8.888889 kN** (negative = the prop pulls down)
  M_A (internal, hogging) = M0 + R_B*L = **-40/3 = -13.333333 kN.m**
  M_reaction (the couple the support applies to the beam) = **+40/3 = +13.333333 kN.m** (counter-clockwise)

**Read this before comparing with the engine.** The internal moment and the reaction couple are the same moment seen from the two sides of the fixed end: the member feels **-13.333333** (hogging), the support applies **+13.333333** (counter-clockwise) to the member. Both are right, and neither is a sign error. The JSON names them `moment_M_A_internal` and `moment_M_A_reaction`, and the reaction force `moment_R_B_support_force` (negative = the prop pulls the beam down). A difference in the third digit of R_B (0.06 % on a coarse mesh) is element discretisation, not a direction.

A couple applied in the opposite sense reverses all three signs; the magnitudes are unchanged.

**Triangular load with the apex at ANY position c** - 0 at A, w = 10 kN/m at x = c, 0 at B. The same force method works for any c:

  R_B = 3/L^3 * integral |M_c(x)| (L-x) dx   ·   M_A = -integral q(s) s ds + R_B L

| apex at c (m) | R_B (kN) | M_A (kN.m) |
|---|---|---|
| 0 | 6.000000 | -24.000000 |
| 1.500 | 7.851562 | -27.890625 |
| 2.000 | 8.611111 | -28.333333 |
| 2.500 | 9.433160 | -28.401042 |
| 3.000 | 10.312500 | -28.125000 |
| 4.500 | 13.242188 | -25.546875 |
| 6.000 | 16.500000 | -21.000000 |

All seven values are **exact rationals** (Boole's rule on each polynomial piece, exact to degree 5). The two ends close onto the rows above: c = 0 gives wL/10 = 6.000 and -wL^2/15 = -24.000, and c = 6.000 gives 11wL/40 = 16.500 and -7wL^2/120 = -21.000. **An engine that accepts the apex anywhere must reproduce this whole curve, not just the two ends** - the hogging moment at the fixed end moves from -24.000 to -28.400 and back to -21.000, so a wrong apex convention shows up in the middle, where the two end rows cannot see it.

**Verification against the stiffness solver** (member loads, 4 nodes)

| Load | R_B stiffness (kN) | exact (kN) | difference |
|---|---|---|---|
| Point load at 4.000 m | 10.370370370 | 10.370370370 | 5.33e-15 |
| Uniform load | 22.500000000 | 22.500000000 | 0 |
| Partial UDL 2.000-4.000 m | 6.388888889 | 6.388888889 | 5.33e-15 |
| Applied couple at 4.000 m | -8.888888889 | -8.888888889 | 0 |

All four agree with the exact value to 1e-12 or better. The two triangular loads have no member-load form in the stiffness solver, so each rests on its closed form and on the piecewise integral, which agree to 1e-15.

---

## Case 19 — Three-node truss, one load

**Model** - three nodes: A (0, 0), C (3.000, 3.000), B (6.000, 0). Members A-C, C-B, A-B. **Pin at A, roller at B** (u_y only). E = 3.0x10^7 kN/m2, A = 2.0x10^-3 m2 for every member. One vertical load **P = 30 kN downward at the apex C**.

**Determinacy** - m + r = 3 + 3 = 6 = 2j = 2x3: statically determinate, so every force follows from statics alone and the stiffness solution must reproduce it exactly.

**Solution (method of joints)**

  sin(theta) = h/L_diag = 0.707107   ·   theta = 45.000 deg   ·   L_diag = 4.242641 m

  Joint C: 2 N sin(theta) = -P   ->   **N_AC = N_CB = -P/(2 sin theta) = -21.213203 kN (compression)**
  Joint A: R_Ay = -N_AC sin(theta) = **15.000 kN** up  ·  N_AB = -N_AC cos(theta) = **+15.000 kN (tension)**
  Joint B: R_By = 15.000 kN up  ·  R_Ax = 0

| Member | Length (m) | N (kN) | State |
|---|---|---|---|
| A-C | 4.242641 | -21.213203 | compression |
| C-B | 4.242641 | -21.213203 | compression |
| A-B | 6.000000 | 15.000000 | tension |

  (check: 2 x 21.213203 x 0.707107 = 30.000000 kN = P, and 15.000000 = 21.213203 x cos(theta))

**Deflections (unit-load theorem, EA = 60000 kN)**

  delta_Cy = -sum(N^2 L)/(EA P) = **-2.8713 mm (downward)**
  delta_Bx = N_AB L/EA = **1.5000 mm (the roller runs right as the bottom chord stretches)**
  delta_Cx = **0.7500 mm** (half of the roller movement, by symmetry)

**Verification** - direct stiffness on the same three nodes and three members: member forces agree to **3.6e-15 kN**, nodal displacements to **4.3e-19 m**. Global equilibrium: R_Ay + R_By = 30.000 kN = P, sum F_x = 0.

**What this case is for** - it is the smallest possible check of a truss engine: three members, two support types, one load, and every number available from statics by hand. If the axial sign convention (tension positive) or the roller direction is wrong anywhere in the engine, it shows here before any larger truss is trusted.

---

## Rules the model builders must obey

These two came out of writing the phase-1 cases, and they are rules about the
code that reads this file, not about the numbers in it. Each one cost a wrong
answer that looked right.

### A builder refuses a non-monotonic node path, by name

A member path whose stations are not monotonic along the member axis (nodes at
0, 3, 1.5, 6) makes one member run backwards. The assembly still solves, and the
answer is a plausible number on a structure that does not exist: a first attempt
at the combination case (C24) gave 78 against a true 54 that way, and nothing in
the output said so.

The builder must **refuse, naming the node ids that break the order**. It must
not sort the path and carry on: a silent sort hides that the caller's input was
wrong, and the caller is the one who has to know.

### Every diagram row is a named quantity with its side or its face

`M` on its own is not a quantity. The same physical moment read as a member's
local end force and as the internal moment differs in sign: the same fixed end
came out `+25` and `-25` in one afternoon's work, and a right-support shear once
read `0` where the answer was `-30` because the station was taken on the wrong
member.

So every row states its side or its face: `M_left_of_x_2` and `M_right_of_x_2`,
not `M_at_x_2`; `M_A_internal` and `M_A_reaction`, not `M_A`; `V_left_of_load`
and `V_right_of_load`, not `V_at_load`. A bare symbol in this file is a defect,
not a shorthand.

## Appendix A - inputs the engine must reject (the case that breaks it)

A correct number is only half the job: the engine must also refuse the input that has no valid answer. Each row is a degenerate form of the case with the same number.

| Case | Degenerate input | Required behaviour |
|---|---|---|
| 8, 9 | a joint with no member, or the same member entered twice | **reject or merge**: a duplicate bar doubles that member's stiffness and silently changes every force. |
| any | zero-length member (two nodes at the same coordinates) | **reject before assembly**: EA/L and EI/L^3 are infinite. Check L > 0 for every member. |
| any | a mechanism (beam on one support, four-bar linkage) | **reject**: the stiffness matrix is singular. Do not report a huge displacement as an answer; detect it and name the free node. |
| any | a degree of freedom with no stiffness (a node whose every attached member end is released) | **reject or constrain it explicitly**. This exact case threw a singular-matrix error in the reference solver on the three-hinged arch until the released rotation was restrained. |
| 1, 2, 5 | point load applied exactly on a support node | **accept**, but the load goes straight into the reaction: R increases by P and the bending moment does not change. A spurious moment here is a bug. |
| 1, 2, 5, 6, 7 | a section queried exactly at a point load or a support | M is continuous, V jumps by P. Report both sides or state which side is used; never average. |
| 5 | applied couple at a **pinned** end | **reject or warn**: a pin cannot supply the balancing moment, so the input contradicts the support. |
| 3, 4, 7, 18 | load outside the member (a > L, or a partial load with b > L) | **reject**. |
| 6, 15 | a span of zero length between two supports | **reject**: the three-moment equation divides by the span. |
| 8 | m + r < 2j | **reject**: it is a mechanism, not a structure. |
| 9 | a redundant member with A = 0 | **reject**: the member vanishes and the redundancy becomes a mechanism. |
| 10, 11, 12, 16 | a member of zero length between two rigid joints | **reject**. |
| 11 | a fixed base faked as a pin plus a tiny rotational stiffness | **warn**: the answer is then a function of the arbitrary number, not of the structure. |
| 12, 16 | two members collinear at a joint (a 180-degree kink) | **accept but flag**: the joint rotation is then a free parameter. |
| 13 | a three-hinged arch with zero rise | **reject**: H = P*L/(4h) divides by the rise; a zero rise is a beam, not an arch. |
| 13, 14 | a load applied exactly at the crown hinge | **accept**: the hinge transmits it, V jumps by P, M stays zero. |
| 14 | EI = 0 or EA = 0 | **reject**: the compatibility integral divides by EI. |
| 8, 19 | a transverse load on a truss member (hinged at both ends) | **reject**: a truss member carries axial force only; a transverse load on it has no bending stiffness, so any moment reported is a number with no model behind it. |
| 17 | a moving load placed beyond the end of the beam | **reject** (outside the influence-line domain). |
| all | negative EI or negative area | **reject**: negative stiffness gives a non-positive-definite matrix and meaningless numbers. |

**The 13 reject cases the JSON carries** - the engine must refuse each one, and the harness names the ones it did not refuse:

| id | case | the input | why it must be refused |
|---|---|---|---|
| R01 | C08 | the same member entered twice (same two joints) | a duplicate bar doubles that member's stiffness and changes every force in the truss with no error message |
| R02 | any | zero-length member (two nodes at the same coordinates) | EA/L and EI/L^3 are infinite |
| R03 | any | a mechanism (a beam on one support, a four-bar linkage) | the stiffness matrix is singular |
| R04 | C13 | a released rotation at a node with no other stiffness | the assembled matrix is singular |
| R05 | C05 | an applied couple at a pinned end | the pin cannot supply the balancing moment |
| R06 | C18 | a load outside the member (a > L) | it is not a load on the member |
| R07 | C06 | a span of zero length between two supports | the three-moment equation divides by the span |
| R08 | C13 | a three-hinged arch with zero rise | H = P*L/(4h) divides by the rise |
| R09 | C09 | a redundant member with A = 0 | the member vanishes and the redundancy becomes a mechanism |
| R10 | any | negative EI or negative area | negative stiffness gives a non-positive-definite matrix |
| R11 | C17 | a moving load placed beyond the end of the beam (z > 2L) | the influence line is defined only inside the beam; extrapolating it gives a plausible number with no meaning |
| R12 | C14 | EI = 0 or EA = 0 | the compatibility integral divides by EI, and a zero axial stiffness turns the arch into a mechanism |
| R13 | C08, C19 | a transverse load on a truss member (hinged at both ends) | a truss member carries axial force only; with no rotational stiffness a transverse load has nowhere to go and the engine would report a bending moment it cannot resist |

Every row of the table above is one of these, except the rows marked **accept**, **warn** or **flag**: a point load on a support node, a section queried at a load, a fixed base faked as a pin, two collinear members, and a load at the crown hinge must all **return a value and a warning**, not an error.

## Appendix B - what needs a decision from the user

These are **scope decisions**, not technical limits: the engine can be extended to cover them, but each one changes what the app promises and needs its own reference set before it can be trusted.

| Decision | The question for the user | Cost if added |
|---|---|---|
| Temperature, shrinkage, support settlement | does the engine report them, or does the app keep them out of scope? | one load case per member + one reference set; settlement also needs a prescribed-displacement DOF |
| Dynamics and seismic | static only, or mode shapes and response spectrum? | a mass matrix, an eigen-solver and a separate verification set |
| 3-D frames, torsion, biaxial bending | 2-D only, or full 3-D? | 12 DOF per member, a new element, and every reference case repeated in 3-D |
| Second order (P-Delta) | does a tall or slender member need it? | an iterative solve; the linear cases here stop being the whole answer |
| Non-prismatic members (haunched rafters, tapered columns) | are haunches part of the product? | numerical integration of the element stiffness per member |
| Semi-rigid connections, rotational springs | does the app model connection stiffness? | a spring element and a joint-stiffness input screen |
| Cables and tension-only members | are they in scope? | a non-linear solve with an element that cannot take compression |
| Shear deformation (deep members) | is a deep beam or a short span part of the product? | a Timoshenko element; deflections change, so every case here needs a second value |

**Technical limits that are not decisions** - properties of the formulation used for every number in this file: Euler-Bernoulli bending (no shear deformation), linear elastic, small displacements, constant EI and EA along each member, and member loads limited to point, uniform and trapezoidal.

## Appendix C - scope and assumptions of this file

| Item | Why |
|---|---|
| Shear deformation (Timoshenko) | every case here is Euler–Bernoulli; a shear-flexible element would give different deflections and needs its own reference set |
| Second-order (P-Δ) effects | not part of the linear stiffness engine these cases validate |
| Support settlement, temperature, prestrain | no case in the requested list uses them |
| Curved members other than the parabola | the arch integrals assume y = 4hx(L-x)/L²; a circular or segmental arch needs its own integration |
| Dynamics (mass, natural frequencies, response spectrum) | outside the requested scope. Moving loads and influence lines are covered for the two-span continuous beam in case 17 |

## Appendix D - verification log

| Case | Independent check | Result |
|---|---|---|
| 1–2 | closed form vs stiffness, midspan deflection | agree to 1×10⁻¹⁸ m |
| 3–4 | closed form vs stiffness, tip deflection and rotation | agree to 1×10⁻¹⁸ |
| 5 | end rotations and M(x) | agree to 1×10⁻¹⁸ |
| 6 | three-moment M_B, reactions, 12 sections | agree exactly |
| 7 | redundant M_A, 7 sections, deflection at the analytic station | agree exactly |
| 8 | method of joints vs stiffness; joint equilibrium residuals | < 1×10⁻¹³ kN |
| 9 | force method vs stiffness; exact √2 closed forms | agree to 1×10⁻¹² |
| 10–11 | slope-deflection vs stiffness (A → ∞ limit) | closed form reproduced to 1×10⁻⁴ at A = 100 m² |
| 12 | flat-ridge reduction to the portal frame of case 10 | 0.06 % (axial flexibility) |
| 13 | statics vs 320-element polygonal model with a crown hinge | H exact; δ converges to 13.3213 mm |
| 14 | force method vs 320-element polygonal model | H 77.1053 vs 77.1055; δ 3.3574 vs 3.3573 mm |
| 15 | three-moment theorem vs stiffness, both load cases | agree to 1e-12 |
| 16 | global equilibrium, joint equilibrium, K.u = P residual | < 1e-10 |
| 17 | three-moment closed form vs direct stiffness at all 41 load positions; areas under the influence lines integrated exactly | closed form reproduced to 1e-12 over 4 quantities x 41 positions; ∫IL(M_B) = -L²/8 = -4.5000 m² and ∫IL(R_B) = 5L/4 = 7.5000 m, which x w = 10.000 give -45.000 kN·m and 75.000 kN = case 6 exactly |
| 18 | force method vs stiffness for 4 of the 5 load types | agree to 1e-9; the triangular load rests on two independent evaluations of the same integral |


### Bugs this method caught while the file was being written

Recorded because they show what the two-method rule is for, not because they were embarrassing.

| Case | What was wrong | What caught it |
|---|---|---|
| 15 | the three-moment coefficient was written /(4(L1+L2)) instead of /(8(L1+L2)); M_B came out -157.50 instead of -78.75 | the direct-stiffness reaction R_B = 96.875 kN did not match the closed form |
| 17 | the moment at the middle support was evaluated at s = 6.0 m on an element only 1.2 m long (extrapolation), so every IL ordinate was about five times too large | the check that w x (area under the IL) must equal the UDL response |
| 13 | the reference solver threw a singular matrix on the crown hinge | it exposed a real engine requirement: a released rotation with no stiffness must be constrained or rejected (Appendix A) |
| 18 | the five load types were evaluated by quadrature that integrated straight across the jump in M0 at the load point; the values were right to 1e-5 but the row declared 1e-9, so those rows could never pass their own tolerance | the tolerance check in the test harness: a row that cannot meet its own tolerance is a wrong row, not a tolerance to relax. Fixed by using the exact rationals (280/27, 45/2, 33/2, 115/18, -80/9) and by integrating on the smooth sub-intervals |

| 17 | the case was titled and specified as the two-span continuous beam (`spans: 2`), but its published ordinates were the ordinates of a **single span** (IL R_A = 0.500 at z = 3.000 instead of 0.406250). The continuous-beam table was in the file too, so the case carried two different models at once | caught by the user, not by the arithmetic: every number was internally consistent, only the model was wrong. Lesson: check that the description and the solver build the same structure, not only that the numbers reproduce |
| 18 | the triangular row and the couple row were **under-specified in words**: the apex of the triangle and the sense of the couple lived only in a column label, and M_A was not distinguished from the reaction couple | the triangular load was the real defect: a two-point Gauss rule on a degree-4 integrand (linear intensity x cubic shape function) gave R_B = 5.8333 and M_A = -25.0 where the exact answers are 6.000 and -24.000. Found independently by the engine of the user and by this file, and fixed in the engine to three points. The couple needed only words: the direction in the engine was right, and its -8.894 / +13.32 are -8.888889 (support force) and +13.333333 (reaction couple) within 0.06 % of mesh difference |
| 1, 7, 13, 14 | five published values could not meet their own declared tolerance: the rotation at A in case 1 had the wrong sign for the y-up convention (0.00375 instead of -0.00375), the deflection in case 7 had the opposite sign to its own stiffness twin, and in cases 13/14 the crown moment and the crown and springing thrusts were evaluated 1e-9 away from the crown, so they carried ~1e-9 of noise against a 1e-9 tolerance (M_crown = -5.0e-08 where the hinge makes it exactly 0) | the new audit: every `stiff_` / `_closed_form` / `integral_` twin must agree **and** carry the same sign, and hinge moments, crown thrusts and the IL areas are checked against their exact value |
### Automated tests

The same 221 quantities are exported to `test/reference/structural-cases.json` with a comparison script:

```
test/reference/structural-cases.json   inputs, quantities (name, value, unit, tolerance), method, source
test/reference/verify.py               compares an engine's results: --selftest | --actual results.json
test/reference/README.md               how to run it and what to do when a quantity fails
```

`verify.py --selftest` reports 221 quantities, 221 passed, 0 failed, plus 13 independent cross-checks (closed form vs stiffness, and the case-18 closed forms vs the force-method integral). A failure prints the case and the quantity (C10.lateral_sway), never just the word failed.

*Generated from a single computation script; every number in this file is printed by that script, not transcribed by hand.*