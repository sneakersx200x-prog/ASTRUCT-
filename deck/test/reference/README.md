# Reference cases for the structural-analysis engine

`structural-cases.json` holds the exact solution of 19 models (222 quantities), and 13 inputs the engine must refuse.
`verify.py` compares whatever the engine produces against them.

**The suite is self-contained: three files, no dependencies.** `refdata.py` has
no imports at all - every value is a literal, and the closed form that produced
it is in the comment above it. `verify.py` needs only the JSON. Nothing here
imports a generator, numpy or any other file.

The numbers come from `ASTRUCT-structural-reference-cases.md`, where every case
is derived and checked twice (closed form + an independent direct-stiffness
solution).

## Run

    python3 verify.py --selftest                    # check the file against the reference solvers
    python3 verify.py --actual results.json         # check the engine
    python3 verify.py --json --actual results.json  # machine-readable

Exit code 0 = all pass, 1 = at least one failure.

## results.json

    {"C01": {"R_A": 25.0, "R_B": 25.0, "M_midspan": 75.0},
     "C02": {"R_A": 30.0, ...}}

Only the quantities the engine computes need to be present; a missing one is
reported as a failure by name.

## Pass rule

    abs(actual - ref) <= tol * max(1, abs(ref))

`tol` is 1e-9 unless the quantity says otherwise. It does in two places:

* `*_closed_form` and `integral_*` quantities: an independent evaluation of the
  same number. These are cross-checks, not targets - the target is the value
  without the suffix. Their tolerance is the size of the documented modelling
  approximation, not a numerical tolerance: 5e-3 for the frame closed forms
  (they assume an axially rigid beam; the real difference is 0.05 % to 0.6 %)
  and 1e-9 for the case-18 force-method integrals (exact; they agree to 1e-14).
* arch displacements (`tol` 1e-4): the reference uses an arc-length integral,
  a straight-element model converges to it from below.

## Every quantity carries

`name`, `value`, `unit`, `tol`. Every case carries `id`, `name`, `method`,
`source`, `inputs` and `quantities`. Units are kN, m, kN*m, rad.

## Rejection tests

`reject_cases` lists 10 inputs the engine must refuse (duplicate member,
zero-length member, mechanism, released rotation with no stiffness, couple on a
pin, load outside the member, zero-length span, arch with zero rise, A = 0 on a
redundant member, negative EI). The engine reports them as:

    "rejects": {"R01": true, "R02": true, ...}     // true = the engine rejected it

A false or a missing entry is a failure and is named (R03 not rejected).

## When a test fails

It prints the case and the quantity:

    C10  lateral_sway   expected 0.0124818879   actual 0.0125   diff 1.81e-05   FAIL

Read that one quantity in the reference document (Case 10, lateral only) and
compare it with what the engine computed. Do not re-baseline the JSON to make a
test pass: a changed reference number means either the engine or the reference
is wrong, and the document states which method produced each number.

## Adding a case

1. derive the case in the reference document first (closed form + an
   independent stiffness solution), and write the model in words,
2. add a cNN() function to `refdata.py` returning the quantity list
   (name, value, unit, tol), with the formula in a comment above it,
3. add the case to `CASES`, add its entry to the JSON (id, name, method,
   inputs, quantities), and re-run `verify.py --selftest` and `audit.py`.

Never add a quantity that is not derived in the reference document.
