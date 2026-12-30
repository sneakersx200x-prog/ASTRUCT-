// The registry is the only place a storage key is named.
//
// Every write into the project and every read out of it goes through a
// StorageKey: put, take, get, numberAt, numberOr, numbersAt, boolAt,
// stringsAt, holds. Written as two strings at the call site a key is a name
// nothing checks - the reader of a renamed key gets null, the design falls
// back to its default, and the screen still shows the number he typed.
//
// This test fails when:
//   - a call site still names a module and a key as two literal strings,
//   - the registry declares the same pair twice,
//   - a key has a writer and no reader, or the other way, and is not listed
//     below with the reason its other side cannot be seen here.
import 'dart:io';

import 'package:astruct/engine/input/project/storage_keys.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keys whose other side still goes through a variable.
///
/// The list is the scan's answer at this commit, not a hand-kept guess: it had
/// drifted 25 keys behind the tree, so the pairing test was red and the count
/// rule was measuring a shape that no longer existed. It was recomputed from
/// lib/ here. From this commit on the rule holds again: a key that gains its
/// other side leaves the list, and a new unpaired key has to raise the count in
/// the same commit.
///
/// `setSoilNumber(p, key, v)` writes any soil key and `p.modules['slab']?[key]`
/// reads any slab key, so the constant scan finds one side only. A key may sit
/// here until those call sites take their keys from [StorageKey] too; it may
/// not join this list to silence a real miss.
const Set<String> kUnpaired = <String>{
  'beamClearSpacing',
  'columnAlphaBottom',
  'columnAlphaTop',
  'columnsB',
  'columnsFcu',
  'columnsFy',
  'columnsH',
  'coverAggregateSize',
  'coverBeam',
  'coverBeamPlaster',
  'coverColumn',
  'coverColumnPlaster',
  'coverDurabilityCondition',
  'coverFootingPlaster',
  'coverPrestressed',
  'coverSlabPlaster',
  'footingsFoundingDepth',
  'footingsQAllow',
  'footingsSoilDensity',
  'geotechFoundingDepth',
  'geotechGroundLevel',
  'geotechSoilKind',
  'loadsWallHeightM',
  'loadsWallKnm2',
  'metaMaterialsSeen',
  'modelBeams',
  'modelBraceConditions',
  'modelColumnBraceX',
  'modelColumnBraceY',
  'modelColumns',
  'modelRoofTanSlope',
  'pileCapCover',
  'pileCapPileCount',
  'pileCapThickness',
  'planItems',
  'seismicFramesInDirection',
  'slabBarDia',
  'slabContinuity',
  'slabCover',
  'slabOtherSpanM',
  'slabShortContinuity',
  'slabSpanM',
  'slabSustainedLiveFraction',
  'slabTensionZoneEnd',
  'slabThickness',
  'slabWu',
  'soilBearing',
  'soilFoundingDepth',
  'soilUnitWeight',
  'stairLandingSupport',
  'wallsCbd',
  'wallsDc',
  'wallsHorizontalBarMm',
  'wallsHorizontalSpacingMm',
  'wallsKa',
  'wallsOpenings',
  'wallsRhoPct',
  'wallsRows',
  'wallsVerticalBarMm',
  'wallsVerticalSpacingMm',
  'windInput',
};

/// How many keys are declared unpaired above. The number may only go down:
/// a key that gains its other side leaves the list and this number falls, and
/// a new unpaired key has to raise it in the same commit.
const int kUnpairedCount = 61;

/// `put(StorageKey.x` / `take(StorageKey.x` - a write.
final RegExp _write = RegExp(r'\.(?:put|take)\(\s*StorageKey\.(\w+)');

/// `numberAt(StorageKey.x` and the rest of the read family.
final RegExp _read = RegExp(
  r'\.(?:numberAt|numberOr|numbersAt|boolAt|stringsAt|holds)\(\s*StorageKey\.(\w+)',
);

/// `get<T>(StorageKey.x` - a read through the generic door.
final RegExp _get = RegExp(r'\.get<[^>]*(?:<[^>]*>)?[^>]*>\(\s*StorageKey\.(\w+)');

/// A module and a key still spelled as two strings at a call site.
final RegExp _literalWrite = RegExp(
  r"""\.(?:setValue|writeValue)\(\s*'([^']+)'\s*,\s*'([^']+)'""",
);
final RegExp _literalRead = RegExp(
  r"""\.(?:value|number|numbers|maybeNumber|maybeBool|strings|has)"""
  r"""\s*(?:<[^()]*>)?\s*\(\s*'([^']+)'\s*,\s*'([^']+)'""",
);

