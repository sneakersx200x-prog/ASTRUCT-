/// The two numbers a check compares, and the relation between them.
///
/// The order and the sign are one decision, so they are made in one place. A
/// row that flipped its two cells and a template that printed a fixed "≤" were
/// two places for one fact: the pair came out backwards on some rows and the
/// sign stayed the same on all of them, which printed "7.1 ≤ 6.0" under the
/// word فشل.
///
/// [atMost] is what decides both. A ceiling row carries the number it must not
/// exceed in `limit` and the number it has in `value`; every other row carries
/// what is required in `limit` and what is available in `value`. Either way the
/// pair is printed as required first, and the relation is the comparison of the
/// two, so a row that fails prints the sign that fails with it.
class CheckPair {
  const CheckPair({
    required this.required,
    required this.available,
    required this.atMost,
  });

  /// Builds the pair from a check's two cells, or null when either is missing.
  static CheckPair? of({
    required double? value,
    required double? limit,
    required bool atMost,
  }) {
    if (value == null || limit == null) return null;
    return CheckPair(
      required: atMost ? value : limit,
      available: atMost ? limit : value,
      atMost: atMost,
    );
  }

  /// What the row asks for.
  final double? required;

  /// What is there.
  final double? available;

  final bool atMost;

  bool get holds =>
      required != null && available != null && required! <= available! + 1e-9;

  /// The sign that is true of the two numbers.
  String get relation => holds ? '\u2264' : '>';

  /// The cell's text: required, the relation, available, the unit.
  String cell(String unit, {int decimals = 1}) => required == null ||
          available == null
      ? ''
      : '${required!.toStringAsFixed(decimals)} $relation '
            '${available!.toStringAsFixed(decimals)}${unit.isEmpty ? '' : ' $unit'}';
}
