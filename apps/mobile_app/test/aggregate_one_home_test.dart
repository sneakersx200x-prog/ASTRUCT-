// The aggregate has one home, and one writer per key.
//
// The nominal maximum size and the code's aggregate type were written from four
// places, and the cover card kept its own copy of both under `cover/`: the type
// set on the aggregate screen never reached the fire cover the cover card
// computes, and the size typed on the cover card never reached the aggregate
// checks. Two homes, two answers, and both screens certain.
//
// The home is the `aggregate` module. These tests hold the cover card and the
// iso picker to it, keep an old project's own copy readable, and check that
// nothing outside `aggregate_writer.dart` writes those keys.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/aggregate_engine.dart';
import 'package:astruct/aggregate_writer.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/cover_writer.dart';
import 'package:astruct/project_store.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('aggregate-home-test');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = AppState.instance.startProjectIfNone(
      'aggregate home',
    );
    // The fire cover is read at a period, and a project with none gets 0: the
    // cover card cannot claim a fire minimum it has no period for. These tests
    // are about the two-hour row - the one where a siliceous slab asks 30 mm -
    // so the period is set here once, instead of the number being asserted
    // against a project that never named one.
    AppState.instance.touch('cover', 'fireHours', 2);
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    AppState.instance.project = null;
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Object? stored(String key) =>
      AppState.instance.project!.value<Object?>('aggregate', key);

  test('the type chosen on the cover card is the aggregate module type', () {
    final covers = coverInputsFromAppState();
    writeCoverInputs(
      covers.withGeometry(aggregate: AggregateType.siliceous),
      only: {'aggregate'},
    );

    expect(stored('kind'), 'siliceous');
    expect(stored('kindConfirmed'), 'true');
    // The cover requirement follows the type, which is the point of one home:
    // at two hours a siliceous slab asks 30 mm where the others ask 25.
    expect(coverInputsFromAppState().slab.fireMinimumMm, 30);
    expect(
      AppState.instance.project!.value<String>('cover', 'aggregate'),
      isNull,
    );
  });

  test("an old project's own copy is still read", () {
    // A project saved before the two were one key.
    AppState.instance.touch('cover', 'aggregate', 'siliceous');

    expect(coverInputsFromAppState().aggregate, AggregateType.siliceous);
    expect(coverInputsFromAppState().slab.fireMinimumMm, 30);
  });

  test('the size typed on the cover card lands in the aggregate module', () {
    writeCoverInputs(
      coverInputsFromAppState().withGeometry(aggregateSizeMm: 25),
      only: {'aggregateSize'},
    );

    expect(stored('nominalMaxMm'), 25);
    expect(stored('sizeConfirmed'), 'true');
    expect(coverInputsFromAppState().aggregateSizeMm, 25);
    expect(
      AppState.instance.project!.value<String>('cover', 'aggregateSize'),
      isNull,
    );
  });

  test('the iso picker confirms a size only when the size changed', () {
    AppState.instance.touch('aggregate', 'nominalMaxMm', 20.0);
    writeAggregateMarket(MarketAggregate.crushedStone);

    final unchanged = writeAggregateIso(
      sizeMm: 20,
      market: MarketAggregate.crushedStone,
    );
    expect(unchanged, isEmpty);
    expect(stored('sizeConfirmed'), isNull);

    final changed = writeAggregateIso(
      sizeMm: 25,
      market: MarketAggregate.crushedStone,
    );
    expect(changed, {'nominalMaxMm'});
    expect(stored('sizeConfirmed'), 'true');
  });

  test(
    'the iso picker leaves a confirmed kind alone when the market is the same',
    () {
      AppState.instance.touch('aggregate', 'market', 'crushedStone');
      AppState.instance.touch('aggregate', 'kind', 'mediumWeight');
      AppState.instance.touch('aggregate', 'kindConfirmed', 'true');

      writeAggregateIso(sizeMm: 20, market: MarketAggregate.crushedStone);

      expect(stored('kind'), 'mediumWeight');
      expect(stored('kindConfirmed'), 'true');
    },
  );

  test('nothing outside aggregate_writer.dart writes the aggregate keys', () {
    final offenders = <String>[];
    for (final f
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      if (f.path.endsWith('aggregate_writer.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        // The four keys this commit gives one home: the size, its
        // confirmation, the market, and the code type with its confirmation.
        if (RegExp(
          r"touch\(\s*'aggregate',\s*'(nominalMaxMm|sizeConfirmed|market|kind|kindConfirmed)'",
        ).hasMatch(lines[i])) {
          offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'the aggregate keys are written by aggregate_writer.dart only: '
          '${offenders.join(' | ')}',
    );
  });
}
