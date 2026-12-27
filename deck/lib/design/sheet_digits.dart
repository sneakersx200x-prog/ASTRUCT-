// Every digit that reaches a printed sheet is Latin, in Arabic as in English.
//
// The user's rule, and it has a mechanical reason behind it: a sheet's text
// path isolates Latin runs so the Arabic face lays them out in the right order,
// and an Arabic-Indic digit inside an Arabic run breaks that isolation. On the
// shop-drawing set the conversion that was supposed to fix the digits wrote the
// two characters "$i" instead of a digit - an escaped interpolation from an
// unfinished edit - and every Arabic-Indic digit on every plate was destroyed.
// The guard that forbade Arabic-Indic digits passed, because by the time the
// text reached the sheet there were no digits left to find.
//
// So: one conversion, applied at the point text leaves for a sheet, and a guard
// on the output rather than on this function.

const String kArabicIndicDigits = '٠١٢٣٤٥٦٧٨٩';
const String kExtendedArabicIndicDigits = '۰۱۲۳۴۵۶۷۸۹';

/// The text with every Arabic-Indic digit replaced by its Latin counterpart,
/// the Arabic decimal separator by '.', and the Arabic thousands separator
/// dropped.
String latinDigits(String s) {
  var out = s;
  for (var i = 0; i < kArabicIndicDigits.length; i++) {
    out = out.replaceAll(kArabicIndicDigits[i], '$i');
  }
  for (var i = 0; i < kExtendedArabicIndicDigits.length; i++) {
    out = out.replaceAll(kExtendedArabicIndicDigits[i], '$i');
  }
  return out.replaceAll('٫', '.').replaceAll('٬', '').replaceAll('−', '-');
}

/// True when the text still carries a digit a sheet must not print, or the
/// placeholder the broken conversion used to leave behind.
bool hasUnprintableDigit(String s) {
  for (final d in kArabicIndicDigits.split('')) {
    if (s.contains(d)) return true;
  }
  for (final d in kExtendedArabicIndicDigits.split('')) {
    if (s.contains(d)) return true;
  }
  return s.contains(r'$i');
}
