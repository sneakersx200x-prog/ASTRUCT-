# The section engine

The properties and the behaviour of a cross-section: its area, its centroid, its
second moments, its principal axes, and - for a reinforced-concrete section -
what it does under a moment, up to the curve that says how much rotation a
moment buys.

Pure Dart. No Flutter, no `dart:ui`, no widget binding: `test/engine/
layer_guard_test.dart` fails the build if that stops being true, and this
directory is arithmetic from top to bottom.

## What is in it

| file | what it computes |
| --- | --- |
| `geometry.dart` | the six integrals a plane area is made of, the moves between axes (shift, rotation, to the centroid), the cut of a polygon above a horizontal line, and the circle outline |
| `properties.dart` | the analysis of one set of integrals: centroid, Ix, Iy, Ixy, the principal moments and their angle, the section modulus at each extreme fibre, the radii of gyration |
| `shapes.dart` | rectangle, circle, hollow circle, T, inverted T, L, I, channel, arbitrary polygon, and a composite of named parts with voids |
| `rc_section.dart` | gross, uncracked transformed (modular ratio) and cracked sections for any shape and any number of steel layers, and the stress a service moment puts on the cracked section |
| `moment_curvature.dart` | the moment-curvature curve by strain compatibility: a concrete law, an elastic-perfectly-plastic steel, the neutral axis found at every curvature, and the yield and ultimate points identified on the curve |
| `validation.dart` | what is refused and why, and the five warnings a section can carry |
| `section_engine.dart` | the entry point: `propertiesOf(outer:, holes:)`, `Section`, `areaAboveMm2`, `widthAtMm` |

## The two conventions, and the one place they meet

**Geometry** is x to the right, y upward, millimetres. A shape is placed where
it is drawn, so a rectangle standing on y = 0 has its bottom face there.

**Reinforced concrete** is written the way an engineer writes it: a depth d
measured down from the compression face. `rc_section.dart` converts
between the two in two functions, `yOfDepth` and `depthOfY`, and nowhere else.
Both are tested.

## What is verified, and how

The case file is `test/engine/section/cases.json`, and the row in
`deck/docs/verification-status.md` says what it covers and what it does not.

`test/engine/section/` holds the assertions. Each expected value is a closed
form worked out in the comment above it, so a reader can check the arithmetic
without running anything.

- **Every shape against a hand answer.** A rectangle's Ix is `b h^3 / 12`, a
  circle's is `pi d^4 / 64`, a T's centroid is `sum(A y) / sum(A)`, an L's
  principal angle is `0.5 atan(-2 Ixy / (Ix - Iy))` checked against a case
  solved by hand.
- **Every shape two ways.** The named shape's closed form is compared with the
  same shape's outline integrated by Green's theorem. The two share no
  arithmetic, so a transposed flange width cannot survive.
- **The same shape three ways.** A T as one polygon of eight corners, as the
  named shape, and as a composite of two rectangles: one area, one centroid, one
  inertia.
- **Rotation.** A shape turned by 37, 90 and -12.5 degrees keeps its principal
  moments and moves its principal angle by exactly the turn.
- **The cracked section.** A rectangle against the quadratic root, a T with the
  neutral axis in the flange against the algebra written out above the test, and
  Icr against both bounds it has to sit between: the steel's own share and the
  gross second moment about the same axis.
- **The curve.** The ultimate moment of an under-reinforced rectangle against
  `As fyd (d - a/2)`, of a doubly reinforced one against the two-part closed
  form, and - with the triangular concrete law - the neutral axis and the moment
  against the cracked elastic section that `rc_section.dart` solves in
  closed form. That last one is the strongest check in the directory: the same
  section, reached by a strain iteration and by an algebra, has to give the same
  number.
- **The contract of §7.** Every refusal has a test that asserts which exception
  was thrown, and every warning has a case that makes it appear - so removing one
  of them, or letting a new warning shadow one, fails the build.
- **A regression guard.** `design/beam/section_properties.dart` still returns
  the numbers the beam deflection chain was built on, and this engine reproduces
  them for the same geometry.

## What it does not claim

- **No code clause is printed here.** The geometry is arithmetic. The
  reinforced-concrete files take every coefficient as an argument: the two
  moduli, fcd, the block depth ratio, the crushing strain. Which gamma and which
  clause produced them is decided in the code layer (`codes/`), at the call,
  and never in this directory.
- **No cracking moment.** It needs the concrete's tensile strength, which is a
  code value this directory does not hold. A caller who has it can compare
  before believing the cracked stresses; below that moment the linear cracked
  numbers overstate both stresses.
- **One axis.** The analysis is bending about the horizontal axis. A steel layer
  is placed by its depth only; its position across the width would matter for
  Iy and is not invented.
- **No shear, no torsion, no bond.** A section analysis is not a member design.
- **The curve's plateau is real.** With a perfectly plastic steel and a
  rectangular block, the moment cannot rise after the steel yields: the
  compression resultant is fixed at As fyd, so the block depth and the lever arm
  are fixed with it. The curve rises to yield and then runs flat to the
  concrete's crushing strain. That is what those two laws do; a rising branch
  after yield would be a stiffness neither law has.
- **A circular boundary is exact everywhere, including where it is cut.** The
  segment above a horizontal line has a closed form and is computed with it. The
  only polygon in this directory is `circleOutline`, which exists for drawing
  and for the connectivity check, and no analysis reads it.

## Units

mm, mm2, mm3, mm4, N, N mm, kN m, MPa. No unit conversion happens in this
directory and none is expected of a caller: a metre is 1000.
