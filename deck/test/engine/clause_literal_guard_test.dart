import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../lib/engine/references/clause_addresses.g.dart';

/// A clause number typed into the code is an address, and an address that is
/// not in the register is a number nobody is waiting to read.
///
/// The register is `tool/citations.txt`; `lib/engine/references/clause_addresses.g.dart`
/// is generated from it and is the only place an address should be spelled out.
/// This guard is the part that sees: it walks `lib/`, finds every string
/// literal that looks like a clause, and refuses the three things that put a
/// wrong number in front of an engineer.
///
/// 1. A clause that is in no register. `2-1-1-3` is the case this was written
///    for: it is the chapter-3 load-factor clause with its groups read out of
///    order, it looks exactly like a citation, and it was printed in a spec
///    file for months. The printed address is `3-2-1-1`.
/// 2. A chapter-3 clause written as a bare literal instead of `kClauses.*`.
///    Chapter 3 was read page by page on ٢٨ ديسمبر ٢٠٢٦ and its addresses are
///    settled, so a literal there is a second copy of the generated file with
///    nothing checking it. The chapter list grows as chapters are read.
/// 3. An address that is only in `docs/references/unregistered-literals.tsv`
///    stops being in the code and stays in the file. That list is debt: it
///    shrinks by hand, on purpose, and never grows silently.
///
/// What this guard does not do: it does not decide whether a clause exists in
/// the print. A registered address can still be wrong; the page is the only
/// thing that settles that.
void main() {
  const generated = 'lib/engine/references/clause_addresses.g.dart';
  const mirror = 'lib/engine/results/pending_clauses.dart';
  const debtFile = 'docs/references/unregistered-literals.tsv';

  // \d is 0-9 only, and the 2025 print numbers clauses in Arabic-Indic digits
  // as often as in Latin ones. A guard that reads one spelling reports the
  // other as absent, and an absent citation reads as one that was fixed.
  const digits = r'0-9\u0660-\u0669';
  final literal = RegExp(
    "(['\"])"
    '([$digits]{1,3}(?:-[$digits]{1,3}){2,5}(?:-[\u0621-\u064A])?)'
    "\\1",
  );

  /// The address without a trailing Arabic item letter.
  ///
  /// «أ. الحد الأدنى…» is an ITEM inside the clause, not a fourth level of the
  /// number: `6-4-7-أ` is clause `6-4-7`, item أ. A literal that spells the item
  /// with the number is readable on purpose - a reader looking for «6-4-7 item
  /// أ» finds it - so the guard accepts it and binds it to the stem in the
  /// register. Without that, every clause with an item would be re-registered
  /// once per item and the debt would come back.
  String? stem(String address) {
    final parts = address.split('-');
    if (parts.length < 2) return null;
    if (RegExp('^[$digits]+\$').hasMatch(parts.last)) return null;
    return parts.sublist(0, parts.length - 1).join('-');
  }

  /// A clause has three or more numeric groups; an equation has two.
  ///
  /// `3-4`, `3-13-c` and `8-17` are equations and are written into the code as
  /// strings on purpose. `3-2-1-1` and `6-4-7` are clauses. The shape is the
  /// only separator that needs no registry, and using it here is what keeps the
  /// guard from reporting forty-seven equations as invented clauses.
  bool isClause(String address) {
    final numeric = RegExp('^[$digits]+\$');
    return address.split('-').where(numeric.hasMatch).length >= 3;
  }

  Set<String> debt() {
    final f = File(debtFile);
    if (!f.existsSync()) return <String>{};
    return f
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
        .map((l) => l.split('\t').first.trim())
        .toSet();
  }

  /// The violations in one file's text, so a fake source can be fed in and the
  /// guard's own sight tested without writing a wrong number into `lib/`.
  List<String> audit(
    String source, {
    required String path,
    required Set<String> knownDebt,
  }) {
    final out = <String>[];
    if (path == mirror || path == generated) return out;
    for (final line in source.split('\n')) {
      for (final m in literal.allMatches(line)) {
        final a = m.group(2)!;
        if (!isClause(a)) continue;
        if (!kClauseDocument.containsKey(a)) {
          final s = stem(a);
          if (s != null && kClauseDocument.containsKey(s)) continue;
          if (!knownDebt.contains(a)) {
            out.add('$path: $a is in no register and in no debt row');
          }
          continue;
        }
        if (a.startsWith('3-')) {
          out.add('$path: $a is a chapter-3 clause typed as a literal; '
              'use kClauses.c${a.replaceAll('-', '_')}');
        }
      }
    }
    return out;
  }

  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('the guard sees an address that is in no register', () {
    final found = audit(
      "static const String clause = '2-1-1-3';",
      path: 'lib/engine/design/loads/example.dart',
      knownDebt: <String>{},
    );
    expect(found, hasLength(1));
    expect(found.single, contains('2-1-1-3'));
  });

  test('the guard sees a chapter-3 clause typed as a literal', () {
    final found = audit(
      "static const String clause = '3-2-1-1';",
      path: 'lib/engine/design/loads/example.dart',
      knownDebt: <String>{},
    );
    expect(found, hasLength(1));
    expect(found.single, contains('kClauses.c3_2_1_1'));
  });

  test('a clause with an item letter is bound to its stem', () {
    final found = audit(
      "  clause: '6-4-7-أ',",
      path: 'lib/engine/design/column/example.dart',
      knownDebt: <String>{},
    );
    expect(found, isEmpty);
  });

  test('an equation is not a clause', () {
    final found = audit(
      "  id: '3-4',\n  label: 'U = 1.12 D + aL + S',\n  other: '3-13-c',",
      path: 'lib/engine/design/loads/example.dart',
      knownDebt: <String>{},
    );
    expect(found, isEmpty);
  });

  test('no clause literal in lib/ is unregistered or bare in chapter 3', () {
    final knownDebt = debt();
    final found = <String>[];
    for (final f in files) {
      found.addAll(audit(f.readAsStringSync(), path: f.path, knownDebt: knownDebt));
    }
    expect(found, isEmpty, reason: found.join('\n'));
  });

  test('every row of the debt list still appears in the code', () {
    // The list is debt, and debt that is no longer owed is a row that lies
    // about the tree. It shrinks by hand: a row leaves when its number is
    // registered or its literal is replaced by kClauses.
    final text = files
        .where((f) => f.path != mirror && f.path != generated)
        .map((f) => f.readAsStringSync())
        .join('\n');
    final stale = <String>[];
    for (final a in debt()) {
      if (!text.contains("'$a'") && !text.contains('"$a"')) stale.add(a);
    }
    expect(stale, isEmpty, reason: 'no longer in lib/: ${stale.join(', ')}');
  });

  test('the generated file and the document map agree', () {
    expect(kClauseAddresses.length, kClauseDocument.length);
    for (final a in kClauseAddresses) {
      expect(kClauseDocument.containsKey(a), isTrue, reason: a);
      expect(
        kClauseDocument[a],
        anyOf('201', '203', '203-printed-other'),
        reason: '$a carries no document, and the two books share numbers',
      );
    }
    expect(kClauseDocument['8-1-1-أ'], '201');
    expect(kClauseDocument['8-1-1'], '203');
    expect(kClauseDocument['8-6-2-2-2'], '203-printed-other');
  });
}
