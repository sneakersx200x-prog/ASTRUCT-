# Findings: what the deck does not apply, and what that will cost later

One entry per thing the code knowingly does not do. A finding is not a bug list:
a bug is something the code gets wrong, a finding is something the code leaves
out and says so. Each one names where the method stops, so a change of method
finds it before it finds a wrong number.

## The flat slab

- **`I_ce = psi I_g`, Eq [6-17] on printed 6-23, is not applied.** The flat slab
  here is the empirical method of cl. 6-2-5-6, which works from the static moment
  of Eq [6-18] and the strip shares of Table 6-5; it never needs a reduced
  stiffness, so nothing in it reads psi. **If the method changes to the
  equivalent frame, this becomes required**: the frame distributes moments by
  member stiffness, and a slab analysed on its gross `I_g` against columns on
  theirs is a stiffer slab than the code describes, which moves moment into the
  slab and out of the columns. The equations are on the page that was read for
  Table 6-4 (6-23): psi = 0.6 + 0.4 (alpha L2a/L1a)(L2a/L1a)^2 for an edge
  column, 0.3 + 0.7 (...) for an interior one, with 0.3 < psi <= 1.0 and
  alpha L2a/L1a <= 1.0.
- **Table 6-4 on 6-23 is not used and is not in the engine.** It distributes
  moments between column and middle strips for slabs designed as continuous
  slabs (75/25, 80/20, 55/45). It is not an alternative to Table 6-5: the two
  belong to two different methods, and taking one for the other would be a flat
  slab designed by the wrong rule.
- **Table 6-3 on 6-18: twenty-nine of its thirty cells are transcribed, not
  read.** The interior row without a drop panel (Ln/33 at fy 420) was read
  against the print. The rest carry `unverified: transcribed` in the engine.
- **The two edge-support types a and b** are defined on p.6-25: a is no edge
  beams, b is edge beams at least three slab thicknesses deep. The engine derives
  the type from the edge beam depth and prints the numbers behind the answer; an
  engineer who overrides it keeps his choice and the line says so.
- **A panel with a drop panel is not divided into strips.** 6-2-5-2-e, p.6-19
  (read from the page, footer ٦-١٩): the column strip is half the smaller bay
  dimension "except where a drop panel is used, when its width is taken equal to
  the width of the drop panel". The engine does not read the drop's width, so a
  panel with one now prints `strip widths: not computed` with that reason instead
  of dividing by the half-panel width, which would put table 6-5's moments in
  strips that are the wrong size. The arithmetic needed is the drop panel's own
  width, which the input already carries as `dropPanelWidthMm`; what is missing is
  the reading of how the clause means it to be measured (the drop's width across,
  or a sixth of the panel each way from the column's centre).
- **D in Eqs [6-18] and [6-19] for a rectangular column is not settled.** The
  page gives D as the column dimension without saying which one, and the engine
  uses `columnXmm` for both directions, which is right for a square column and
  unproven for a rectangular one. The dimension along the span being bent is the
  likely reading - it is the one that shortens the effective span - but the page
  has not been read to say so.
- **The two clauses overlap between 1.5 g and 2 g.** The empirical method is
  allowed while p <= 2 g (condition 3 of 6-2-5-6) and the [6-19] floor starts at
  p > 1.5 g, so a panel between the two has both. Above 2 g the method is
  refused and there is no design to floor, so [6-19] is not applied to a design
  that does not exist. A reader who needs to know which clause governs a panel
  has the two limits on their own rows.

## The slender column

- **Not started, and deliberately.** The braced path needs the clause that gives
  the additional moment; the sway path needs the frame's distributed joint
  moments, which the deck does not produce yet. Closing condition: when the
  frame engine returns moments distributed over the joints, the slender path
  starts. `Madd` is never to be invented: if the clause gives no approximate
  coefficient, the row stays open and marked.

## The circular column

- **The workbook has no circular section.** Formula Audit, row 6771, states that
  the column dimensions AP/AQ are rectangular b/h and that no circular section
  was inspected; the Inputs sheet carries the round type only as the flag in row
  1838. The circular column in this deck is therefore the first implementation,
  cited to the printed code and to Fig 4-13, and no circular result is presented
  as sheet-verified. Its benchmark is the section's own model worked a second
  time outside the engine.
