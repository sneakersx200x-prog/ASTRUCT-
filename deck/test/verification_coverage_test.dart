// How much of the verification tab the deck can actually back today.
//
// The tab is a list of checks per element, and a check the engine does not
// produce is a row in the report with nothing behind it. This test holds the
// coverage as data: every row in the spec is either paired with a row its
// engine emits, or named as a gap with the element it belongs to - and no row
// can quietly fall out of both lists.
//
// The pile cap is the first element wired end to end, so its pairing is checked
// against the engine itself and not only against the file it lives in.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/foundation/pile_cap_checks.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/check_text.dart';
import 'package:astruct/engine/results/source_ref.dart';

List<Map<String, dynamic>> _jsonList(String path) =>
    (jsonDecode(File(path).readAsStringSync()) as List<dynamic>)
        .cast<Map<String, dynamic>>();

Map<String, dynamic> _jsonMap(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  tearDown(clearLanguageOverride);
  slabsPairing();

  late List<Map<String, dynamic>> rows;
  late Map<String, dynamic> coverage;
  late PileCapResult cap;
  late Map<String, dynamic> capPaired;

  setUpAll(() {
    rows = _jsonList('specs/verification-rows.json');
    coverage = _jsonMap('specs/check-coverage.json');
    cap = designPileCap(
      const PileCapInput(
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 420, maxAggregateMm: 20),
    )!;
    capPaired = ((coverage['pile_caps'] as Map<String, dynamic>)['paired']
            as Map<String, dynamic>)
        .cast<String, dynamic>();
  });

  test('every spec row is either paired or named as a gap, exactly once', () {
    final List<String> bad = <String>[];
    final Map<String, List<String>> byElement = <String, List<String>>{};
    for (final Map<String, dynamic> r in rows) {
      // A row whose id repeats inside its element carries the group it belongs
      // to: three column groups each have an `axial`, and they are three rows.
      final String? group = r['group'] as String?;
      final String key = group == null ? r['id'] as String : '$group/${r['id']}';
      byElement.putIfAbsent(r['element'] as String, () => <String>[]).add(key);
    }
    expect(
      byElement.keys.toSet(),
      coverage.keys.toSet(),
      reason: 'the coverage file names a different set of elements than the spec',
    );
    for (final MapEntry<String, List<String>> e in byElement.entries) {
      final Map<String, dynamic> c = coverage[e.key] as Map<String, dynamic>;
      final Map<String, dynamic> paired =
          (c['paired'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      final List<String> unpaired =
          ((c['unpaired'] as List<dynamic>?) ?? <dynamic>[])
              .cast<String>();
      for (final String id in e.value) {
        final bool inPaired = paired.containsKey(id);
        final bool inUnpaired = unpaired.contains(id);
        if (inPaired == inUnpaired) {
          bad.add('${e.key}/$id: paired=$inPaired unpaired=$inUnpaired');
        }
      }
      for (final String id in <String>[...paired.keys, ...unpaired]) {
        if (!e.value.contains(id)) bad.add('${e.key}/$id: not a spec row');
      }
    }
    expect(bad, isEmpty, reason: bad.take(12).join('\n'));
  });

  test('every extra row the engine computes carries the clause it comes from',
      () {
    final List<String> bare = <String>[];
    for (final MapEntry<String, dynamic> e in coverage.entries) {
      final Map<String, dynamic> c = e.value as Map<String, dynamic>;
      final List<String> extra =
          ((c['extra'] as List<dynamic>?) ?? <dynamic>[]).cast<String>();
      final Map<String, dynamic> sources =
          (c['extraSources'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      for (final String name in extra) {
        final String? clause = sources[name] as String?;
        // A row the engine computes and the tab never showed is not a defect;
        // a row with no clause is. The clause or the page has to be on it.
        if (clause == null || !clause.contains('cl ') || !clause.contains('p.')) {
          bare.add('${e.key}: $name has no clause and page');
        }
      }
    }
    expect(bare, isEmpty, reason: bare.join('\n'));
  });

  test('every element names an engine file that exists', () {
    final List<String> missing = <String>[];
    for (final MapEntry<String, dynamic> e in coverage.entries) {
      final String? engine =
          (e.value as Map<String, dynamic>)['engine'] as String?;
      if (engine == null) {
        missing.add('${e.key}: no engine named');
        continue;
      }
      if (!File(engine).existsSync()) missing.add('${e.key}: $engine is absent');
    }
    expect(missing, isEmpty, reason: missing.join('\n'));
  });

  test('every paired row is a row the engine file actually emits', () {
    final List<String> fiction = <String>[];
    for (final MapEntry<String, dynamic> e in coverage.entries) {
      final Map<String, dynamic> c = e.value as Map<String, dynamic>;
      final String engine = c['engine'] as String;
      final String source = File(engine).readAsStringSync();
      final Map<String, dynamic> paired =
          (c['paired'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      for (final MapEntry<String, dynamic> p in paired.entries) {
        // The name as the engine writes it. A label built with an
        // interpolation is not a whole literal in the source, so the match is
        // on the text rather than on a quoted string: the pairing is the row's
        // own words, and a row whose words are not in the file is fiction.
        if (!source.contains(p.value as String)) {
          fiction.add('${e.key}/${p.key}: "$engine" never says "${p.value}"');
        }
      }
    }
    expect(fiction, isEmpty, reason: fiction.take(10).join('\n'));
  });

  group('the pile cap, wired end to end', () {
    test('the engine emits exactly the rows the spec pairs it with', () {
      final Set<String> emitted = cap.checks
          .map((CapCheck c) => c.name)
          .toSet();
      final Set<String> expected = <String>{
        ...capPaired.values.cast<String>(),
        ...((coverage['pile_caps'] as Map<String, dynamic>)['extra']
                as List<dynamic>)
            .cast<String>(),
      };
      expect(emitted.difference(expected), isEmpty, reason: 'emitted, not in the spec');
      expect(expected.difference(emitted), isEmpty, reason: 'in the spec, not emitted');
      expect(emitted, expected);
    });

    test('every paired row becomes a Check with a name, a clause and a page', () {
      for (final MapEntry<String, dynamic> p in capPaired.entries) {
        final Map<String, dynamic> spec = rows.firstWhere(
          (Map<String, dynamic> r) =>
              r['element'] == 'pile_caps' && r['id'] == p.key,
        );
        final CapCheck row = cap.checks.firstWhere(
          (CapCheck c) => c.name == p.value,
        );
        final Check check = checkOfCapRow(
          row,
          id: spec['id'] as String,
          elementId: spec['element'] as String,
          nameKey: spec['nameEn'] as String,
          source: SourceRef.code(
            spec['clause'] as String,
            page: spec['page'] as String,
          ),
          fillInEn: (spec['fillInEn'] as String?) ?? '',
        );

        expect(check.id, spec['id']);
        expect(check.elementId, 'pile_caps');
        final CheckText printed = CheckText.of(check);
        expect(printed.name, isNotEmpty, reason: p.key);
        expect(printed.value, isNotEmpty, reason: p.key);
        expect(printed.verdict, isNotEmpty, reason: p.key);
        expect(printed.source, contains(spec['clause'] as String),
            reason: p.key);
        if ((spec['page'] as String).isNotEmpty) {
          expect(printed.source, contains(spec['page'] as String),
              reason: p.key);
        }
        // The row's own words, not a pass written over a sentence that says
        // something else.
        if (row.verdict == CapVerdict.notComputed) {
          expect(check.verdict, CheckVerdict.notComputed);
          expect(printed.value, isNot('0'));
        }
      }
    });

    test('it has no gaps left, and the row it makes that the spec did not is '
        'recorded as an extra', () {
      final Map<String, dynamic> c = coverage['pile_caps'] as Map<String, dynamic>;
      expect((c['unpaired'] as List<dynamic>), isEmpty);
      final List<String> extra =
          ((c['extra'] as List<dynamic>?) ?? <dynamic>[]).cast<String>();
      expect(extra, isNotEmpty);
      for (final String name in extra) {
        // An extra is a check the deck makes; the 114 are ar6's inventory, so an
        // addition is recorded rather than folded into the count.
        expect(name, isNotEmpty);
        expect(rows.any((Map<String, dynamic> r) =>
            r['element'] == 'pile_caps' && r['nameEn'] == name), isFalse,
            reason: '$name is in the spec, so it is not an extra');
      }
    });
  });

  test('the count of wired elements is what the report says it is', () {
    final List<String> wired = <String>[];
    for (final MapEntry<String, dynamic> e in coverage.entries) {
      final Map<String, dynamic> c = e.value as Map<String, dynamic>;
      final Map<String, dynamic> paired =
          (c['paired'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      final int total = rows
          .where((Map<String, dynamic> r) => r['element'] == e.key)
          .length;
      if (paired.length == total && total > 0) wired.add(e.key);
    }
    // The elements whose every row is backed by their own engine. These numbers
    // are what a report quotes, and they change only with a pairing, never with
    // a sentence. The slabs are the third: four of their five pair, and the
    // fifth is the ceiling the engine does not make.
    expect(wired, <String>['pile_caps', 'slabs', 'columns']);
    final int pairedRows = coverage.values
        .map((dynamic c) =>
            ((c as Map<String, dynamic>)['paired'] as Map<String, dynamic>?)
                ?.length ??
            0)
        .fold<int>(0, (int a, int b) => a + b);
    expect(pairedRows, 37);
    expect(rows.length, 114);
  });
}

// The slab's four, against the engine that makes them.
//
// The label is the pairing key here because the slab engine's rows are its own
// `Computed` objects, not Checks: the spec names a row and the engine prints a
// label, and a pairing that does not find its label is a pairing that means
// nothing.
void slabsPairing() {
  test('every paired slab row is a row the engine makes', () {
    final Map<String, dynamic> coverage =
        jsonDecode(File('specs/check-coverage.json').readAsStringSync())
            as Map<String, dynamic>;
    final Map<String, dynamic> slabs =
        coverage['slabs'] as Map<String, dynamic>;
    final Map<String, dynamic> paired =
        slabs['paired'] as Map<String, dynamic>;
    expect(paired.length, 5);

    const SlabInputs inputs = SlabInputs(
      fcu: 30,
      fy: 400,
      cover: 20,
      barDiameter: 10,
      thickness: 140,
      durabilityCoverMm: 35,
    );
    final List<String> labels = inputs.results
        .map((Computed c) => c.label)
        .toList();
    for (final MapEntry<String, dynamic> e in paired.entries) {
      final String wanted = e.value as String;
      expect(
        labels.any((String l) => l.contains(wanted)),
        isTrue,
        reason: '${e.key}: no row in the engine prints "$wanted"',
      );
    }
    // The fifth paired itself when the engine started printing the ceiling it
    // had been clamping to: a clamp is not a row, and the row is what the tab
    // asks for.
    expect((slabs['unpaired'] as List<dynamic>), isEmpty);
  });
}
