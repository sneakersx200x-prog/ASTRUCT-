// The question goes to the nearest of four answers, by words - not by a model.
//
// This app is offline and its numbers are the only thing it knows, so the
// router is a keyword table and a match against the rows the design already
// made. It never guesses: a question it cannot place gets one clarifying
// question with three examples taken from this project's own rows, and a
// question it places but cannot answer says so and stops.
//
// The words are the reader's own, Arabic and English, and they are here rather
// than in the dictionary because they are keys, not sentences: a word the
// router matches on is never printed.
import '../engine/design/model/building_model.dart';
import '../engine/input/project/project.dart';
import '../engine/results/check.dart';
import '../engine/results/checks_for_model.dart';
import '../engine/results/project_reading.dart';
import '../l10n/l10n.dart';
import 'stailo.dart';
import 'stailo_strings.dart';

/// What Stailo can see: the open project, its model, and every check the
/// designs produced.
class StailoWorld {
  const StailoWorld({
    required this.project,
    required this.model,
    required this.modelGaps,
    required this.rows,
  });

  final Project? project;
  final BuildingModel? model;

  /// The model's gaps, as [AppState.modelGaps] names them.
  final List<String> modelGaps;

  /// Every check the reading made, in the engine's order.
  final List<ElementCheck> rows;

  /// Reads the world from a project and its model. The design is what this
  /// costs, so a screen calls this once per change of the project's values.
  factory StailoWorld.read({
    required Project? project,
    required BuildingModel? model,
    required List<String> modelGaps,
  }) {
    if (project == null || model == null) {
      return StailoWorld(
        project: project,
        model: model,
        modelGaps: modelGaps,
        rows: const <ElementCheck>[],
      );
    }
    final ProjectReading reading = ProjectReading.read(
      project: project,
      model: model,
    );
    return StailoWorld(
      project: project,
      model: model,
      modelGaps: modelGaps,
      rows: checksForModel(reading),
    );
  }

  bool get hasDesign => rows.isNotEmpty;

  /// The rows that failed, in the engine's order.
  List<ElementCheck> get failures => rows
      .where((ElementCheck r) => r.check.verdict == CheckVerdict.fail)
      .toList();

  /// The rows that could not be computed and say what they wait for.
  List<ElementCheck> get waiting => rows
      .where((ElementCheck r) =>
          r.check.verdict == CheckVerdict.notComputed && r.check.hasFillIn)
      .toList();
}

/// One answer, in the shape the chat draws it.
sealed class StailoReply {
  const StailoReply();

  StailoAnswer get kind;

  /// The line at the top of the bubble. A dictionary key with this project's
  /// numbers in its slots, or empty where the bubble carries no headline.
  String get headline;
}

/// The sheet behind one row.
class WhyReply extends StailoReply {
  const WhyReply(this.sheet);

  final WhyNumberSheet sheet;

  @override
  StailoAnswer get kind => StailoAnswer.why;

  @override
  String get headline => '${sheet.element} · ${sheet.lines.first.value}';
}

/// What the design is waiting for.
class MissingReply extends StailoReply {
  const MissingReply(this.items);

  final List<MissingItem> items;

  @override
  StailoAnswer get kind => StailoAnswer.missing;

  @override
  String get headline {
    if (items.isEmpty) {
      return sTr('nothing is missing: every input the designs read is entered');
    }
    // A row the engine named no field for is not a field to count: a reply that
    // says "one missing" over a row nobody can enter sends the reader looking
    // for a box that is not there. The list is still shown; the headline says
    // which kind of waiting it is.
    final int named = items.where((MissingItem i) => i.named).length;
    if (named == 0) {
      return sTr('the design is waiting on rows the engine named no field for');
    }
    return sTrf('{0} missing', <String>['$named']);
  }
}

/// What the probe measured.
class WhatIfReply extends StailoReply {
  const WhatIfReply(this.target, this.answer);

  final ElementCheck target;
  final WhatIfAnswer answer;

