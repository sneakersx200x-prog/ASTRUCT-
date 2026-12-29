/// The product's own name and his credit line, as they print on paper.
///
/// One place, because a sheet that restates a credit line drifts from the one
/// on the screen beside it. The Arabic line is his, character for character
/// from his workbook; the Latin line is the same statement in Latin and is not
/// translated.
const String kAppName = 'ASTRUCT';
const String kAppTagline = 'Integrated RC Design & Quantity Takeoff';

class Ownership {
  const Ownership._();

  /// His line, split at the code. The code is a number and the sentence is
  /// Arabic: shaped together, the shaper put the number's digits in reverse
  /// ("52022085: كود"). The sentence is shaped and the number is printed after
  /// it, in its own direction.
  static const String copyrightArText =
      'جميع الحقوق محفوظة © م. عبدالرحمن ممدوح خلف — كود:';

  static const String copyrightArCode = '52022085';

  static const String copyrightAr =
      '$copyrightArText $copyrightArCode';

  static const String productLine = '$kAppName · RC Design Suite';

  /// The Latin line as it is written. A sheet that sets it inside a Latin
  /// style needs the Latin words, not the reader's language: routed through the
  /// Arabic dictionary it printed a second, backwards credit line.
  static const String developedByEnLatin =
      'All Rights Reserved © Eng. Abdelrahman Mamdouh Khalaf — ID: 52022085';

  static String get developedByEn => developedByEnLatin;

  /// The name on its own, as the sidebar prints it beside the mark. The credit
  /// line above carries the name inside a sentence; the sidebar needs the name
  /// by itself, and a name is not a UI word, so it is not a dictionary key.
  static const String nameAr = 'م. عبدالرحمن ممدوح';
  // sheet: deliberately English - a name is the name, in the script he signs it.
  static const String nameEn = 'Eng. Abdelrahman M.';

  /// The mark beside the name. A monogram is a drawing of the name and not a
  /// sentence, and a translated mark is a different mark.
  static const String monogramAr = 'ع';
  static const String monogramEn = 'AM';
}
