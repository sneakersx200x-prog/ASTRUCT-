// One shape for every number the tools tab prints.
//
// The reference card and the member the reader enters both print the kernel's
// numbers, and two formatters would drift: the same quantity would come out
// `37.5` on one card and `37.50` on the other, and a reader comparing the two
// would read the difference as a disagreement between two solves.
//
// Four significant digits and no trailing zeros: `37.5`, `-45`, `25.31`,
// `3.471`. A fixed four decimals printed `-0.0023` for 0.002335 - the digits
// that carry the answer were rounded away - and `6.0000` for a span that is
// exactly six.
String kernelNumber(double v) {
  if (v.isNaN || v.isInfinite) return '—';
  final double a = v.abs();
  if (a == 0) return '0';
  String s;
  if (a >= 100000) {
    s = v.toStringAsExponential(3);
  } else if (a >= 1000) {
    s = v.toStringAsFixed(0);
  } else {
    s = v.toStringAsPrecision(4);
  }
  if (s.contains('e')) return s;
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '');
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  }
  return s;
}