  @override
  StailoAnswer get kind => StailoAnswer.whatIf;

  @override
  String get headline => target.elementLabel(trf);
}

/// The question is outside what the app holds.
class NoDataReply extends StailoReply {
  const NoDataReply();

  @override
  StailoAnswer get kind => StailoAnswer.noData;

  @override
  String get headline => sTr('I do not have that. What I can answer is on the list below.');
}

/// The question did not land on one of the four, so Stailo asks once.
class ClarifyReply extends StailoReply {
  const ClarifyReply(this.examples);

  /// Three questions built from this project's own rows, so the examples are
  /// questions the app can actually answer.
  final List<String> examples;

  @override
  StailoAnswer get kind => StailoAnswer.clarify;

  @override
  String get headline =>
      sTr('I did not understand the question. I answer four things, and here is one of each:');
}

/// The words that place a question, Arabic and English.
///
/// Matched on the whole word where the word is short, and as a substring where
/// the Arabic prefix makes a whole-word match impossible - «والناقص» is
/// «الناقص» with a letter in front of it, and a router that misses it asks a
/// clarifying question about a question it could answer.
const List<String> _whyWords = <String>[
  // English.
  'why', 'where from', 'where did', 'comes from', 'source', 'clause', 'page',
  'reference', 'based on', 'on what basis', 'derivation', 'prove', 'show the',
  'are you sure', 'sure about', 'certain',
  // Arabic, the way an engineer writes it: «ليه الرقم ده» is the question this
  // whole feature exists for, and «الرقم ده جالي منين» is the same question in
  // the words he used next.
  'ليه', 'ليـه', 'لماذا', 'ازاي', 'إزاي', 'منين', 'جالي منين', 'جا منين',
  'مصدر', 'مصدره', 'مصدرها', 'مرجع', 'مرجعه', 'بند', 'البند', 'بنده',
  'صفحة', 'الصفحه', 'صفحته', 'صفحتها', 'حوالة', 'حوّلة',
  'على أساس', 'على اي اساس', 'أساسه', 'اساسه', 'مبني على', 'مبنية على',
  'بيتحسب', 'بيتحسب ازاي', 'بيتحسب إزاي', 'حسبتها', 'حسبته', 'اتحسبت ازاي',
  'دليل', 'إثبات', 'اثبات', 'برهان', 'متأكد', 'متاكد', 'انت متأكد', 'انت متاكد',
  'فين مكتوب', 'مكتوب فين', 'جبتها منين', 'جبت منين',
];
const List<String> _missingWords = <String>[
  // English.
  'missing', 'need', 'needs', 'required', 'requirement', 'gap', 'not computed',
  'waiting', 'wait for', 'what is left', "what's left", 'incomplete',
  'what do i enter', 'what should i enter',
  // Arabic. «إيه الناقص» is the short form; «ناقصني إيه» and «مستني إيه» are the
  // two ways it gets asked next.
  'ناقص', 'الناقص', 'ناقصة', 'ناقصه', 'ناقصين', 'نقص', 'ناقصني',
  'مطلوب', 'المطلوب', 'مطلوبه', 'مطلوبة', 'محتاج', 'محتاجة', 'محتاجين',
  'فاضل', 'الفاضل', 'فاضل ايه', 'فاضل إيه', 'مستني', 'مستنية', 'بيستنى', 'بيستناه',
  'عايز ايه', 'عايز إيه', 'مش محسوب', 'مش محسوبة', 'لسه مش محسوب',
  'مكمل', 'مكملة', 'ينقص', 'ينقصه', 'أدخل ايه', 'ادخل ايه', 'أدخل إيه',
  'إيه اللي ناقص', 'ايه اللي ناقص', 'إيه اللي مطلوب', 'ايه اللي مطلوب',
];
const List<String> _whatIfWords = <String>[
  // English.
  'pass', 'make it pass', 'improve', 'change', 'increase', 'reduce', 'decrease',
  'fix', 'adjust', 'what if', 'how do i make', 'what would make',
  // Arabic. The engineer's question is «لو غيرت كذا يعدّي؟» and its cousins -
  // «أزوّد إيه»، «أقلّل إيه»، «أخليه يعدّي إزاي» - and every one of them is a
  // request for a number the probe has to measure.
  'يعدي', 'تعدي', 'يعدّي', 'تعدّي', 'تعديه', 'يعديه', 'مرق', 'يمرق',
  'ينجح', 'تنجح', 'نجح', 'ينفع', 'تنفع',
  'أحسن', 'احسن', 'أحسنها', 'احسنها', 'أظبط', 'اظبط', 'ظبط', 'يتظبط',
  'أغير', 'اغير', 'تغير', 'نغير', 'أغيّر', 'اغيّر',
  'أزود', 'ازود', 'زود', 'أزيد', 'ازيد', 'أرفع', 'ارفع', 'أكبّر', 'اكبر',
  'أقلل', 'اقلل', 'قلل', 'أصغر', 'اصغر', 'أقل', 'اقل',
  'أصلح', 'اصلح', 'أعالج', 'اعالج',
  'لو عملت ايه', 'لو عملت إيه', 'لو غيرت', 'لو زودت', 'لو قللت', 'لو كبرت',
  'إيه اللي يخليه', 'ايه اللي يخليه', 'إيه اللي يعديه', 'ايه اللي يعديه',
  'يبقى كام', 'يبقا كام', 'كام يبقى', 'كام يبقا',
];

