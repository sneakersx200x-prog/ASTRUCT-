// The answer engine: a question in Arabic or English, matched against the rows
// the app already produced.
//
// It answers four things and refuses the rest: why a check failed and what
// clause governs it, what bars the schedule gives an element, what a clause the
// app cites is about, and what the app is waiting for before it can compute
// something. Every number comes from a CheckText built off the app's own Check;
// nothing is inferred, and nothing comes from general knowledge.

import '../engine/results/check.dart';
import '../engine/results/check_text.dart';
import '../engine/results/checks_for_model.dart';
import '../l10n/l10n.dart';
import 'assistant_index.dart';

class AssistantAnswer {
  const AssistantAnswer({
    required this.question,
    required this.text,
    this.checks = const <ElementCheck>[],
    this.steel = const <SteelRow>[],
    this.missing = const <MissingRow>[],
    this.clauses = const <ClauseEntry>[],
    required this.found,
  });

  final String question;
  final String text;
  final List<ElementCheck> checks;
  final List<SteelRow> steel;
  final List<MissingRow> missing;
  final List<ClauseEntry> clauses;
  final bool found;

  int get rowCount => checks.length + steel.length + missing.length + clauses.length;
}

/// Lower case, Arabic-Indic digits to Latin, hamza and taa marbuta folded, and
/// everything that is not a letter or a digit turned into a space, so the
/// question and the row it should reach are compared in one alphabet.
String normText(String s) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final StringBuffer b = StringBuffer();
  for (final int r in s.runes) {
    final String ch = String.fromCharCode(r);
    final int ai = arabic.indexOf(ch);
    final int pi = persian.indexOf(ch);
    if (ai >= 0) {
      b.write(ai);
    } else if (pi >= 0) {
      b.write(pi);
    } else {
      b.write(ch);
    }
  }
  String t = b.toString().toLowerCase();
  t = t.replaceAll(RegExp('[\u064B-\u0652\u0640]'), '');
  t = t
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ٱ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  t = t.replaceAll(RegExp('[^a-z0-9\u0600-\u06FF\\-]+'), ' ');
  return t.trim().replaceAll(RegExp(r'\s+'), ' ');
}

const Set<String> _stop = <String>{
  'the', 'and', 'for', 'with', 'what', 'why', 'did', 'does', 'was', 'were', 'are',
  'this', 'that', 'which', 'how', 'much', 'many', 'its', 'please', 'show', 'tell',
  'about', 'from', 'into', 'than', 'then', 'there', 'here', 'have', 'has', 'had',
  'will', 'would', 'can', 'could', 'should', 'you', 'your', 'our', 'his', 'her',
  'في', 'من', 'علي', 'على', 'عن', 'الي', 'إلى', 'ايه', 'إيه', 'هو', 'هي', 'ده', 'دي',
  'دا', 'هل', 'ممكن', 'عايز', 'عاوز', 'اشوف', 'أشوف', 'كان', 'كانت', 'كل', 'بعد',
  'قبل', 'عشان', 'علشان', 'بس', 'لو', 'ولا', 'او', 'أو', 'و',
};

List<String> contentWords(List<String> tokens) =>
    tokens.where((String t) => t.length >= 3 && !_stop.contains(t)).toList();

const List<String> _slabWords = <String>['slab', 'slabs', 'بلاطه', 'بلاط', 'بلاطات'];
const List<String> _beamWords = <String>['beam', 'beams', 'كمره', 'كمر', 'كمرات'];
const List<String> _columnWords = <String>['column', 'columns', 'عمود', 'اعمده'];
const List<String> _footingWords = <String>['footing', 'footings', 'قاعده', 'قواعد'];
const List<String> _steelWords = <String>[
  'حديد', 'تسليح', 'سيخ', 'اسياخ', 'steel', 'reinforcement', 'rebar', 'bars',
];
const List<String> _clauseWords = <String>[
  'بند', 'بنود', 'كود', 'صفحه', 'صفحة', 'جدول', 'clause', 'code', 'page', 'table',
];
const List<String> _missingWords = <String>[
  'ناقص', 'ناقصه', 'مفقود', 'مش', 'missing', 'uncomputed', 'not', 'absent', 'waiting',
];

bool _hasAny(List<String> tokens, List<String> words) =>
    tokens.any((String t) => words.contains(t));

String? _clauseInQuestion(String q) {
  final Match? m =
      RegExp(r'(?:cl|clause|table|eq)\s*([0-9]+(?:-[0-9]+)+)').firstMatch(q);
  if (m != null) return m.group(1);
  final Match? bare = RegExp(r'\b([0-9]+-[0-9]+(?:-[0-9]+)+)\b').firstMatch(q);
  return bare?.group(1);
}

