// Every citation says what it rests on.
//
// "verified" answers whether the clause was read; it does not answer what the
// reading rested on. A number can be read with the clause number printed beside
// it on the page, read on a page whose margin carries no numbers (this scan's
// chapter 8 does not print them), or identified from the content with no number
// on the page at all. The three are not equally strong, and a record that shows
// only "verified" makes them look the same.
//
// The register carries the answer as a `# rests:` line under the number. No row
// carries one yet, so every entry is `unspecified` - which is the honest state
// and is why this test asserts the shape rather than the values.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/citation_status.dart';

void main() {
  test('every clause in the standing map has a rests-on entry', () {
    expect(kCitationRestsOn.keys.toSet(), kCitationStanding.keys.toSet());
  });

  test('the values are the four the register allows', () {
    const allowed = {'printed-number', 'printed-page', 'content', 'unspecified'};
    final odd = kCitationRestsOn.entries
        .where((e) => !allowed.contains(e.value))
        .map((e) => '${e.key}: ${e.value}')
        .toList();
    expect(odd, isEmpty);
  });

  test('the generated copy matches the register', () {
    // The generator writes lib/citation_status.dart from tool/citations.txt, and
    // --check fails when the two disagree. A hand edit to the copy is a second
    // source, which is the thing the generator exists to prevent.
    final result = Process.runSync('python3', [
      'tool/gen_citation_status.py',
      '--check',
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
  });
}