/// True for a letter of either alphabet, which is what makes a match a word.
final RegExp _letter = RegExp(r'[A-Za-z\u0621-\u064A]');

/// Whether [question] carries one of [words].
///
/// A word of five letters or more is matched anywhere in the sentence. A
/// shorter one has to start a word: «عليه» carries «ليه» and is not a question
/// about where a number came from, and a router that fires on it sends a man to
/// a sheet he did not ask for. The prefixed forms an engineer actually writes -
/// «أزود», «أقلل», «إزاي» - are listed as their own patterns instead.
bool _says(String question, List<String> words) {
  for (final String w in words) {
    if (w.isEmpty) continue;
    int at = question.indexOf(w);
    while (at >= 0) {
      final bool startsWord =
          at == 0 || !_letter.hasMatch(question.substring(at - 1, at));
      if (w.length >= 5 || startsWord) return true;
      at = question.indexOf(w, at + 1);
    }
  }
  return false;
}

/// The row the question is about, or null when it names none.
///
/// A row is placed by its element's own code (`C1-G1`), by its element's name,
/// or by the words of the check's name. The best score wins and a tie is a tie:
/// two rows scoring the same is a question the app cannot place, and it asks
/// rather than picking.
ElementCheck? _rowNamed(String question, List<ElementCheck> rows) {
  ElementCheck? best;
  int bestScore = 0;
  bool tied = false;
  for (final ElementCheck row in rows) {
    int score = 0;
    final String code = row.elementId.toLowerCase();
    if (code.isNotEmpty && question.contains(code)) score += 4;
    final String element = row.elementName.toLowerCase();
    for (final String word in element.split(RegExp(r'[\s-]+'))) {
      if (word.length > 2 && question.contains(word)) score += 2;
    }
    final String name = row.check.name().toLowerCase();
    for (final String word in name.split(RegExp(r'[\s\-/]+'))) {
      if (word.length > 2 && question.contains(word)) score += 3;
    }
    if (row.check.id.isNotEmpty && question.contains(row.check.id.toLowerCase())) {
      score += 4;
    }
    if (score > bestScore) {
      bestScore = score;
      best = row;
      tied = false;
    } else if (score == bestScore && score > 0) {
      tied = true;
    }
  }
  return tied ? null : best;
}

