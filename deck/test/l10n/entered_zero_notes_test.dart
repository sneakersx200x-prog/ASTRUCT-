// The guard for the shape: a note that says a field is empty, behind a test
// that only proved it was not a positive number.
//
// It has three jobs, and a guard that misses any of them is not a guard:
//   1. it sees a planted case - the scan is not blind;
//   2. it does not see the engineering guides, which are full of "not" and are
//      not notes about inputs - the scan is not a tripwire on every sentence;
//   3. the tree's own list only shrinks: the entries below are the ones still
//      standing, each named, and a new one fails here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'entered_zero_scan.dart';

/// The places the scan still finds, as `file<TAB>message`. Each one is a note
/// to be reworded or a guard to be made to print the number it tested. The list
/// only shrinks.
const List<String> _standing = <String>[
  'engine/design/beam/panelled_beams.dart	a span is missing',
  'engine/design/column/circular_column.dart	the concrete grade, the steel grade or the diameter is missing, so the section has no capacity to compare',
  'engine/design/foundation/combined_footing_engine.dart	not computed: D_total, the dead over every column, is not entered',
  'engine/design/frame/joint_shear.dart	الذراع المستخدم في صيغة ⁦Qju⁩ مش محدد: نص الصيغة مش عندي، ',
  'engine/design/layout/layout_engine.dart	Concrete grade fcu is missing.',
  'engine/design/layout/layout_engine.dart	Live load is missing.',
  'engine/design/layout/layout_engine.dart	Slab thickness is missing.',
  'engine/design/layout/layout_engine.dart	Steel grade fy is missing.',
  'engine/design/quantities/concrete_quantities.dart	the slab thickness is not set',
  'engine/design/slab/ribbed_slab.dart	aggregate is not entered for this panel, and 7-3-3-1 item ب p.7-6 ',
  'engine/design/slab/slab_ribbed_for_model.dart	the topping bar is not entered on the slab page',
  // Both were in the tree before this guard was written, measured on its own
  // base a6d4c9dd4, so they are named here rather than left to fail the run.
  'plate_kernel/bridge/plate_bridge.dart	ارتفاع الدور مش مدخل، فمفيش سلم يتصمم',
];

/// Every note behind a comparison, with the absent-field filter dropped. Frozen
/// so that a note about a *result* cannot quietly become a note about an input:
/// the list only shrinks.
List<String> _looseBaseline() => File('test/l10n/entered_zero_loose_baseline.tsv')
    .readAsLinesSync()
    .where((String l) => l.trim().isNotEmpty)
    .toSet()
    .toList();

void main() {
  test('the scan sees a planted case', () {
    const String source = '''
void f(double x) {
  if (x <= 0) {
    note = 'the cover is not entered';
  }
}
''';
    final List<EnteredZeroHit> hits = scanSource('planted.dart', source);
    expect(hits, hasLength(1));
    expect(hits.single.message, contains('not entered'));
  });

  test('a note that prints the number it tested is not a hit', () {
    const String source = '''
void f(double x) {
  if (x <= 0) {
    note = 'the cover is entered as \${x.toStringAsFixed(0)} mm: it has to be above zero';
  }
}
''';
    expect(scanSource('fixed.dart', source), isEmpty);
  });

  test('a sentence that names a different test is a hit', () {
    // The fix wording is "missing or not above zero", which is `<= 0`. Beside
    // `< 0` it claims a test the code did not make, so the guard reads the
    // operator, not just the words.
    const String same = """
void f(double x) {
  if (x <= 0) {
    note = 'the cover is missing or not above zero';
  }
}
""";
    const String other = """
void f(double x) {
  if (x < 0) {
    note = 'the cover is missing or not above zero';
  }
}
""";
    expect(scanSource('same.dart', same), isEmpty);
    expect(scanSource('other.dart', other), hasLength(1));
  });

  test('the engineering guides are not notes about inputs', () {
    final List<EnteredZeroHit> hits = scanEnteredZero('lib');
    expect(
      hits.where((EnteredZeroHit h) => h.file.endsWith('wall_guide.dart')),
      isEmpty,
      reason: 'the guide prints clauses, not verdicts about a field',
    );
  });

  test('the loose list is frozen: no note becomes a claim about an input', () {
    final List<EnteredZeroHit> loose = scanEnteredZero('lib', strict: false);
    final Set<String> baseline = _looseBaseline().toSet();
    // The same note can stand twice in one file; the baseline counts places
    // once, so the comparison is on the set.
    final Set<String> foundSet = <String>{
      for (final EnteredZeroHit h in loose)
        '${h.file.split('lib/').last}\t${h.message}',
    };
    final List<String> found = foundSet.toList();
    final List<String> fresh = <String>[
      for (final String f in found)
        if (!baseline.contains(f)) f,
    ];
    expect(fresh, isEmpty,
        reason: 'a note behind a comparison that the frozen list does not hold:\n'
            '${fresh.join('\n')}');
    expect(found.length, lessThanOrEqualTo(baseline.length),
        reason: 'the frozen list only shrinks: ${found.length} found, '
            '${baseline.length} frozen');
  });

  test('the list of notes still standing only shrinks', () {
    final List<EnteredZeroHit> hits = scanEnteredZero('lib');
    final List<String> found = <String>[
      for (final EnteredZeroHit h in hits)
        '${h.file.split('lib/').last}\t${h.message}',
    ];
    final List<String> fresh = <String>[
      for (final String f in found)
        if (!_standing.contains(f)) f,
    ];
    expect(
      fresh,
      isEmpty,
      reason: 'these notes name a cause their guard did not test, and are not '
          'on the list:\n${fresh.join('\n')}',
    );
    expect(
      found.length,
      lessThanOrEqualTo(_standing.length),
      reason: 'the list only shrinks: ${found.length} found, '
          '${_standing.length} listed',
    );
  });
}
