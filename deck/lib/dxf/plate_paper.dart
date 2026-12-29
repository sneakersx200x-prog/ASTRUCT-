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
        'paper this stack can plot'),
  };
}
