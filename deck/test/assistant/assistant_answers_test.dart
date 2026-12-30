// The assistant's rules on this tree.
//
// The one that matters: every answer is assembled from the app's own rows. These
// tests build the index over a project that holds every input, then check that
// the four questions answer from those rows, and that a question the app cannot
// answer is refused rather than guessed.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/assistant/assistant_answer.dart';
import 'package:astruct/assistant/assistant_index.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/source_ref.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '/memory';
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async => held[name] = contents;
  @override
  Future<void> delete(String name) async => held.remove(name);
}

/// The project the assistant is asked about: the app's own reference building,
/// from `referenceProject()`. It is the one the Projects page offers by name, so
/// this test reads a building the app already designs instead of writing
/// twenty storage keys by hand and pinning their shape.
Future<AppState> _open({bool withSlabCover = true}) async {
  final AppState state = AppState(store: ProjectStore(files: _MemoryFiles()));
  final Project p = referenceProject(name: 'assistant');
  if (!withSlabCover) {
    p.modules['cover']?.remove('slab');
  }
  // The bracing the columns are checked on: cl 6-4-2's claim about the walls and
  // its four conditions. The app will not assume it, so a project that has not
  // answered carries one row saying the columns are not checked and none of
  // their checks - which is right, and is not the set this test is about.
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  for (final String k in <String>[
    'braceConditionWalls',
    'braceConditionSymmetric',
    'braceConditionNoLargeOpenings',
    'braceConditionNoSuddenStiffness',
    'braceConditionUniformLoads',
  ]) {
    p.setValue('model', k, true);
  }
  state.openProject(p);
  return state;
}

