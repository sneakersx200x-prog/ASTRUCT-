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
- **A panel with a drop panel takes the drop's own width.** 6-2-5-2-e, p.6-19
  (read from the page, footer ٦-١٩): the column strip is half the smaller bay
  dimension "except where a drop panel is used, when its width is taken equal to
  the width of the drop panel". The engine now uses `dropPanelWidthMm` for the
  column strip in both directions and gives the middle strip the rest of the bay.
  The page does not say whether the drop's width is the same in both directions;
  the input carries one width, so one width is used, and a drop panel entered
  without a width leaves the strips undivided with that reason rather than
  divided by the wrong number.
- **Condition 2 of 6-2-5-5-أ carries two limits and an edge-bay rule, and only one
  is implemented.** p.6-24 (read from the page): adjacent bays within 10% of the
  larger dimension; bays that are not adjacent within 20% of the larger; and an
  edge bay may be shorter than an interior one and may not be longer. The engine
  checks the 10% between adjacent bays (`adjacentDiff`) and neither of the other
  two, because the input carries one span per direction and not the list of bays
  the other two need. A project with a non-adjacent bay 25% off, or an edge bay
  longer than its interior neighbour, gets a design the method does not allow.
- **`ψ` of [6-17] is read now, and it belongs to the frame method, not to this
  one.** p.6-23 (footer ٦-٢٣), read here: [6-17a] `I_ec = ψ I_g`; [6-17b] for edge
  columns `ψ = [0.6 + 0.4 (α L2a/L1a)] (L2a/L1a)^2`; [6-17c] for interior columns
  `ψ = [0.3 + 0.7 (α L2a/L1a)] (L2a/L1a)^2`; with `0.3 < ψ < 1.00` and
  `α L2a/L1a <= 1.00`; `α` the beam's second moment of area over the slab strip's;
  L1a and L2a the mean of the two spans either side of the column, along and
  across the direction of analysis. It exists to give `I_ec` for the equivalent
  frame of 6-2-5-4, which the engine does not implement, so nothing consumes it
  and it is not applied. That is a reason, not a gap: wiring it into the empirical
  method would be the wrong family of clause. Worth naming as a class: a formula
  that is right but in the wrong method passes every test it is given, because
  the number is right and only its place is wrong. The check that catches it is
  the clause's own title and its consumer, not the arithmetic.
- **Table 6-4 is not the table this method divides by, and there is no conflict
  with 6-5.** p.6-23, read here: table 6-4's own title is the distribution "in
  flat slabs designed as continuous frames", and its percentages are 75/25 for an
  interior bay's negative moment, 80/20 for an exterior bay's negative moment and
  55/45 for the positive moment, column strip / middle strip. Table 6-5, p.6-24,
  divides the empirical method's static moment M. Two tables, two methods; the
  engine implements 6-2-5-5 and divides by 6-5, and applying 6-4 here would be
  the same mistake as citing 6-2-5-5 for a flat slab analysed as a frame. The
  earlier note in this file that called the two tables a conflict was wrong and
  is corrected here.
- **Clause ج of 6-2-5-2, p.6-23, is not applied.** When the column strip is taken
  as the drop panel's width, the moment it resists is increased in proportion to
  the increase in its width, and the middle strip's may be reduced, provided the
  two together do not fall below table 6-4's values. That is written for the
  frame method's distribution; the empirical path divides M by table 6-5's
  percentages and gives each strip the steel for its own width, which is what
  makes a wider column strip carry more. Recorded rather than applied because the
  clause's own numbers are table 6-4's.
- **Clause ب of 6-2-5-2, p.6-23, caps the negative moment at the column face and
  is not applied.** "لا يلزم اعتبار انحناء سالبة أكبر من تلك الموجودة والمجاورة
  لوجه العمود" - no negative moment larger than the one at the column face need
  be considered. The engine has no column-face moment to cap against until the
  frame method exists.
- **D in Eqs [6-18] and [6-19]: the page does not define it, and the engine reads
  it per direction.** p.6-24 (footer ٦-٢٤) defines L1, L2 and W under [6-18] and
  leaves D to the equation. The reading taken is the one the equation forces:
  L1 - 2D/3 subtracts a column dimension from a span in the same direction, so
  the X direction takes `columnXmm` and Y takes `columnYmm`. The static moment
  already did this; the [6-19] rows did not and used `columnXmm` in both, which
  is wrong for a rectangular column and is now fixed. This is the app's reading
  of an undefined symbol, not a printed definition, and a test pins the
  behaviour for a 400 x 800 column.