AssistantAnswer ask(AssistantIndex index, String question, {required bool arabic}) {
  final String q = normText(question);
  final List<String> tokens = q.split(' ').where((String t) => t.isNotEmpty).toList();

  if (tokens.isEmpty) {
    return AssistantAnswer(
      question: question,
      text: arabic
          ? 'اكتب سؤالا عن فحص أو حديد أو بند في التطبيق.'
          : 'Ask about a check, a bar row or a clause the app cites.',
      found: false,
    );
  }

  // Nothing to answer from: the project is not open, or it is missing what the
  // model needs. That is the first answer, and it names what is missing.
  if (index.empty) {
    if (!index.hasProject) {
      return AssistantAnswer(
        question: question,
        text: arabic
            ? 'مفيش مشروع مفتوح. افتح مشروعا أولا، وبعدها المساعد بيجاوب من فحوصه.'
            : 'No project is open. Open one first, and the assistant answers from its checks.',
        found: false,
      );
    }
    return AssistantAnswer(
      question: question,
      text: arabic
          ? 'المشروع مفتوح، بس الموديل ناقصه: ${ltrRefs(index.gaps.join("، "))}. '
              'مفيش فحص واحد ممكن يتحسب قبل كده.'
          : 'The project is open, but the model is missing: ${index.gaps.join(', ')}. '
              'Not one check can be computed before that.',
      found: false,
    );
  }

  final String? clauseRef = _clauseInQuestion(q);
  final String? kind = _resolveKind(tokens);
  final String? element = _resolveElement(index, tokens, kind);
  final bool wantsSteel = _hasAny(tokens, _steelWords);
  final bool wantsMissing = _hasAny(tokens, _missingWords);
  final bool wantsClause = _hasAny(tokens, _clauseWords);

  if (clauseRef != null || (wantsClause && element == null)) {
    final List<ClauseEntry> found = <ClauseEntry>[
      for (final ClauseEntry c in index.clauses)
        if (clauseRef == null
            ? contentWords(tokens).any((String t) => c.searchText.contains(t))
            : c.reference.replaceAll(RegExp('[^0-9-]'), '').contains(clauseRef))
          c,
    ];
    if (found.isNotEmpty) {
      final List<ElementCheck> rows = <ElementCheck>[
        for (final ElementCheck c in index.checks)
          if (found.any((ClauseEntry f) =>
              c.check.source.reference.trim() == f.reference))
            c,
      ];
      return AssistantAnswer(
        question: question,
        text: _clauseText(found, arabic),
        clauses: found,
        checks: rows.take(12).toList(),
        found: true,
      );
    }
  }

  if (element != null) {
    if (wantsSteel) {
      final List<SteelRow> rows = index.steelFor(element);
      if (rows.isEmpty) {
        return AssistantAnswer(
          question: question,
          text: arabic
              ? '\u2068$element\u2069: جدول الحديد مافيهوش صف للعنصر ده.'
              : '$element: the bar schedule holds no row for this element.',
          found: false,
        );
      }
      return AssistantAnswer(
        question: question,
        text: _steelText(element, rows, arabic),
        steel: rows,
        found: true,
      );
    }
    if (wantsMissing) {
      final List<MissingRow> rows = index.missingFor(element);
      if (rows.isEmpty) {
        return AssistantAnswer(
          question: question,
          text: arabic
              ? '\u2068$element\u2069: مفيش حاجة ناقصة يذكرها التطبيق؛ كل فحص حسبه المحرك أعطى حكما.'
              : '$element: nothing the app reports as missing; every check its engine ran '
                  'returned a verdict.',
          found: true,
        );
      }
      return AssistantAnswer(
        question: question,
        text: _missingText(element, rows, arabic),
        missing: rows,
        found: true,
      );
    }
    final List<ElementCheck> rows = index.checksFor(element);
    if (rows.isEmpty) {
      return AssistantAnswer(
        question: question,
        text: arabic
            ? '\u2068$element\u2069: التطبيق لم يجر على العنصر ده أي فحص.'
            : '$element: the app has run no check on this element.',
        found: false,
      );
    }
    return AssistantAnswer(
      question: question,
      text: _checkText(element, rows, arabic),
      checks: _sorted(rows),
      found: true,
    );
  }

  // A family with no rows at all: the app is waiting for an input, and that is
  // the answer rather than "not found".
  if (kind != null && index.gaps.isNotEmpty) {
    final bool anyOfKind = index.elementIds
        .any((String id) => index.labels[id]!.toLowerCase().contains(kind));
    if (!anyOfKind) {
      return AssistantAnswer(
        question: question,
        text: arabic
            ? 'مفيش صفوف ل\u2068$kind\u2069 لأن التطبيق مستني: ${ltrRefs(index.gaps.join("، "))}.'
            : 'There are no $kind rows because the app is waiting for: '
                '${index.gaps.join(', ')}.',
        found: false,
      );
    }
  }

  // A family without an element: the worst member of it answers.
  if (kind != null) {
    final String? worst = _worstOfKind(index, kind);
    if (worst != null) {
      final List<ElementCheck> rows = index.checksFor(worst);
      return AssistantAnswer(
        question: question,
        text: _checkText(worst, rows, arabic),
        checks: _sorted(rows),
        found: true,
      );
    }
  }

  // No element and no family: two content words have to land on one row.
  final List<String> words = contentWords(tokens);
  final List<ElementCheck> scored = <ElementCheck>[
    for (final ElementCheck c in index.checks)
      if (_score(c, words) >= 2) c,
  ];
  if (scored.isNotEmpty) {
    final List<ElementCheck> top = _sorted(scored).take(6).toList();
    return AssistantAnswer(
      question: question,
      text: arabic
          ? 'الصفوف اللي بتحمل الكلمات دي في بيانات التطبيق: ${ltrRefs("${top.length}")}.'
          : 'The rows in the app\'s data that carry these words: ${top.length}.',
      checks: top,
      found: true,
    );
  }

  final String gapLine = index.gaps.isEmpty
      ? ''
      : (arabic
          ? ' والتطبيق كمان مستني: ${ltrRefs(index.gaps.join("، "))}.'
          : ' The app is also waiting for: ${index.gaps.join(', ')}.');
  return AssistantAnswer(
    question: question,
    text: arabic
        ? 'مالقيتش إجابة في بيانات التطبيق. مفيش صف يطابق «\u2068$question\u2069». المساعد بيجاوب من '
            'فحوص التطبيق وجدول الحديد والبنود اللي التطبيق نفسه بيستشهد بها، ومش بيخمن. '
            'سمي عنصرا (${ltrRefs(index.elementIds.take(4).join("، "))}) أو بندا.' +
                gapLine
        : 'The app holds no answer to this. Nothing in its data matches "$question". The '
            'assistant answers only from the app\'s checks, its bar schedule and the clauses the '
            'app cites; it does not guess. Name an element '
            '(${index.elementIds.take(4).join(', ')}) or a clause.' +
            gapLine,
    found: false,
  );
}

