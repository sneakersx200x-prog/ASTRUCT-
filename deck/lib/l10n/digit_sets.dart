/// The digit sets an Arabic keyboard can produce.
///
/// They live outside `lib/engine` because they are two lines of another script,
/// and the engine carries a ceiling on how much of it is not English: a table of
/// glyphs is not engine logic, and raising that ceiling for it is not a trade
/// worth making. `number_input.dart` reads them from here.
library;

/// The Arabic-Indic set, not the ASCII one.
const String arabicIndicDigits = '٠١٢٣٤٥٦٧٨٩';

/// The extended Arabic-Indic set a Persian keyboard produces.
const String extendedIndicDigits = '۰۱۲۳۴۵۶۷۸۹';
