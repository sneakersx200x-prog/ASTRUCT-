// The registry is the only place a storage key is named.
//
// Every call that writes a value into the project, or reads one out of it,
// passes a module and a key. Written as two strings at the call site, a key
// is a name nothing checks: the reader of a renamed key gets null, the design
// falls back to its default, and the screen still shows the number he typed.
// The registry (lib/engine/input/project/storage_keys.dart) gives every key
// one constant, and
// this test is what keeps the two sides of the file in step.
//
// It fails when:
//   - a call site uses a literal module/key pair the registry does not declare,
//   - the registry declares the same pair twice,
//   - a key becomes unpaired (no writer, or no reader) and is not in the list
//     below with the reason it cannot be seen statically.
import 'dart:io';

import 'package:astruct/engine/input/project/storage_keys.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keys whose other side goes through a variable and cannot be seen here.
///
/// `p.setValue(kSoilModule, key, value)` writes any soil key, and
/// `p.modules['slab']?[key]` reads any slab key, so the literal scan finds one
/// side only. A key may sit here until the variable call sites take their keys
/// from [StorageKey] too; it may not join this list to silence a real miss.
/// How many keys are declared unpaired above. The number may only go down:
/// a key that gains its other side leaves the list, and a key that arrives
/// unpaired needs its own line and this number raised - which is the point.
const int kUnpairedCount = 35;

const Set<String> kUnpaired = <String>{
  'beam/clearSpacing',
  'column/alphaBottom',
  'column/alphaTop',
  'cover/aggregateSize',
  'cover/beam',
  'cover/beamPlaster',
  'cover/column',
  'cover/columnPlaster',
  'cover/durability',
  'cover/footingPlaster',
  'cover/prestressed',
  'cover/slabPlaster',
  'loads/wallHeightM',
  'loads/wallKnm2',
  'meta/client',
  'model/braceConditions',
  'model/columnBraceX',
  'model/columnBraceY',
  'model/roofTanSlope',
  'pileCap/aggregate',
  'pileCap/pileCount',
  'pileCap/thickness',
  'slab/barDia',
  'slab/sustainedLiveFraction',
  'slab/tensionZoneEnd',
  'walls/cbd',
  'walls/dc',
  'walls/design',
  'walls/horizontalBarMm',
  'walls/horizontalSpacingMm',
  'walls/ka',
  'walls/loads',
  'walls/rhoPct',
  'walls/verticalBarMm',
  'walls/verticalSpacingMm',
};

/// `setValue('module', 'key'` / `writeValue('module', 'key'` / `clear(...)`.
final RegExp _write = RegExp(
  r"""(?:setValue|writeValue|clear)\s*\(\s*'([^']+)'\s*,\s*'([^']+)'""",
);

/// A read: `value('module', 'key'`, `maybeNumber('module', 'key'` and the rest.
final RegExp _read = RegExp(
  r"""(?:maybeNumber|maybeBool|maybeString|numbers|number|strings|has|value)"""
  r"""\s*(?:<[^()]*>)?\s*\(\s*'([^']+)'\s*,\s*'([^']+)'""",
);

/// `project.modules['module']?['key']` - the direct map read.
final RegExp _direct = RegExp(
  r"""modules\s*\[\s*'([^']+)'\s*\]\s*\??\s*\[\s*'([^']+)'\s*\]""",
);

/// Every (module, key) pair a literal call site names, with where it was seen.
Map<String, List<String>> _pairs(String path, String source, RegExp re, String side) {
  final Map<String, List<String>> out = <String, List<String>>{};
  for (final RegExpMatch m in re.allMatches(source)) {
    // An interpolated name ('cover/${member}PlasterType') is not a literal key:
    // which key it is depends on the member, and the member has its own entries.
    if (m.group(1)!.contains(r'$') || m.group(2)!.contains(r'$')) continue;
    final String pair = '${m.group(1)}/${m.group(2)}';
    final int line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
    (out[pair] ??= <String>[]).add('$path:$line ($side)');
  }
  return out;
}

void main() {
  final Map<String, List<String>> writers = <String, List<String>>{};
  final Map<String, List<String>> readers = <String, List<String>>{};
  for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    if (e.path.endsWith('project/storage_keys.dart')) continue;
    final String source = e.readAsStringSync();
    _pairs(e.path, source, _write, 'write').forEach((String k, List<String> v) {
      (writers[k] ??= <String>[]).addAll(v);
    });
    _pairs(e.path, source, _read, 'read').forEach((String k, List<String> v) {
      (readers[k] ??= <String>[]).addAll(v);
    });
    _pairs(e.path, source, _direct, 'read').forEach((String k, List<String> v) {
      (readers[k] ??= <String>[]).addAll(v);
    });
  }

  test('every key a call site names is declared in the registry', () {
    final List<String> offenders = <String>[];
    for (final String pair in <String>{...writers.keys, ...readers.keys}) {
      final List<String> slash = pair.split('/');
      if (StorageKey.of(slash[0], slash[1]) == null) {
        final List<String> where = <String>[...?writers[pair], ...?readers[pair]];
        offenders.add('$pair is not in StorageKey - ${where.take(3).join(', ')}');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('the registry declares no pair twice', () {
    final Map<String, int> seen = <String, int>{};
    for (final StorageKey k in StorageKey.values) {
      seen['${k.module}/${k.storedAs}'] = (seen['${k.module}/${k.storedAs}'] ?? 0) + 1;
    }
    final List<String> dupes = <String>[
      for (final MapEntry<String, int> e in seen.entries)
        if (e.value > 1) '${e.key} declared ${e.value} times',
    ];
    expect(dupes, isEmpty, reason: dupes.join('\n'));
  });

  test('the number of declared-unpaired keys may only go down', () {
    expect(kUnpaired.length, kUnpairedCount,
        reason: 'kUnpaired has ${kUnpaired.length} keys, kUnpairedCount says '
            '$kUnpairedCount. A key that gained its other side should leave the '
            'list and this number should fall; a new unpaired key needs a reason.');
  });

  test('a key with no writer or no reader is named here, and only those', () {
    final Set<String> found = <String>{
      for (final String pair in writers.keys) if (!readers.containsKey(pair)) pair,
      for (final String pair in readers.keys) if (!writers.containsKey(pair)) pair,
    };
    expect(found.difference(kUnpaired), isEmpty,
        reason: 'unpaired and not declared: ${found.difference(kUnpaired).join(', ')}');
    expect(kUnpaired.difference(found), isEmpty,
        reason: 'declared unpaired but both sides exist now: '
            '${kUnpaired.difference(found).join(', ')}');
  });
}
