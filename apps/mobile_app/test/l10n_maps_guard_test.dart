import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The four questions a two-map dictionary has to answer.
///
/// `l10n.dart` holds `_ar`, which `tr()` reads, and `_statusAr`, which
/// `statusText()` reads. They look the same, and an entry in the wrong one
/// compiles, commits and never prints: eighteen entries were written into
/// `_statusAr` and not one of them was ever asked for.
///
/// The other direction is the one that caught nothing: a key written into a map
/// that `tr()` does not read, while the screen asks `tr('least column
/// dimension')` and gets the English back. That is a missing entry, not a dead
/// one, and it shows up only in a picture.
void main() {
  final src = File('lib/l10n.dart').readAsStringSync();
  final ar = _keysOf(src, '_ar = {').toSet();
  final status = _keysOf(src, '_statusAr = {').toSet();

  final asked = <String>{};
  final missing = <String, int>{};
  final literal = RegExp(r"'((?:[^'\\\n]|\\.)*)'");

  for (final f in Directory('lib').listSync(recursive: true)) {
    if (f is! File || !f.path.endsWith('.dart')) continue;
    if (f.path.endsWith('l10n.dart')) continue;
    final s = f.readAsStringSync();
    for (final m in RegExp(r'\b(tr|trf|statusText|pickText)\(').allMatches(s)) {
      final tail = s.substring(m.end, (m.end + 400).clamp(0, s.length));
      final lm = literal.matchAsPrefix(tail.trimLeft());
      if (lm == null) continue;
      final key = lm.group(1)!;
      asked.add(key);
      if (!ar.contains(key)) {
        missing[f.path] = (missing[f.path] ?? 0) + 1;
      }
    }
  }

  test('an entry in _statusAr is asked for by a screen', () {
    final dead = status.where((k) => !asked.contains(k)).toList();
    expect(dead, isEmpty, reason: 'never asked for anywhere: $dead');
  });

  test('a key is in one map, not both', () {
    final both = ar.intersection(status);
    expect(both, isEmpty, reason: 'printed two ways: $both');
  });

  test('a sentence asked for through tr has an Arabic entry', () {
    // A ratchet: 357 sentences still fall back to English today, and the count
    // only goes down. A key that lands in the wrong map does not move this
    // number down, which is what makes it catchable.
    const ceiling = 357;
    final total = missing.values.fold(0, (a, b) => a + b);
    expect(total, lessThanOrEqualTo(ceiling),
        reason: 'sentences with no Arabic entry grew: $total against $ceiling');
  });

  test('an entry no screen asks for is reported, not failed', () {
    final unused = ar.where((k) => !asked.contains(k)).toList();
    // Not a failure: a key can be written before the screen that prints it. It
    // is printed so the list is visible in CI rather than in a diff nobody
    // reads.
    // ignore: avoid_print
    print('unused _ar entries: ${unused.length}');
  });
}

List<String> _keysOf(String src, String marker) {
  final i = src.indexOf(marker);
  if (i < 0) return const [];
  final j = src.indexOf('\n};', i);
  final block = src.substring(i, j < 0 ? src.length : j);
  return RegExp(r"^\s*'((?:[^'\\]|\\.)*)'\s*:", multiLine: true)
      .allMatches(block)
      .map((m) => m.group(1)!)
      .toList();
}