/// The field's name, from the same list the verification page prints.
String stailoFieldName(String key) => tr(switch (key) {
  'floors' => 'the number of storeys',
  'storeyHeights' => 'the storey heights',
  'columnSideM' => 'the column side',
  'beamWidthM' => 'the beam width',
  'slabThicknessM' => 'the slab thickness',
  'xSpans' => 'the spans in X',
  'ySpans' => 'the spans in Y',
  'project' => 'a project',
  _ => key,
});

/// The screen a model gap is entered on.
///
/// The grid and the heights live on the project sheet, and the member sizes on
/// the model screen - the two screens the empty verification page already sends
/// the reader to, so this cannot disagree with it.
String stailoGapScreen(String key) => switch (key) {
  'xSpans' || 'ySpans' || 'floors' || 'storeyHeights' => sTr('the project sheet'),
  _ => sTr('the model screen'),
};

/// The three examples a clarifying question carries, built from this project.
List<String> stailoExamples(StailoWorld world) {
  final List<String> out = <String>[];
  if (world.rows.isNotEmpty) {
    final ElementCheck first = world.rows.first;
    out.add('${sTr('why this number')}: ${first.elementLabel(trf)} · ${first.check.name()}');
  }
  if (world.waiting.isNotEmpty) {
    out.add('${sTr('what is missing')}: ${world.waiting.first.check.fillIn()}');
  } else if (world.modelGaps.isNotEmpty) {
    out.add('${sTr('what is missing')}: ${stailoFieldName(world.modelGaps.first)}');
  }
  if (world.failures.isNotEmpty) {
    final ElementCheck f = world.failures.first;
    out.add('${sTr('what makes it pass')}: ${f.elementLabel(trf)} · ${f.check.name()}');
  }
  return out;
}

/// Which of the four a question is routed to, before anything is read.
///
/// Public so the routing itself can be tested on the words an engineer writes,
/// with no project and no design behind it: a table of questions and the answer
/// each one should reach is the whole router's proof.
StailoAnswer stailoRoute(String raw) {
  final String q = raw.toLowerCase().trim();
  if (q.isEmpty) return StailoAnswer.clarify;
  // "what do I change" beats the other two: a question that says it is asking
  // for a change is a what-if even when it also names what is missing.
  if (_says(q, _whatIfWords)) return StailoAnswer.whatIf;
  if (_says(q, _missingWords)) return StailoAnswer.missing;
  if (_says(q, _whyWords)) return StailoAnswer.why;
  return StailoAnswer.clarify;
}

/// The one entry point: a question in, the nearest answer out.
StailoReply stailoAnswer(String raw, StailoWorld world) {
  final String q = raw.toLowerCase().trim();
  if (q.isEmpty) return ClarifyReply(stailoExamples(world));
  if (world.project == null) {
    return const NoDataReply();
  }
  final StailoAnswer routed = stailoRoute(q);
  final bool why = routed == StailoAnswer.why;
  final bool missing = routed == StailoAnswer.missing;
  final bool whatIf = routed == StailoAnswer.whatIf;
  // "what is missing" and "what makes it pass" both mention the row's name, so
  // the missing words win only when the question is not also asking for a
  // change: a question that says "what do I change" is a what-if.
  if (whatIf) {
    final ElementCheck? row = _rowNamed(q, world.rows);
    if (row == null) return ClarifyReply(stailoExamples(world));
    if (world.project == null || world.model == null) {
      return const NoDataReply();
    }
    return WhatIfReply(
      row,
      whatIfPasses(
        project: world.project!,
        model: world.model!,
        target: row,
      ),
    );
  }
  if (missing) {
    return MissingReply(missingFrom(
      modelGaps: world.modelGaps,
      rows: world.rows,
      fieldName: stailoFieldName,
      screenOf: stailoGapScreen,
    ));
  }
  if (why) {
    final ElementCheck? row = _rowNamed(q, world.rows);
    if (row == null) return ClarifyReply(stailoExamples(world));
    return WhyReply(WhyNumberSheet.of(row));
  }
  return ClarifyReply(stailoExamples(world));
}