int _score(ElementCheck c, List<String> words) {
  final String text =
      '${c.elementId} ${c.elementName} ${c.check.nameKey} ${c.check.source.reference}'
          .toLowerCase();
  int n = 0;
  for (final String w in words) {
    if (text.contains(w)) n++;
  }
  return n;
}

String? _resolveKind(List<String> tokens) {
  if (_hasAny(tokens, _slabWords)) return 'slab';
  if (_hasAny(tokens, _beamWords)) return 'beam';
  if (_hasAny(tokens, _columnWords)) return 'column';
  if (_hasAny(tokens, _footingWords)) return 'footing';
  return null;
}

/// The element a question names, by its id, or the one of a family whose rows
/// say the most.
String? _resolveElement(AssistantIndex index, List<String> tokens, String? kind) {
  final List<String> ids = index.elementIds;
  for (final String t in tokens) {
    for (final String id in ids) {
      if (normText(id) == t) return id;
    }
  }
  final List<String> partial = <String>[];
  for (final String t in tokens) {
    if (t.length < 2) continue;
    for (final String id in ids) {
      if (normText(id).startsWith(t)) partial.add(id);
    }
  }
  if (partial.isEmpty) return null;
  partial.sort((String a, String b) => _badness(index, b).compareTo(_badness(index, a)));
  return partial.first;
}

String? _worstOfKind(AssistantIndex index, String kind) {
  final List<String> candidates = <String>[
    for (final String id in index.elementIds)
      if (index.labels[id]!.toLowerCase().contains(kind)) id,
  ];
  if (candidates.isEmpty) return null;
  candidates.sort((String a, String b) => _badness(index, b).compareTo(_badness(index, a)));
  return candidates.first;
}

/// How badly an element reads: a failure first, then a row that was not
/// computed, then everything else.
double _badness(AssistantIndex index, String id) {
  double score = 0;
  for (final ElementCheck c in index.checksFor(id)) {
    score += switch (c.check.verdict) {
      CheckVerdict.fail => 3,
      CheckVerdict.notComputed => 2,
      CheckVerdict.review => 1,
      CheckVerdict.notChecked => 1,
      CheckVerdict.notApplicable => 0,
      CheckVerdict.pass => 0,
      CheckVerdict.silent => 0,
    };
  }
  return score;
}

int _rank(CheckVerdict v) => switch (v) {
      CheckVerdict.fail => 0,
      CheckVerdict.notChecked => 1,
      CheckVerdict.notComputed => 2,
      CheckVerdict.review => 3,
      CheckVerdict.pass => 4,
      CheckVerdict.notApplicable => 5,
      CheckVerdict.silent => 6,
    };

