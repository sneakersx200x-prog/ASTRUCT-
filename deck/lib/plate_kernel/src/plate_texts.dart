/// The words a plate prints, in the sheet's own language.
///
/// The generators wrote their labels in English literals, so a set printed for
/// an Arabic project carried an Arabic title block over an English drawing:
/// measured on the cover, 21 Arabic strings against 37 Latin ones. This is the
/// one place those words live, and a generator reads them here instead of
/// typing them.
///
/// The key is the English sentence the sheet used to print, not a number: a
/// reader who sees a wrong line on a sheet searches the code for the word he
/// saw, not for `k_017`.
///
/// Values are not translated and never will be: a diameter, a spacing, a mark
/// and a level (`Ø12`, `@200`, `X1`, `±0.000`) mean the same thing in both
/// languages, and a translated mark is a mark the fabricator cannot match
/// against the schedule. The Arabic entries keep their placeholders in the same
/// order as the English.
library;

import 'paper.dart' show PlateLanguage;

/// The Arabic of one label, or the English when there is none.
String plateText(String en, PlateLanguage language) =>
    language == PlateLanguage.arabic ? (_plateTextAr[en] ?? en) : en;

/// The label with its slots filled, in the sheet's own language.
///
/// The slots are filled after the lookup, so the numbers a caller passes in are
/// the design's own and never part of a translated sentence.
String plateTextf(String en, PlateLanguage language, List<String> args) {
  var s = plateText(en, language);
  for (var i = 0; i < args.length; i++) {
    s = s.replaceFirst('{}', args[i]);
  }
  return s;
}

/// Every label the generators print, and its Arabic.
///
/// Twenty-nine, which is the number of *different* lines the seventeen
/// generators print - thirty-three occurrences, because `COVER`, `THICKNESS`
/// and `LINKS` appear in more than one generator.
const Map<String, String> _plateTextAr = <String, String>{
  'BAR': 'السيخ',
  'MARK': 'الماركة',
  'SHAPE': 'الشكل',
  'SPACING': 'المسافات',
  'ELEMENT': 'العنصر',
  'BENDS': 'الانحناءات',
  'CUT LEN': 'طول القص',
  'MASS kg': 'الوزن كجم',
  'No.': 'م',
  'STIRRUP': 'الكانة',
  'TIES': 'الروابط',
  'TOP MID': 'أعلى الوسط',
  'FLOOR LEVEL': 'منسوب الأرضية',
  'OVER LIMIT': 'تجاوز الحد',
  'SLAB BELOW - SCHEMATIC': 'البلاطة أسفل - تخطيطي',
  'COVER {}': 'الغطا {}',
  'THICKNESS {}   COVER {}': 'السماكة {}   الغطا {}',
  'FIRST BAR {} FROM FACE': 'أول سيخ على {} من الوش',
  'LAP {} - SPLICE ZONE': 'وصلة {} - منطقة التراكب',
  'LINKS AT {} VERTICAL': 'الكانات على {} رأسياً',
  'WAIST {}': 'الخصر {}',
  'top {} mm mesh': 'شبكة علوية {} مم',
  'AXIS {}': 'محور {}',
  '{}{} FLOOR LEVEL': '{}{} منسوب الأرضية',
  '{} φ{} bottom each way': '{} Ø{} سفلي في الاتجاهين',
  '2Ø{}/EDGE{}': '2Ø{}/طرف{}',
  'BAR SCHEDULE - STAIR {}': 'جدول تسليح - سلم {}',
  'STAIR {} - NOT DRAWN': 'سلم {} - غير مرسوم',
  'PAD MARK = COLUMN-GROUP: THE GROUP IS THE PAD TYPE, SEE THE FOOTING SCHEDULE':
      'ماركة القاعدة = مجموعة العمود: المجموعة هي نوع القاعدة، راجع جدول القواعد',
};
