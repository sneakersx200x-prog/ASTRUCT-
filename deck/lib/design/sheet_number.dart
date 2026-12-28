/// One number on a sheet, before it is a widget.
///
/// The number and its text are not the same thing, and keeping them apart is
/// the point of this class. A quantity is a `double` that may be absent; the
/// words and digits that print it are made in one place, here, so two screens
/// cannot show the same number two ways.
///
/// `null` is not zero. Zero is a value an engineer entered and the design must
/// use; absent is a value nothing computed. A sheet that prints `0` where it
/// should print 'not computed' tells the reader the design gave a zero, and a
/// sheet that prints 'not computed' where the number is zero hides an answer.
/// The type carries the difference so a caller cannot lose it by writing '0'.
class SheetNumber {
  /// A number that exists. [unit] is the latin symbol ('mm', 'kN'); the sheet
  /// translates it through the unit map when it draws, never before.
  const SheetNumber(this.value, {this.unit = '', this.decimals = 1})
      : assert(decimals >= 0 && decimals <= 4);

  /// A number nothing computed. There is no zero here to print, and no unit:
  /// 'not computed kN' would read as an answer in kilonewtons.
  const SheetNumber.missing({this.decimals = 1})
      : value = null,
        unit = '';

  final double? value;
  final String unit;
  final int decimals;

  bool get isMissing => value == null;

  /// The number as the sheet prints it: latin digits, `decimals` places, and no
  /// trailing zeros past the last significant one, so `12.500` prints `12.5`
  /// and `12.000` prints `12`. A rounded-to-zero negative prints `0`, not `-0`.
  String get text {
    final double? v = value;
    if (v == null) return missingText;
    if (v.isNaN || v.isInfinite) return missingText;
    String s = v.toStringAsFixed(decimals);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      s = s.replaceFirst(RegExp(r'\.$'), '');
    }
    // A negative that rounds to zero keeps its sign: '-0' says the value is
    // below what these decimals can show, and '0' would say the design gave a
    // zero. The sign is information the reader needs, not noise to trim.
    return s;
  }

  /// What a sheet prints where a number is absent. The widget turns this into
  /// the reader's words; the value type only names it.
  static const String missingText = '\u2014';

  @override
  bool operator ==(Object other) =>
      other is SheetNumber &&
      other.value == value &&
      other.unit == unit &&
      other.decimals == decimals;

  @override
  int get hashCode => Object.hash(value, unit, decimals);

  @override
  String toString() => isMissing ? 'SheetNumber.missing()' : 'SheetNumber($text $unit)';
}
