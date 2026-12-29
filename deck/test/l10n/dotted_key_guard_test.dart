// The two sides of a dotted key.
//
// A sentence key carries its English in the key itself, so `tr` can return the
// key on an English page and be right. A dotted key is an address, not a
// sentence: `beams.no_panel` has no words in it. `tr` therefore looks a dotted
// key up in the English map, and a dotted key that is in one map and not the
// other prints the address to a reader on that page.
//
// This is the guard the comment on the English map names.
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

// A dotted key is an address: `beams.no_panel`, letters and dots, no spaces.
// A sentence key carries its own English and its full stops, so a predicate
// that reads any full stop as a dot reports four hundred sentences as
// addresses, and a guard that cries wolf is one people learn to skip.
final RegExp _address = RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$');

bool _dotted(String k) => _address.hasMatch(k);

/// The dotted keys the Arabic map carries and the English map does not.
///
/// Fifteen addresses, each a sentence the app shows in Arabic and shows as
/// an address in English. They are debt, not a design: each needs its
/// English written, and until it is, the guard's job is to stop the debt
/// growing silently. The size is pinned the way the clause guards pin
/// theirs: a new address fails, and so does an entry that has since been
/// given its English.
const int kArabicOnlySize = 15;

const Set<String> kArabicOnly = <String>{
  'columns.missing.barDia',
  'columns.missing.beamDepth',
  'columns.missing.hGround',
  'columns.missing.hTypical',
  'footings.skipped.noColumns',
  'model.loadConflict',
  'model.loadsMissing',
  'seismic.need.driftFixed',
  'seismic.need.flatSlab',
  'slab.cover.bothLegs',
  'slab.cover.chainNotResolved',
  'slab.cover.durabilityNotSet',
  'slab.cover.durabilityRequirement',
  'slab.cover.fireRequirement',
  'slab.cover.oneLegUnknown',
};

void main() {
  test('every dotted key in the Arabic map has its English', () {
    final Set<String> ar = arabicKeys.where(_dotted).toSet();
    final Set<String> en = englishKeys.where(_dotted).toSet();
    final List<String> missing =
        ar.difference(en).difference(kArabicOnly).toList()..sort();
    expect(missing, isEmpty,
        reason: 'a dotted key with Arabic and no English prints its address on '
            'an English page:\n${missing.take(20).join('\n')}');
    expect(kArabicOnly.length, kArabicOnlySize,
        reason: 'the known list changed size; pin it with it');
    final List<String> stale =
        kArabicOnly.difference(ar.difference(en)).toList()..sort();
    expect(stale, isEmpty,
        reason: 'these now have their English and belong off the known list:\n'
            '${stale.join('\n')}');
  });

  test('every dotted key in the English map has its Arabic', () {
    final Set<String> ar = arabicKeys.where(_dotted).toSet();
    final Set<String> en = englishKeys.where(_dotted).toSet();
    final List<String> missing = en.difference(ar).toList()..sort();
    expect(missing, isEmpty,
        reason: 'a dotted key with English and no Arabic prints its address on '
            'an Arabic page:\n${missing.take(20).join('\n')}');
  });
}
