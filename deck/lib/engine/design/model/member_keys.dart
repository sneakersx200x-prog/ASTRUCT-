/// The name a structural member carries everywhere: on the plan, in the 3D
/// view, in the design the engine stores, and in the report that prints it.
///
/// One function per member, because the names have already drifted once: the
/// beam key's two halves were swapped in the plan's hit-test and a beam opened
/// the card of a span that did not exist. A key built in five places is five
/// chances to swap them again.
///
/// The shape, in the words the plan uses:
///   column  `col:<x line>,<y line>`
///   beam    `beam:<axis>:<line>,<span>` - the axis is the line the beam SITS
///           on, so `beam:x:2,1` is the beam along the x axis on y line 2
///           (drawn at x line 2), in its second span.
library;

/// A column, by its crossing.
String columnKeyOf(int i, int j) => 'col:$i,$j';

/// A beam: the axis of the line it sits on, that line's index, and the span
/// index along it.
String beamKeyOf(String axis, int line, int span) => 'beam:$axis:$line,$span';
