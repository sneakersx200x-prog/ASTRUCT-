/// A number as a sheet prints it.
///
/// The engineer reads a number in Latin digits whatever the sentence around it
/// is: an Arabic-Indic form on a workshop sheet is read as a different number,
/// and its shape changes from one face to the next. Digits are Latin the way
/// mm, m, kN and MPa are, so the conversion here is deliberately a no-op for
/// the digits themselves - it keeps the decimal mark and everything else, and
/// it exists so that a call site says what it is doing instead of doing nothing
/// silently.
String docNumber(String lang, String latin) {
  // Every digit stays as it was given. The function is the place a sheet's
  // number is written, so a change of mind about Arabic-Indic digits has one
  // home rather than forty call sites.
  final StringBuffer out = StringBuffer();
  for (final String ch in latin.split('')) {
    if (ch == '\u066B') { // the Arabic decimal separator
      out.write('.'); // the Arabic decimal separator, printed as a point
      continue;
    }
    out.write(ch);
  }
  return out.toString();
}
