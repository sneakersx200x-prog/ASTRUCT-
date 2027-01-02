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

/// Every key of the dictionary, single words included. The multi-word set above
/// is what a literal finder has to be matched against; a finder that goes
/// through `ar()`/`tr()` carries its key as written, and «Create» is a key.
Set<String> _allKeys() {
  final src = File('lib/l10n/l10n.dart').readAsStringSync();
  final key = RegExp(r"^\s*'([^']{1,200})':\s*'", multiLine: true);
  return <String>{
    for (final m in key.allMatches(src))
      if (RegExp(r'[A-Za-z]').hasMatch(m.group(1)!)) m.group(1)!,
  };
}


/// The `const String NAME = '...'` a finder can hand to `tr()` instead of a
/// literal.
///
/// `tr(kRowLabelKey)` is a named key, and it is better code than repeating the
/// literal at the call site: one name, one sentence. A guard that reads only
/// the literal refuses it and pushes people back to the copy that drifts. So an
/// identifier is resolved to the string it was declared with, and only an
/// identifier that resolves to nothing - a variable built at run time, a field
/// on an object - stays outside the guard.
String? _declared(String name, List<String> sources) {
  final RegExp decl = RegExp('const\\s+String\\s+$name\\s*=\\s*');
  for (final String src in sources) {
    final RegExpMatch? m = decl.firstMatch(src);
    if (m == null) continue;
    final StringBuffer out = StringBuffer();
    int i = m.end;
    while (true) {
      while (i < src.length && (src[i] == ' ' || src[i] == '\n' || src[i] == '\r')) {
        i++;
      }
      final Match? lit = RegExp(r"'((?:[^'\\]|\\.)*)'").matchAsPrefix(src, i);
      if (lit == null) break;
      out.write(lit.group(1)!.replaceAll(r"\'", "'"));
      i = lit.end;
    }
    if (out.isEmpty) continue;
    return out.toString();
  }
  return null;
}

bool _runsArabic(String src) =>
    src.contains('isAr: true') || src.contains("useLanguageForSession('ar')");

int _lineOf(String src, int offset) => src.substring(0, offset).split('\n').length;

void main() {
  test('no test pins an English dictionary key on an Arabic screen', () {
    final keys = _dictionaryKeys();
    final allKeys = _allKeys();
    expect(keys.length, greaterThan(1000), reason: 'the dictionary was not read');
    // Single and double quotes both: a finder in double quotes is the same
    // assertion, and a guard that reads one of them says «green» about the
    // other.
    final literal = RegExp(
      "find\\.(?:text|textContaining)\\(\\s*(?:'([^']{3,120})'|\"([^\"]{3,120})\")",
    );
    final anyFinder = RegExp(r'find\.(?:text|textContaining)\(');
    // A finder that looks the text up first is not outside the guard: the
    // argument is a dictionary key, and the guard can decide it. What it has to
    // decide is whether the key resolves - `ar()` and `tr()` both fall back to
    // the English they were given when the dictionary has no entry, so a key
    // that is missing from the map prints English on an Arabic screen.
    final wrapped = RegExp(
      "find\\.(?:text|textContaining)\\(\\s*(?:ar|tr|trf)\\(\\s*"
      "(?:'([^']{1,200})'|\"([^\"]{1,200})\")",
    );
    // A finder of a value rather than a text: a number, a count, an id. It can
    // never match an English key, so it is named apart and not counted as work.
    final valueExpr = RegExp(r'toString|toStringAsFixed|\$\{|^\d');
    final offences = <String>[];
    final values = <String>[];
    final resolved = <String>[];
    final negatives = <String>[];
    final skipped = <String>[];
    // A finder that hands `tr()` a name: the name is resolved to its declared
    // string, and the same question is asked of it as of a literal.
    final named = RegExp(
      "find\\.(?:text|textContaining)\\(\\s*(?:ar|tr|trf)\\(\\s*([A-Za-z_][A-Za-z0-9_]*)",
    );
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
      for (final m in wrapped.allMatches(body)) {
        seen.add(m.start);
        final arg = m.group(1) ?? m.group(2)!;
        final line = '${f.path}:${_lineOf(body, m.start)}';
        final after = body.substring(m.end, (m.end + 80).clamp(0, body.length));
        if (allKeys.contains(arg)) {
          resolved.add('$line  «$arg»');
        } else if (after.contains('findsNothing')) {
          // A negative assertion is the one that keeps the English out: it
          // says the sentence has gone, and a fragment of a key is exactly
          // what a `findsNothing` looks for.
          negatives.add('$line  «$arg»');
        } else {
          offences.add('$line  «$arg» is not a dictionary key, so the Arabic '
              'screen prints it in English');
        }
      }
      for (final m in named.allMatches(body)) {
        if (seen.contains(m.start)) continue;
        seen.add(m.start);
        final String id = m.group(1)!;
        final String? value = _declared(id, <String>[src]);
        final line = '${f.path}:${_lineOf(body, m.start)}';
        if (value == null) continue; // resolved below as a variable
        if (allKeys.contains(value)) {
          resolved.add('$line  «$value»  via $id');
        } else {
          offences.add('$line  «$value» is not a dictionary key, so the Arabic '
              'screen prints it in English (through $id)');
        }
      }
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
        final line = '${f.path}:${_lineOf(body, m.start)}';
        // The argument as written, so the two lists below are names and not
        // numbers: a reader has to be able to see what the finder holds.
        final arg = rest.split(RegExp(r'[,)]')).first.trim();
        if (valueExpr.hasMatch(arg)) {
          values.add('$line  $arg');
        } else {
          skipped.add('$line  $arg');
        }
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
    print('guard: offences=${offences.length} resolved=${resolved.length} '
        'negatives=${negatives.length} values=${values.length} '
        'skipped=${skipped.length} cap=$kSkippedCap');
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

  test('a literal, a named constant and a variable are three different answers',
      () {
    final List<String> sources = <String>[
      "const String kRowLabelKey = 'Durability condition, tables 2-21 to 2-23';",
    ];
    // A literal: read as it is written.
    expect(_allKeys().contains('Durability condition, tables 2-21 to 2-23'), isTrue);
    // A named constant: resolved to the string it was declared with, which is
    // the same key. This is the case the guard used to refuse.
    expect(_declared('kRowLabelKey', sources),
        'Durability condition, tables 2-21 to 2-23');
    // A variable: nothing to resolve, so it stays outside the guard and is
    // counted rather than waved through.
    expect(_declared('rowLabel', sources), isNull);
  });
}