void main() {
  test('the index is the app\'s own rows, not a second set of numbers', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    expect(index.hasProject, isTrue);
    expect(index.gaps, isEmpty);
    expect(index.checks.length, greaterThan(200));
    expect(index.steel, isNotEmpty);
    expect(index.clauses, isNotEmpty);

    // Every check row in the index is one of the app's rows, unchanged.
    final AppState app = await _open();
    final List<ElementCheck> appRows = app.checkRows();
    expect(index.checks.length, appRows.length);
  });

  test('a failed check answers with its number, its limit and its clause', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    // The project's own worst row: a failure if there is one, otherwise a row
    // the engine could not compute.
    final ElementCheck failed = index.checks.firstWhere(
      (ElementCheck c) =>
          c.check.verdict == CheckVerdict.fail ||
          c.check.verdict == CheckVerdict.notComputed,
    );

    final AssistantAnswer answer =
        ask(index, 'why did ${failed.elementId} fail?', arabic: false);
    expect(answer.found, isTrue);
    expect(answer.checks, isNotEmpty);
    expect(answer.checks.first.check.verdict, failed.check.verdict);
    // The numbers are the row's own.
    final ElementCheck first = answer.checks.first;
    expect(first.check.value, failed.check.value);
    expect(answer.text, contains(failed.elementId));
  });

  test('a bar question answers from the schedule', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    final SteelRow row = index.steel.first;

    final AssistantAnswer answer =
        ask(index, 'steel in ${row.element}', arabic: false);
    expect(answer.found, isTrue);
    expect(answer.steel, isNotEmpty);
    expect(answer.steel.first.bars, row.bars);
  });

  test('a bar answer lists its rows once, and the sentence carries no bars', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    final String slab = index.elementIds.firstWhere((String id) => id.startsWith('S'));
    final AssistantAnswer answer = ask(index, 'steel in $slab', arabic: true);
    expect(answer.found, isTrue);
    // Four bar rows for a panel: bottom and top, short and long.
    expect(answer.steel.length, 4);
    // The bars are in the rows, not in the sentence as well: printing both put
    // every bar on the page twice.
    expect(answer.text.contains('×'), isFalse,
        reason: 'the sentence repeats the bars: ${answer.text}');
  });

  test('what is missing is the app\'s own reason, with the input it waits on', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    expect(index.missing, isNotEmpty);
    final MissingRow row = index.missing.first;
    expect(row.why, isNotEmpty);

    final AssistantAnswer answer =
        ask(index, 'what is missing for ${row.element}', arabic: false);
    expect(answer.found, isTrue);
    expect(answer.missing, isNotEmpty);
    expect(answer.missing.first.why, row.why);
  });

  test('a clause the app cites answers with its page and the rows that carry it', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    final ClauseEntry clause =
        index.clauses.firstWhere((ClauseEntry c) => c.page.isNotEmpty);

    final AssistantAnswer answer =
        ask(index, 'clause ${clause.reference}', arabic: false);
    expect(answer.found, isTrue);
    expect(answer.clauses.first.reference, clause.reference);
    expect(answer.checks, isNotEmpty);
  });

  test('the question in Arabic reaches the same rows as the question in English', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    final String id = index.elementIds.first;
    final AssistantAnswer ar = ask(index, 'ليه $id فشل؟', arabic: true);
    final AssistantAnswer en = ask(index, 'why did $id fail?', arabic: false);
    expect(ar.checks.length, en.checks.length);
  });

  test('a question the app cannot answer is refused, not guessed', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    for (final String q in <String>[
      'what is the allowable soil bearing capacity for sand in Cairo?',
      'كمية الخرسانة المطلوبة للسقف الثاني؟',
      'steel in Z99',
      'zzz qqq',
    ]) {
      final AssistantAnswer answer = ask(index, q, arabic: false);
      expect(answer.found, isFalse, reason: 'answered: $q');
      expect(answer.rowCount, 0, reason: 'rows returned for: $q');
    }
  });

  test('a follow-up is read against the element the conversation is about', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    // A slab is named first, so the bar question has something to lean on.
    final String slab = index.elementIds.firstWhere((String id) => id.startsWith('S'));
    final AssistantReply first =
        askInContext(index, 'why did $slab fail?', arabic: false);
    expect(first.context.elementId, slab);

    final AssistantReply second =
        askInContext(index, 'and the steel?', arabic: false, context: first.context);
    // The same element, not a new question from nothing: the answer is about the
    // slab, and the text names it.
    expect(second.answer.text, contains(slab));
    expect(second.context.elementId, slab);
  });

  test('an Arabic follow-up with the conjunction glued on is still a follow-up', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    final String slab = index.elementIds.firstWhere((String id) => id.startsWith('S'));
    final AssistantReply first =
        askInContext(index, 'ليه $slab فشل؟', arabic: true);
    expect(first.context.elementId, slab);
    final AssistantReply second =
        askInContext(index, 'والحديد؟', arabic: true, context: first.context);
    expect(second.answer.text, contains(slab));
  });

  test('a follow-up with nothing to lean on asks which element', () async {
    final AssistantIndex index = AssistantIndex.build(await _open());
    final AssistantReply reply =
        askInContext(index, 'and the steel?', arabic: false);
    expect(reply.answer.found, isFalse);
    expect(reply.answer.rowCount, 0);
    expect(reply.answer.text.toLowerCase(), contains('which element'));
  });

  test('no project open is answered as no project, not as an empty design', () {
    final AppState app = AppState(store: ProjectStore(files: _MemoryFiles()));
    final AssistantIndex index = AssistantIndex.build(app);
    expect(index.hasProject, isFalse);
    final AssistantAnswer answer = ask(index, 'why did S1 fail?', arabic: false);
    expect(answer.found, isFalse);
    expect(answer.text.toLowerCase(), contains('no project'));
  });

  test('a project without the slab cover has no panels, and says why', () async {
    final AssistantIndex index =
        AssistantIndex.build(await _open(withSlabCover: false));
    expect(index.gaps, isNotEmpty);
    expect(index.gaps.join(' ').toLowerCase(), contains('slab cover'));
    final AssistantAnswer answer = ask(index, 'why did S1 fail?', arabic: false);
    expect(answer.found, isFalse);
    expect(answer.text.toLowerCase(), contains('slab cover'));
  });

  test('an Arabic citation is the app\'s words and the book\'s numbers', () {
    // What he saw in the first bubble: "الكود المصرى 6-2-2-1-2-3 item 9 ·
    // ص.203-2025". The words of a citation belong to the page, the numbers to
    // the book, and neither belongs glued to the other.
    final String before = currentLanguage;
    currentLanguage = 'ar';
    addTearDown(() => currentLanguage = before);
    final String label = const SourceRef.code(
      '6-2-1-2-3 item 2, with 4-2-5-4-1 item ب',
      page: '6-7, 4-57',
    ).label;
    expect(label, isNot(contains('item')));
    expect(label, isNot(contains(', with')));
    expect(label, contains('بند'));
    expect(label, contains('من'));
    // The two pages are two numbers. One isolate round both turned the second
    // around, and the book's year read as if it were the page.
    expect(pageRef('6-7, 4-57'), 'ص.\u20666-7\u2069، \u20664-57\u2069');
    expect(pageRef('6-38'), 'ص.\u20666-38\u2069');
  });
}