void main() {
  final Set<String> writers = <String>{};
  final Set<String> readers = <String>{};
  final List<String> literals = <String>[];
  for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    if (e.path.endsWith('project/storage_keys.dart')) continue;
    final String source = e.readAsStringSync();
    for (final RegExpMatch m in _write.allMatches(source)) {
      writers.add(m.group(1)!);
    }
    for (final RegExpMatch m in _read.allMatches(source)) {
      readers.add(m.group(1)!);
    }
    for (final RegExpMatch m in _get.allMatches(source)) {
      readers.add(m.group(1)!);
    }
    for (final RegExpMatch m in _literalWrite.allMatches(source)) {
      literals.add('${e.path} writes ${m.group(1)}/${m.group(2)}');
    }
    for (final RegExpMatch m in _literalRead.allMatches(source)) {
      // A name built out of a variable is still a pair, and skipping it is a
      // hole in the shape of the skip: the four cover/*PlasterType keys were
      // never declared because the plaster row builds its key from the member
      // and this line used to `continue`. A built pair fails here now.
      if (m.group(1)!.contains(r'$') || m.group(2)!.contains(r'$')) {
        literals.add('${e.path} builds ${m.group(0)}');
      } else {
        literals.add('${e.path} reads ${m.group(1)}/${m.group(2)}');
      }
    }
  }

  test('no call site names a module and a key as two strings', () {
    expect(literals, isEmpty,
        reason: 'a storage key spelled at the call site is a name nothing '
            'checks:\n${literals.take(20).join('\n')}');
  });

  test('every constant a call site uses is declared', () {
    final Set<String> declared = <String>{
      for (final StorageKey k in StorageKey.values) k.name,
    };
    // `StorageKey.of` is the factory that builds a key from a name, not a
    // constant: a call site that resolves its key at run time matches the
    // write/read patterns above as if `of` were the key. The names it builds
    // are checked by the test below, which is the only place they can be.
    final Set<String> unknown = <String>{...writers, ...readers}
      ..remove('of')
      ..removeAll(declared);
    expect(unknown, isEmpty, reason: 'not in StorageKey: ${unknown.join(', ')}');
  });

  test('the registry declares no pair twice', () {
    final Map<String, int> seen = <String, int>{};
    for (final StorageKey k in StorageKey.values) {
      final String pair = '${k.module}/${k.storedAs}';
      seen[pair] = (seen[pair] ?? 0) + 1;
    }
    final List<String> dupes = <String>[
      for (final MapEntry<String, int> e in seen.entries)
        if (e.value > 1) '${e.key} declared ${e.value} times',
    ];
    expect(dupes, isEmpty, reason: dupes.join('\n'));
  });

  test('the number of declared-unpaired keys may only go down', () {
    expect(kUnpaired.length, kUnpairedCount,
        reason: 'kUnpaired has ${kUnpaired.length}, kUnpairedCount says '
            '$kUnpairedCount. A key that gained its other side should leave '
            'the list and the number should fall; a new unpaired key needs a '
            'reason.');
  });

  test('a key with no writer or no reader is named here, and only those', () {
    final Set<String> found = <String>{
      for (final String n in writers) if (!readers.contains(n)) n,
      for (final String n in readers) if (!writers.contains(n)) n,
    };
    expect(found.difference(kUnpaired), isEmpty,
        reason: 'unpaired and not declared: '
            '${found.difference(kUnpaired).join(', ')}');
    expect(kUnpaired.difference(found), isEmpty,
        reason: 'declared unpaired but both sides exist now: '
            '${kUnpaired.difference(found).join(', ')}');
  });

  // The names the inputs screen builds instead of writing them out: the
  // plaster row makes one key per member by gluing the member onto the name,
  // so no literal scan sees the pair. These four were missing from the
  // registry, and once the String door shut, StorageKey.of returned null and
  // the `!` threw the moment the plaster card was built: the whole inputs
  // screen came up empty. A name a screen builds is still a name the registry
  // has to hold.
  test('the names a screen builds from a member are declared', () {
    const List<String> members = <String>['slab', 'beam', 'column', 'footing'];
    final List<String> missing = <String>[
      for (final String m in members)
        for (final String suffix in <String>['Plaster', 'PlasterType'])
          if (StorageKey.of('cover', '$m$suffix') == null) 'cover/$m$suffix',
    ];
    expect(missing, isEmpty,
        reason: 'the screen builds these and the registry does not declare '
            'them: ${missing.join(', ')}');
  });
}
