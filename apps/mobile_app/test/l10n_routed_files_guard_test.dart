import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The guard cannot read `x.title`, so it cannot tell whether a printed line
/// carries a number that will reorder. What it can read is the file. So the
/// unit of conversion is the file, not the sentence:
///
///  * `test/l10n_routed_files.txt` lists the files where every Arabic line is
///    printed through a helper that isolates its numbers, with the date it was
///    converted. A date because "converted" without one says nothing after a
///    month: it may have been converted against a rule that has since changed.
///  * `test/l10n_arabic_files.txt` is the baseline of every file that holds
///    Arabic today. A file with Arabic that is in neither list fails, so a new
///    screen cannot slip in beside the guard.
void main() {
  test('a file with Arabic is either routed or on the baseline', () {
    final routed = _read('test/l10n_routed_files.txt')
        .map((l) => l.split('\t').first.trim())
        .where((l) => l.isNotEmpty)
        .toSet();
    // A line carries its reason after a tab. The baseline is older than the
    // rule, so the lines without one are counted and the count only goes down -
    // a line added from today carries its reason or it does not land.
    final baselineLines = _read('test/l10n_arabic_files.txt')
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();
    final baseline =
        baselineLines.map((l) => l.split('\t').first.trim()).toSet();
    final noReason = baselineLines.where((l) => !l.contains('\t')).length;
    // ignore: avoid_print
    print('baseline: ${baselineLines.length} files, $noReason without a reason '
        '/ ceiling 183');
    expect(noReason, lessThanOrEqualTo(183),
        reason: 'a file added to the baseline carries its reason after a tab');

    for (final line in _read('test/l10n_routed_files.txt')) {
      if (line.trim().isEmpty) continue;
      final parts = line.split('\t');
      expect(parts.length, 2,
          reason: 'a routed file carries its conversion date: $line');
      expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(parts[1].trim()), isTrue,
          reason: 'the date is yyyy-mm-dd: $line');
    }

    final arabic = RegExp(r'[\u0600-\u06FF]');
    final unknown = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('l10n.dart')) continue;
      if (!arabic.hasMatch(f.readAsStringSync())) continue;
      if (routed.contains(f.path) || baseline.contains(f.path)) continue;
      unknown.add(f.path);
    }
    expect(unknown, isEmpty,
        reason: 'a file with Arabic is in neither list: $unknown');
  });

  test('a routed file prints every Arabic line through a helper', () {
    final routed = _read('test/l10n_routed_files.txt')
        .map((l) => l.split('\t').first.trim())
        .where((l) => l.isNotEmpty);
    final arabic = RegExp(r'[\u0600-\u06FF]');
    final helper = RegExp(
      r'(tr|trf|pickText|ltrIsolate|ltrRefs|pageRef)\(\s*$',
    );
    final literal = RegExp(r"'((?:[^'\\\n]|\\.)*)'");

    final bad = <String>[];
    for (final path in routed) {
      final src = File(path).readAsStringSync();
      for (final m in literal.allMatches(src)) {
        final s = m.group(1)!;
        if (!arabic.hasMatch(s)) continue;
        final head = src.substring(m.start - 40 < 0 ? 0 : m.start - 40, m.start);
        if (helper.hasMatch(head)) continue;
        bad.add('$path: ${s.substring(0, s.length > 40 ? 40 : s.length)}');
      }
    }
    expect(bad, isEmpty, reason: 'a routed file still prints raw Arabic: $bad');
  });
}

List<String> _read(String path) =>
    File(path).existsSync() ? File(path).readAsLinesSync() : <String>[];