List<ElementCheck> _sorted(List<ElementCheck> rows) {
  final List<ElementCheck> out = <ElementCheck>[...rows];
  out.sort((ElementCheck a, ElementCheck b) =>
      _rank(a.check.verdict).compareTo(_rank(b.check.verdict)));
  return out;
}

String _line(ElementCheck c, bool arabic) {
  final CheckText t = CheckText.of(c.check);
  if (arabic) {
    return '${t.name}: ${ltrRefs(t.value)} مقابل ${ltrRefs(t.limit)} (${ltrRefs(t.source)})';
  }
  return '${t.name}: ${t.value} against ${t.limit} (${t.source})';
}

String _checkText(String id, List<ElementCheck> rows, bool arabic) {
  final List<ElementCheck> sorted = _sorted(rows);
  final List<ElementCheck> fails = <ElementCheck>[
    for (final ElementCheck c in sorted) if (c.check.verdict == CheckVerdict.fail) c,
  ];
  final List<ElementCheck> notComputed = <ElementCheck>[
    for (final ElementCheck c in sorted)
      if (c.check.verdict == CheckVerdict.notComputed) c,
  ];
  final List<ElementCheck> passes = <ElementCheck>[
    for (final ElementCheck c in sorted) if (c.check.verdict == CheckVerdict.pass) c,
  ];

  if (arabic) {
    final StringBuffer b = StringBuffer(
        '$id: ${ltrRefs('${rows.length}')} فحص من بيانات التطبيق. ');
    if (fails.isEmpty) {
      b.write('مفيش فحص فشل. ');
    } else {
      b.write('${ltrRefs('${fails.length}')} فشل: ');
      b.write(fails.map((ElementCheck c) => _line(c, true)).join('؛ '));
      b.write('. ');
    }
    if (notComputed.isNotEmpty) {
      b.write('${ltrRefs('${notComputed.length}')} مش محسوب: ');
      b.write(notComputed
          .take(3)
          .map((ElementCheck c) => '${c.check.name()} (${c.check.fillIn()})')
          .join('؛ '));
      b.write('. ');
    }
    if (passes.isNotEmpty && fails.isNotEmpty) {
      b.write('واللي عدى: ');
      b.write(passes.take(3).map((ElementCheck c) => _line(c, true)).join('؛ '));
      b.write('.');
    }
    return b.toString().trim();
  }

  final StringBuffer b =
      StringBuffer('$id: ${rows.length} checks from the app\'s data. ');
  if (fails.isEmpty) {
    b.write('None failed. ');
  } else {
    b.write('${fails.length} failed: ');
    b.write(fails.map((ElementCheck c) => _line(c, false)).join('; '));
    b.write('. ');
  }
  if (notComputed.isNotEmpty) {
    b.write('${notComputed.length} not computed: ');
    b.write(notComputed
        .take(3)
        .map((ElementCheck c) => '${c.check.name()} (${c.check.fillIn()})')
        .join('; '));
    b.write('. ');
  }
  if (passes.isNotEmpty && fails.isNotEmpty) {
    b.write('What passed: ');
    b.write(passes.take(3).map((ElementCheck c) => _line(c, false)).join('; '));
    b.write('.');
  }
  return b.toString().trim();
}

String _steelText(String id, List<SteelRow> rows, bool arabic) {
  final List<String> parts = <String>[
    for (final SteelRow r in rows)
      arabic
          ? '${r.member}: ${ltrRefs(r.bars)}${r.status.isEmpty ? '' : ' — ${r.status}'}'
          : '${r.member}: ${r.bars}${r.status.isEmpty ? '' : ' — ${r.status}'}',
  ];
  return '$id: ${parts.join(arabic ? '؛ ' : '; ')}.';
}

String _missingText(String id, List<MissingRow> rows, bool arabic) {
  final List<String> parts = <String>[
    for (final MissingRow r in rows) '${r.what}: ${r.why}',
  ];
  return '$id: ${parts.join(arabic ? '؛ ' : '; ')}.';
}

String _clauseText(List<ClauseEntry> found, bool arabic) {
  final List<String> parts = <String>[
    for (final ClauseEntry c in found)
      arabic
          ? '${ltrRefs(c.reference)} يحكم ${c.sample}'
              '${c.page.isEmpty ? '، والصفحة غير مذكورة' : '، ص ${ltrRefs(c.page)}'} '
              '(${ltrRefs('${c.count}')} صف)'
          : '${c.reference} governs ${c.sample}'
              '${c.page.isEmpty ? ', page not stated' : ', page ${c.page}'} (${c.count} rows)',
  ];
  return parts.join(arabic ? '؛ ' : '; ');
}
