// The bill's biggest reason is a way in, not a sentence.
//
// A pill that says «the columns have no stated ends — it holds back 7 lines»
// tells the engineer what is wrong and not where to fix it, and the field it
// waits for is two tabs away. The pill is tappable when this app knows the
// screen that owns the missing input, and it carries no chevron when it does
// not: a tap that lands on a page without the field is worse than no tap.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/results/bill_blockers.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

void main() {
  test('a cause with a screen points at that screen', () {
    expect(billTargetOf('the columns have no stated ends')?.navId, 'columns');
    expect(billTargetOf('the allowable bearing pressure is not entered')?.navId,
        'footings');
    expect(billTargetOf('the tie-beam design has not run')?.navId, 'tie_beams');
    expect(billTargetOf('the project has no pile cap')?.navId, 'pile_cap');
    expect(billTargetOf(kBeamDepthClause)?.navId, 'beams');
  });

  test('a cause with no screen gets no door, and no door is a wrong page', () {
    expect(billTargetOf('the project has entered no brick type'), isNull);
    for (final String cause in <String>[
      'the columns have no stated ends',
      'the allowable bearing pressure is not entered',
      'the tie-beam design has not run',
      'the project has no pile cap',
      kBeamDepthClause,
    ]) {
      expect(navIdRouted(billTargetOf(cause)!.navId), isTrue,
          reason: '$cause points at a page this build cannot open');
    }
  });

  testWidgets('the pill on the bill takes the reader to the column ends',
      (WidgetTester t) async {
    final Directory dir = Directory.systemTemp.createTempSync('billgo');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.view.physicalSize = const Size(390, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(
        isAr: true,
        themeMode: ThemeMode.light,
        webFonts: false,
        store: ProjectStore(files: IoProjectFiles(dir)));
    addTearDown(state.dispose);

    await t.runAsync(() async {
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
        'spanM': 5, 'otherSpanM': 6, 'wu': 12.5,
        'shortContinuity': 0, 'longContinuity': 0, 'wDead': 9.0, 'wLive': 2.0,
      }.entries) {
        p.put(StorageKey.of('slab', v.key)!,  v.value);
      }
      for (final MapEntry<String, double> v in <String, double>{
        'gConc': 25, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
        'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5,
      }.entries) {
        p.put(StorageKey.of('loads', v.key)!,  v.value);
      }
      await state.store.save(p);
    });

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const AppShell(),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));

    state.setNav('boq');
    await t.pump();
    for (int i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 20));
    }

    final Finder go = find.byKey(const ValueKey<String>('bill-blocker-go'));
    expect(go, findsOneWidget,
        reason: 'the bill has lines without a number, so the pill names a cause');
    await t.tap(go);
    await t.pump();
    expect(state.navId, 'columns',
        reason: 'the cause is the column ends, and the columns page holds them');
  });
}
