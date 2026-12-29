import '../plate_kernel/plate_kernel.dart' show PlateRegister;

/// The paper a sheet is printed on, read from the register and from nowhere
/// else.
///
/// Every shop drawing in this folder used to carry its own `420 x 297` - a
/// number written into the writer. The set then held one A1 and four A3 sheets,
/// which is not a set: a plate is printed with the others and filed with them,
/// and the register already states what each sheet's paper is. A second answer
/// in the writer is a second source of truth, and the first sheet resized
/// without the register is a set that no longer matches its own index.
///
/// A sheet the register does not carry is a refusal and not a default: a paper
/// this stack invents is a plate filed under a size the set never measured.
({double widthMm, double heightMm}) paperForSheet(String number) {
  final entry = PlateRegister.byNumber(number);
  if (entry == null) {
    throw StateError('the set has no sheet $number, so it states no paper for '
        // sheet: deliberately English - a StateError thrown at a programmer when the register names a sheet it does not hold; no reader ever sees it on a sheet
        'it: a plate is filed under the size the register measured');
  }
  final code = entry.measuredPaper.trim().toUpperCase();
  return switch (code) {
    'A0' => (widthMm: 1189.0, heightMm: 841.0),
    'A1' => (widthMm: 841.0, heightMm: 594.0),
    'A2' => (widthMm: 594.0, heightMm: 420.0),
    'A3' => (widthMm: 420.0, heightMm: 297.0),
    'A4' => (widthMm: 297.0, heightMm: 210.0),
    _ => throw StateError('$number is registered on "$code", which is not a '
        // sheet: deliberately English - a StateError for a paper code the register holds and this stack cannot plot; a programmer error, never a printed label
        'paper this stack can plot'),
  };
}

/// The scales a plate is plotted at. A drawing at a ratio nobody's rule book
/// names is a drawing a site cannot measure off, so the ladder is fixed here
/// and a plate is printed at one of these or not at all.
const List<double> standardScales = <double>[10, 20, 25, 50, 100];

/// The largest standard scale at which a drawing of [contentWidthMm] by
/// [contentHeightMm] fills a sheet, as the denominator: 20 for 1:20.
///
/// The sheet's drawing area is the paper less a margin and the strip the title
/// block and the notes take. Both are stated here, once, rather than at each
/// writer: a second copy of "how much of the paper is drawing" is how one plate
/// ends up plotted into a corner.
///
/// Null when even the smallest standard scale does not fit. A plate that does
/// not fit is refused by name - a drawing printed at 1:137 to make it fit is a
/// drawing nobody can measure.
double? standardScaleFor({
  required double contentWidthMm,
  required double contentHeightMm,
  required double paperWidthMm,
  required double paperHeightMm,
  double marginMm = 10,
  double titleStripMm = 40,
}) {
  if (contentWidthMm <= 0 || contentHeightMm <= 0) return null;
  final areaW = paperWidthMm - marginMm * 2;
  final areaH = paperHeightMm - marginMm * 2 - titleStripMm;
  if (areaW <= 0 || areaH <= 0) return null;
  for (final d in standardScales) {
    if (contentWidthMm / d <= areaW && contentHeightMm / d <= areaH) return d;
  }
  return null;
}
