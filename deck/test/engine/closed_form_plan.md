# closed_form: what is missing, and in what order

Written 29 Dec 2026, before any code. The state below was read from the tree,
and every formula was checked against the numbers in
`test/reference/structural-cases.json` before it was written down.

## Where it stands

`lib/engine/design/analysis/closed_form.dart` knows eight shapes
(`LineShapeKind`: simple, cantilever, propped, fixedFixed, overhang,
continuous2, continuous3, truss) and returns `null` - "no closed form covers
this" - for:

- `overhang`, `propped`, `truss` — lines 272-275, the shapes themselves.
- `LoadKind.partial` and `LoadKind.moment` — no branch, for **every** shape.

So the gap is not three cases. It is three shapes × four load kinds, and the
screen says "no closed form" for a propped beam under a uniform load, which is
one of the eight shapes the screen itself offers.

`LineSolution.shear` (`line_solver.dart:224`) already carries the shear diagram
per member, so shear rows are an addition to `closed_form` and need no engine
work. The step at a point load is two rows - just left and just right - not one
value.

## The formulas, checked against the reference file

Propped cantilever: fixed at A, roller at B, span L, x measured from A.

| load | formula | reference | check |
| --- | --- | --- | --- |
| uniform w | `R_B = 3wL/8`, `M_A = -wL²/8`, `R_A = 5wL/8` | C07, C18 udl | 22.5 / -45 / 37.5 exact |
| point P at a | `R_B = P a²(3L-a)/(2L³)`, `M_A = -P a b(L+b)/(2L²)`, b = L-a | C18 point (a=4, L=6) | 10.37037037037 vs 10.37037037609; -17.7777777778 vs -17.7777777435 |
| triangular, max at A | `R_B = 11wL/40`, `M_A = -7wL²/120` | C18 tri | 16.5 / -21 exact |

Still to derive: `partial` (a uniform load from a to b) and `moment` (a moment
M0 applied at a). Both are integrals of the same two coefficients; neither is
guessed here.

## Two rows of the reference are outside their own tolerance

The rule the file declares is `abs(actual-ref) <= tol*max(1,abs(ref))`, and
every row declares `tol = 1e-9`.

- `C18.moment_R_B = -8.88883997719003`. The closed form is `-80/9 =
  -8.888888...`: difference **4.9e-5**, tolerance 8.9e-9. **5500× outside.**
- `C18.moment_M_A = -13.333039863140172`. The closed form is `-40/3 =
  -13.333333...`: difference **2.9e-4**, tolerance 1.3e-8. **22000× outside.**
- `C18.point_M_A` is also outside, by about 2× (3.4e-8 against 1.8e-8).

Either those two rows are stiffness results carrying mesh error, or the
position of M0 in that case is not where the formula assumes it is. The
tolerance does not move: a row that cannot pass the rule it declares is the row
that is wrong.

The point row is the one that will be noticed first, because it is the one that
is nearly right.

## Order of work

1. `propped` with `uniform`, `point` and `triangular` loads, with shear rows
   (including the two rows at the step).
2. `partial` and `moment` formulas, derived and checked, then the same rows.
3. `overhang` and `truss`: a truss has no bending closed form at all - its
   comparison is the method of joints on the reference's own matrix, not a
   formula - so it stays `null` and the screen keeps saying so.
4. Wire the numbers from `structural-cases.json` into the tests, printing
   `C07.R_B` rather than `failed`.

## The overhang is not a case, it is a restructure

Everything above is written for ONE member: `closedFormCheck` takes
`l = shape.model.memberLength(shape.path.first)` and compares against a formula
for a single span. The overhang shape is three members - an overhang of L/4, the
main span, an overhang of L/4 - so `l` is the first overhang, and a uniform load
"on the member" is a load on a quarter of the beam. A formula added to that
switch would be a formula for a different structure.

So the overhang stays `null`, and the work is to give `closedFormCheck` the
whole line rather than its first member: the total length, the support
positions, and the member a load sits on. That is a change to the function's
shape, not a case in its switch - and it is the same change a truss needs, since
a truss is a chain of members too.

The closed form itself, once the shape is read properly: for symmetric overhangs
of a with a main span of L under a uniform w over the whole length,

  R1 = R2 = w (L + 2a) / 2
  M at each support = -w a² / 2
  M at midspan     = w L² / 8 - w a² / 2

which is worth having, and is not worth writing against the wrong `l`.
