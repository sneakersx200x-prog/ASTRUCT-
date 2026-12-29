// Eng Stailo's own lines, in one dictionary, keyed by the English sentence.
//
// The app's dictionary is l10n.dart and this file does not replace it: a key
// this assistant shares with a screen goes through tr(), and only the lines
// that exist because Stailo exists are here. They are keyed by the English
// sentence, exactly as l10n.dart's are, so one key carries both languages and
// there is no second copy of a sentence to drift.
//
// Slots are {0}, {1} … and are filled with numbers the app computed. No line
// in this file carries a digit of its own: a sentence with a number typed into
// it is a sentence that keeps saying 140 after the slab became 160.
import '../l10n/l10n.dart';
import '../engine/input/text/language.dart';

const Map<String, String> _stailoAr = <String, String>{
  // The name is a proper noun and is the same in both languages; it lives in
  // stailo.dart as one constant and is never translated.
  'Stailo': 'Stailo',

  // The four kinds of answer, named on the chip the reader taps.
  'why this number': 'ليه الرقم ده',
  'what is missing': 'إيه الناقص',
  'what makes it pass': 'إيه اللي يعدّي',
  'I do not have that': 'مش عندي',

  // The why sheet.
  'the clause': 'البند',
  'the page': 'الصفحة',
  'the substitution': 'التعويض',
  'the verdict': 'الحكم',
  'the evidence': 'نوع التحقق',
  'the note': 'الملاحظة',
  'what it waits on': 'بيستنى إيه',
  'the element': 'العنصر',
  'this row states no comparison, so there is nothing to substitute':
      'الصف ده مش بيقارن حاجة، فمفيش تعويض',
  'this row compares {0} with {1}':
      'الصف بيقارن ⁦{0}⁩ بـ ⁦{1}⁩',
  'the clause prints no page in this copy':
      'البند مش مطبوع له صفحة في النسخة دي',
  'printed p.{0}': 'ص.\u2066{0}\u2069',
  'value {0} against a limit of {1}, which is {2} of the allowance':
      'القيمة ⁦{0}⁩ مقابل حد ⁦{1}⁩، يعني ⁦{2}⁩ من المسموح',
  'value {0} against a limit of {1}': 'القيمة ⁦{0}⁩ مقابل حد ⁦{1}⁩',
  'no value was computed, so the row holds no ratio':
      'مفيش قيمة اتحسبت، فالصف مفيش فيه نسبة',

  // The missing list.
  '{0} missing': 'الناقص: ⁦{0}⁩',
  'where: {0}': 'مكانه: ⁦{0}⁩',
  'it opens {0} checks': 'بيفتح ⁦{0}⁩ فحص',
  'it opens one check': 'بيفتح فحص واحد',
  'it holds the whole design: no element is designed until it is entered':
      'بيمسك التصميم كله: مفيش عنصر بيتصمم قبل ما يتدخل',
  'the engine computed nothing here and named no input':
      'المحرك محسبش حاجة هنا وما سمّاش المدخل اللي مستنيه',
  'the engine did not name the field: it says why in the row\'s own note':
      'المحرك ما سمّاش الحقل: بيقول السبب في ملاحظة الصف نفسه',
  'the design is waiting on rows the engine named no field for':
      'التصميم واقف على صفوف المحرك ما سمّاش لها حقل',
  'nothing is missing: every input the designs read is entered':
      'مفيش ناقص: كل مدخل التصاميم بتقراه متدخل',
  'the project sheet': 'شيت المشروع',
  'the model screen': 'شاشة الموديل',

  // What would make it pass.
  'changing {0} from {1} to {2}: the ratio goes from {3} to {4}':
      'لو ⁦{0}⁩ اتغير من ⁦{1}⁩ لـ ⁦{2}⁩: النسبة بتروح من ⁦{3}⁩ لـ ⁦{4}⁩',
  'and the row passes at {0}': 'والصف بيعدّي عند ⁦{0}⁩',
  'and the row is still over the limit at {0}': 'والصف لسه فوق الحد عند ⁦{0}⁩',
  'I cannot compute this: none of the values this app can vary moves this row, so I have no number to give':
      'مش قادر أحسب ده: مفيش قيمة من اللي التطبيق يقدر يغيرها بتغيّر الصف ده، فمفيش رقم أديهولك',
  'the values I tried, and the ratio each one gave': 'القيم اللي جربتها، والنسبة اللي طلعت من كل واحدة',
  'I can only measure a row that was computed: this one holds no ratio to move':
      'أنا بقيس صف اتحسب بس: الصف ده مفيش فيه نسبة تتحرك',

  // Routing and the one clarifying question.
  'I did not understand the question. I answer four things, and here is one of each:'
      : 'السؤال مش واضح. أنا بجاوب أربع حاجات، وده مثال لكل واحدة:',
  'I do not have that. What I can answer is on the list below.':
      'مش عندي ده. اللي أقدر أجاوبه موجود في القايمة تحت.',
  'ask about a row': 'اسأل عن صف',
  'ask what is missing': 'اسأل إيه الناقص',
  'ask what makes a row pass': 'اسأل إيه اللي يعدّي',
  'the question': 'السؤال',
  'Stailo answers from the app\'s own numbers': 'ستايلو بيجاوب من أرقام التطبيق نفسه',
  'type a question': 'اكتب سؤال',
  'send': 'ابعت',
  'no project is open, so I have no numbers to answer from':
      'مفيش مشروع مفتوح، فمفيش أرقام أجاوب منها',
  'the design has not run yet, so there is no row to explain':
      'التصميم لسه ما اشتغلش، فمفيش صف أفسره',
  'open the sheet': 'افتح الورقة',
  'the check': 'الفحص',
};

/// Stailo's line in the reader's language.
///
/// A key this file does not carry goes to the app's own dictionary rather than
/// printing English in an Arabic card: the assistant has no private words.
String sTr(String en) => currentLanguage == 'ar'
    ? (_stailoAr[en] ?? tr(en))
    : en;

/// The same line with its slots filled, in the reader's language.
///
/// The arguments are the app's own numbers and names, never a sentence: a
/// number and the field it belongs to are what the reply is made of.
String sTrf(String en, List<String> args) {
  String out = sTr(en);
  for (int i = 0; i < args.length; i++) {
    out = out.replaceAll('{$i}', args[i]);
  }
  return out;
}