- **The 25 mm bar setout has no clause behind it.** `flatSlabSteelFor` passes
  `BarGrid.setout25`, whose 25 mm is the app's own convention in
  `input/tools/bar_spacing.dart`. No clause read so far names a setout grid for
  slab bars. Marked `unverified: transcribed` at the call site.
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

- **The equivalent frame of 6-2-5-4 is a second method and it is not implemented.**
  It is not a gap in this one: it is the path that `ψ` of [6-17] and table 6-4
  serve, it analyses the panel as a frame instead of dividing a static moment,
  and it needs the columns' stiffnesses, the column capitals and the pattern
  loading. The engine refuses it by name on every panel it refuses 6-2-5-5 on,
  and the two methods are not interchangeable: a panel outside the empirical
  method's conditions is not designed by this engine at all.
- **The rule this element taught, and it belongs in `code-map.md`:** a design
  method's applicability conditions are checked before the number, not after it.
  A method applied outside its conditions does not produce a number that is
  slightly off; it produces a number that is wrong and looks computed. So every
  condition is its own row with its own limit, the design refuses to compute
  when one fails, and the refusal names the condition rather than saying "one of
  the conditions does not hold".

- **A condition that failed and a condition that was never compared are two
  different answers.** A failed condition means the method was applied to a panel
  it does not cover, and a number from it would be wrong. A condition never
  compared means the project does not hold what the method needs, and there is no
  number at all. The refusal names which of the two it is, because "condition 2
  failed" sends a reader to look at a bay when the fault is a missing field - and
  a project saved before those fields existed is exactly that case.
- **The app's own demand is labelled as the app's.** Where the engine computes a
  force the engineer did not enter - the punching demand of an interior, edge or
  corner column from the panel's factored load - the row says so in words. A
  number the engineer typed is his and gets trusted; a number the app derived
  gets checked, and the only way a reader can tell them apart is if the row tells
  him. The same split is carried into the DXF.
- **A corner panel is a panel type, not an edge panel.** The model knew interior
  and two kinds of edge, so a corner panel would have been designed as an
  interior one: an interior column's punching perimeter is the largest of the
  three, so the check would have been the lightest one and would have passed a
  column carrying four times the demand. Table 6-3 prints no column for a corner
  panel, so it reads the exterior-without-an-edge-beam column, which is the
  strictest of the three, and the row says that is the reading taken.

- **The punching card is ready to move into the report.** The flat slab has no
  PDF sheet yet - the report was stopped by decision before the screen was built -
  so the punching check is drawn once, on the results tab, from the engine's own
  row by its key. When the sheet is built, that card moves to it unchanged: the
  number is the engine's and the screen only prints it, so there is nothing to
  re-derive and nothing to keep in step.

## A reference broken in the edition, not a table the app is missing

**Printed 6-9, the note above the alpha/beta table for a complete compression
flange:** «أما في حالة الأحمال الأكبر من 5 كيلو نيوتن/م² فتستخدم قيمة β, α
الموجودة بجدول (٣-٦)».

The numbers in this edition print mirrored - the index prints `١-١-٣-٦` for
6-3-1-1 - so جدول (٣-٦) is **table 6-3**, and table 6-3 is the flat slab's
minimum thickness table, printed **6-18 (PDF 209)**: thirty cells of Ln/32 to
Ln/24, with no alpha and no beta anywhere in it.

So the edition sends the reader to a table that does not carry what the sentence
asks for. **No alpha and beta are printed for a complete flange above 5 kN/m²**,
and that is a fact about the book, not about this app. `ribbed_slab.dart` refuses
the case and says which pages the two halves of the broken reference sit on.

The same pattern appears on p.4-70, which caps the steel stress at "the value in
table 4-11": table 4-11 is the exposure classification of p.4-68, not a stress
table. That one is carried as an open note in the crack result rather than as a
refusal, because the width can still be computed without the cap.

**Both are recorded so that a later reader does not spend a day looking for a
chapter-3 table that does not exist, and does not conclude that the app is short
of a table when the book is.**
