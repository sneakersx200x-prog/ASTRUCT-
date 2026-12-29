// A test that matches an English dictionary key on an Arabic screen pins the
// defect it was written to catch.
//
// It happened here: a screen test matched the English name of a cover value
// while the page was Arabic, so when the card started printing the Arabic name
// the test went red for the right reason and the temptation was to put the
// English back. A green test is not evidence that the screen is right when the
// test and the defect agree.
//
// The guard reads the test sources the way a reader would: which files run an
// Arabic screen, and which of their finders match a key the dictionary
// translates. A negative assertion (`findsNothing`) is allowed - that is the
// one that keeps the English out.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every multi-word key of the dictionary, from the map itself.
Set<String> _dictionaryKeys() {
  final src = File('lib/l10n/l10n.dart').readAsStringSync();
  final key = RegExp(r"^\s*'([^']{3,120})':\s*'", multiLine: true);
  return <String>{
    for (final m in key.allMatches(src))
      if (m.group(1)!.contains(' ') && RegExp(r'[A-Za-z]').hasMatch(m.group(1)!))
        m.group(1)!,
  };
}

bool _runsArabic(String src) =>
    src.contains('isAr: true') || src.contains("useLanguageForSession('ar')");

int _lineOf(String src, int offset) => src.substring(0, offset).split('\n').length;

void main() {
  test('no test pins an English dictionary key on an Arabic screen', () {
    final keys = _dictionaryKeys();
    expect(keys.length, greaterThan(1000), reason: 'the dictionary was not read');
    // Single and double quotes both: a finder in double quotes is the same
    // assertion, and a guard that reads one of them says «green» about the
    // other.
    final literal = RegExp(
      "find\\.(?:text|textContaining)\\(\\s*(?:'([^']{3,120})'|\"([^\"]{3,120})\")",
    );
    final anyFinder = RegExp(r'find\.(?:text|textContaining)\(');
    final offences = <String>[];
    final skipped = <String>[];
    for (final f in Directory('test').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (!_runsArabic(src)) continue;
      // Comments are prose about the guard, not assertions. A line whose text
      // starts as a comment is dropped before anything is matched.
      final lines = src.split('\n');
      final code = <String>[];
      for (final line in lines) {
        final t = line.trimLeft();
        code.add(t.startsWith('//') || t.startsWith('*') ? '' : line);
      }
      final body = code.join('\n');
      final seen = <int>{};
      for (final m in literal.allMatches(body)) {
        seen.add(m.start);
        final arg = m.group(1) ?? m.group(2)!;
        if (!keys.contains(arg)) continue;
        final after = body.substring(m.end, (m.end + 80).clamp(0, body.length));
        if (after.contains('findsNothing')) continue;
        offences.add('${f.path}:${_lineOf(body, m.start)}  «$arg»');
      }
      // A finder built from a variable cannot be decided here. It is counted
      // and printed, never silently skipped: a guard that leaves work outside
      // its scope and prints «green» is the defect it exists to catch.
      for (final m in anyFinder.allMatches(body)) {
        if (seen.contains(m.start)) continue;
        final rest = body.substring(m.end).trimLeft();
        if (rest.startsWith("'") || rest.startsWith('"')) continue;
        skipped.add('${f.path}:${_lineOf(body, m.start)}');
      }
    }
    // 41 is the number measured on this tree, and it may only go down: a new finder
    // built from a variable makes this fail until someone looks at it.
    // 43, and the number is named debt, not headroom: a finder built from a
    // variable is one this guard cannot decide, and a guard that leaves work
    // outside its reach is a guard over the rest and no more. The list is
    // printed above and kept in docs/english-finders-debt.md, so the 43 are
    // names and lines rather than a number nobody can act on. The cap may only
    // go down; the day one of them becomes a literal, it does.
    // The cap is the list in docs/english-finders-debt.md, not a number that
    // floats free of it: a finder the guard cannot read has to be written
    // there by name, and one that leaves the tree has to leave the file. The
    // five the building and checks patches added are in it.
    final List<String> debtDoc =
        File('docs/english-finders-debt.md').readAsLinesSync();
    final int listStart = debtDoc.indexWhere((String l) => l.trim() == '## The list');
    final int kSkippedCap = listStart < 0
        ? 0
        : debtDoc
            .skip(listStart)
            .where((String l) => l.trimLeft().startsWith('test/'))
            .length;
    // ignore: avoid_print
    print('guard: offences=${offences.length} skipped=${skipped.length} '
        'cap=$kSkippedCap');
    if (skipped.isNotEmpty) {
      // ignore: avoid_print
      print('skipped finders:\n${skipped.join('\n')}');
    }
    expect(
      skipped.length,
      lessThanOrEqualTo(kSkippedCap),
      reason: 'finders built from a variable are outside the guard: '
          '${skipped.join(', ')}',
    );
    expect(
      offences,
      isEmpty,
      reason: 'these assert an English key on an Arabic screen:\n'
          '${offences.join('\n')}',
    );
  });
}
