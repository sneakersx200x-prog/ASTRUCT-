// A zero on a bill is a claim: "this building has no steel".
//
// When the members were never designed the sum over them is zero, and the card
// printed 0.00 t with a note underneath - a measurement that did not happen,
// printed as one. A section with nothing measured has no total, and the card
// says "not computed" instead of a figure. When some members were measured the
// figure is their sum and the card says how many of how many it is.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Future<AppState> _open({required bool withLoads}) async {
  final Directory dir = Directory.systemTemp.createTempSync('billzero');
  final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: IoProjectFiles(dir)));
  final (p, _) = await state.createProject(
    'مبنى',
    xSpans: <double>[5, 5],
    ySpans: <double>[6],
    floors: 2,
    storeyHeightM: 3.1,
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: 0.14,
  );
  for (final MapEntry<String, double> v in <String, double>{
    'fcu': 30, 'fy': 420, 'cover': 25, 'barDia': 12, 'thickness': 140,
    'spanM': 5, 'otherSpanM': 6, 'wu': 12.5, 'shortContinuity': 0,
    'longContinuity': 0, 'wDead': 9.0, 'wLive': 2.0}.entries) {
    p.put(StorageKey.of('slab', v.key)!,  v.value);
  }
  if (withLoads) {
    for (final MapEntry<String, double> v in <String, double>{
      'gConc': 25, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
      'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5}.entries) {
      p.put(StorageKey.of('loads', v.key)!,  v.value);
    }
  }
  await state.store.save(p);
  return state;
}

ResultCard _card(ResultsData d, String id) =>
    d.cards.firstWhere((ResultCard c) => c.id == id);

void main() {
  test('with nothing designed the steel card has no figure, not a zero',
      () async {
    final AppState state = await _open(withLoads: false);
    addTearDown(state.dispose);
    final ResultsData data = ResultsData.read(state);
    final ResultCard steel = _card(data, 'steel');
    expect(steel.value, isNull,
        reason: 'no member was designed, so there is no steel total to print');
    expect(steel.computed, isFalse);
    expect(steel.valueText, isNot('0.00'));
    final ResultCard concrete = _card(data, 'concrete');
    expect(concrete.valueText, isNot('0.000'));
  });

  test('with the loads entered the same card carries a real tonnage', () async {
    final AppState state = await _open(withLoads: true);
    addTearDown(state.dispose);
    final ResultsData data = ResultsData.read(state);
    final ResultCard steel = _card(data, 'steel');
    expect(steel.value, isNotNull,
        reason: 'the beams were designed on the loads, so the steel is a number');
    expect(steel.value! > 0, isTrue);
    expect(steel.valueText, isNot('0.00'));
  });
}
