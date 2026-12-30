// The Latin references inside Arabic strings are a list that only shrinks.
//
// A reference that carries Latin letters inside an Arabic sentence can read
// wrong on screen: the digits and hyphens are direction-neutral, the letters
// are not, and «p.6-44» inside Arabic can print with its "p." at the far end.
// The list is in test/l10n/latin_refs_baseline.tsv, one `file<TAB>string` per
// line, produced by `python3 tool/arabic_latin_refs.py --json`.
//
// The guard fails on:
//   - a hit that is not in the baseline (a new one),
//   - a baseline line that no longer hits (it was fixed; the line leaves in
//     the same commit, so the file only shrinks),
//   - a count above the ceiling below, which is the number the list held when
//     it was written and never goes up.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'latin_refs_scan.dart';

/// The number the list held when this guard was written. It only goes down.
const int _ceiling = 73;

/// How many of the list sit on a continuation line. It only goes down.
const int _continuationCeiling = 24;

void main() {
  test('every Latin reference inside Arabic is on the list, and the list '
      'only shrinks', () {
    final List<LatinRef> hits = scanLatinRefs(Directory('lib'));
    final Set<String> current = <String>{for (final LatinRef h in hits) h.key};
    final File baseline = File('test/l10n/latin_refs_baseline.tsv');
    final Set<String> known = <String>{
      for (final String line in baseline.readAsLinesSync())
        if (line.trim().isNotEmpty) line,
    };

    final List<String> added = current.difference(known).toList()..sort();
    final List<String> gone = known.difference(current).toList()..sort();

    expect(added, isEmpty,
        reason: 'a Latin reference inside Arabic that is not on the list: '
            '${added.take(10).join('\n')}\n'
            'Isolate it with \\u2066 ... \\u2069, or add the line to '
            'test/l10n/latin_refs_baseline.tsv with the reason it stays.');
    expect(gone, isEmpty,
        reason: 'these lines no longer hit, so they leave the baseline in this '
            'commit - the file only shrinks:\n${gone.take(10).join('\n')}');
    expect(current.length, lessThanOrEqualTo(_ceiling),
        reason: 'the list is ${current.length}, the ceiling is $_ceiling');

    // The class the first pass could not see: a value written as adjacent
    // string literals. The pass walked the `'key': 'value',` shape and every
    // continuation line went through it, so this counter exists to keep them
    // countable. It only goes down.
    final int onContinuation = hits.where((LatinRef h) => h.continuation).length;
    expect(onContinuation, lessThanOrEqualTo(_continuationCeiling),
        reason: 'Latin references on a continuation line: $onContinuation, '
            'the ceiling is $_continuationCeiling');
  });
}
