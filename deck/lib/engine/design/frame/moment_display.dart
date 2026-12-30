/// The one sign convention for a moment shown to a reader.
///
/// The solver reports a member's end moments in its own local axes, and at the
/// two ends of one member they are equal and opposite: a member that carries no
/// load between its ends has one moment, written twice with two signs. Two
/// numbers with two signs and no convention read as a mistake - a symmetric
/// frame under a symmetric load showed `+30` at one base and `-30` at the other
/// and a reader cannot tell mirror symmetry from an error.
///
/// So the drawing, the table and the report all show a moment through this
/// function, and the convention lives here and nowhere else:
///
///   **Sagging is positive. Hogging is negative.**
///
/// That is the convention the design works in, and the one an engineer expects:
/// a simply supported beam's midspan moment is positive and its support moment
/// is zero; a cantilever's support moment is negative.
///
/// The derivation, with a case that settles the sign. A beam fixed at both
/// ends under a uniform load carries `wL^2/12` hogging at BOTH ends - two
/// numbers, one sense. The frame solver reports that beam as `M_i = -30` and
/// `M_j = +30` for `wL^2/12 = 30` (measured, `w = 10`, `L = 6`): equal and
/// opposite, in the member's own axes. So the j end's reported sense is the
/// opposite of the sense shown, and the i end's is the sense shown:
///
///   display_i = +M_i,    display_j = -M_j
///
/// A member whose own axis runs the other way - the right-hand column of a
/// portal, drawn from its top down to its base - carries its ends swapped, and
/// this function is called with the end the member actually has there. That is
/// why the end travels as an argument and is never inferred from the node's
/// position on the drawing.
library;

/// The moment to show a reader, from the member's own end moment.
///
/// [localM] is the solver's moment at the member's end; [atJ] says which end of
/// the member that is - true for the j node, false for the i node. The result
/// is positive for sagging and negative for hogging.
double displayMoment(double localM, {required bool atJ}) => atJ ? -localM : localM;
