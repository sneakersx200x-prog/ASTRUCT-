import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `l10n.dart` holds two maps, and they look the same.
///
/// `_ar` is what `tr()` reads; `_statusAr` is what `statusText()` reads. A
/// sentence put in the wrong one compiles, commits and never prints, and the
/// mistake shows up only in a picture of the screen. Eighteen entries were
/// written into `_statusAr` and none of them was ever asked for.
///
/// So the guard asks the other question: which entries does the code ask for,
/// and does every entry in `_statusAr` get asked for at all?
void main() {
  test('no entry in _statusAr is dead', () {
    final src = File('lib/l10n.dart').readAsStringSync();
    final keys = _keysOf(src, '_statusAr = {');
    final asked = <String>{};
    final literal = RegExp(r"'((?:[^'\\\n]|\\.)*)'");

    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('l10n.dart')) continue;
      final s = f.readAsStringSync();
      for (final m in RegExp(r'(tr|trf|statusText|pickText)\(').allMatches(s)) {
        final tail = s.substring(m.end, (m.end + 400).clamp(0, s.length));
        for (final lm in literal.allMatches(tail)) {
          asked.add(lm.group(1)!);
        }
      }
    }

    final dead = keys.where((k) => !asked.contains(k)).toList();
    expect(dead, isEmpty,
        reason: 'these _statusAr entries are never asked for by any screen: '
            '$dead');
  });

  test('a key is in one map, not both', () {
    final src = File('lib/l10n.dart').readAsStringSync();
    final ar = _keysOf(src, '_ar = {').toSet();
    final status = _keysOf(src, '_statusAr = {').toSet();
    final both = ar.intersection(status);
    expect(both, isEmpty,
        reason: 'a key in both maps prints one wording through tr and another '
            'through statusText: $both');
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
