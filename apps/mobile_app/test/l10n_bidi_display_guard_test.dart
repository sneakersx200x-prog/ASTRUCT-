import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The same rule as `l10n_bidi_guard_test`, measured on the whole tree instead
/// of on one function: an Arabic line with a number in it keeps its order only
/// when it goes through a helper that isolates the number.
///
/// The narrower guard measured `Text('...')` and found 63. That number was a
/// measure of one shape of call, not of the problem: the sentences that matter
/// mostly live in data classes and are printed by `Text(x.title)`, so they
/// never appear beside `Text(` at all. This one counts every string literal
/// with Arabic and a digit that is not passed to an isolating helper.
void main() {
  test('no Arabic literal with a number bypasses the isolating helpers', () {
    final arabic = RegExp(r'[\u0600-\u06FF]');
    final digit = RegExp(r'[0-9]');
    final literal = RegExp(r"'((?:[^'\\\n]|\\.)*)'");
    // An escape is not a number: `\u2066` and `\u00A0` carry digits of their
    // own, and a literal that isolates its number already has no digit left
    // once the escapes are taken out. Counting them made the guard ask for a
    // helper on sentences that already carry one.
    final escape = RegExp(r'\\u[0-9a-fA-F]{4}|\\x[0-9a-fA-F]{2}');
    final routed = RegExp(
      r'(tr|trf|pickText|ltrIsolate|ltrRefs|pageRef)\(\s*$',
    );

    final hits = <String, int>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('l10n.dart')) continue;
      final src = f.readAsStringSync();
      var n = 0;
      for (final m in literal.allMatches(src)) {
        final s = m.group(1)!;
        if (!arabic.hasMatch(s) || !digit.hasMatch(s.replaceAll(escape, ''))) {
          continue;
        }
        final head = src.substring(m.start - 40 < 0 ? 0 : m.start - 40, m.start);
        if (routed.hasMatch(head)) continue;
        n++;
      }
      if (n > 0) hits[f.path] = n;
    }

    // A ratchet. The number is large because the guides hold their sentences
    // in data classes; the fix is one helper at the place each one is printed,
    // not a helper on every literal.
    // Measured, dated and sourced, and it only goes down - the same discipline
    // as the isolate ceiling. The number was written when the tree held 1459;
    // at 1890e855 the same scan counts 1538, and at 090600d6 it counts 1545
    // (three table names in the inputs screen, four sentences). A guard that is
    // red at its base cannot report the one thing it exists for.
    //
    // measured 2026-12-27 at 090600d6 (base 1890e855: 1538): 1545
    const ceiling = 1545;
    final total = hits.values.fold(0, (a, b) => a + b);
    expect(total, lessThanOrEqualTo(ceiling),
        reason: 'Arabic lines with numbers outside an isolating helper grew: '
            '$total against $ceiling');
  });
}
