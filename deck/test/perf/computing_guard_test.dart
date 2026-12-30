// Every screen, opened while the design is still being computed, and the same
// screens after that design failed.
//
// The gate is held open by the test, so the computing state is really seen -
// a guard that walks screens after the answer has landed proves nothing about
// the state it is named for.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

List<String> _ids() {
  final Set<String> ids = <String>{};
  for (final NavGroup g in Nav.groups) {
    for (final NavItem i in g.items) {
      ids.add(i.id);
    }
  }
  return ids.toList()..sort();
}

Future<AppState> _open(WidgetTester tester, {required bool fail}) async {
  // A gate left uncompleted would hang the next test's every route; the state
  // that owns it is disposed by the caller's tearDown.
  final AppState s = AppState(webFonts: false, isAr: true, computeOffMain: true)
    ..debugDesignGate = Completer<void>()
    ..debugDesignFailure = fail
    ..openProject(referenceProject(name: 'reference'))
    ..navId = 'dashboard';
  addTearDown(s.dispose);
  await tester.pumpWidget(AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: const AppShell(),
    ),
  ));
  await tester.pump();
  return s;
}

void main() {
  testWidgets('every screen opens in the computing state and none throws',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final AppState s = await _open(tester, fail: false);
    final List<String> broken = <String>[];
    int sawComputing = 0;
    for (final String id in _ids()) {
      // ignore: avoid_print
      print('GUARD route=$id');
      s.setNav(id);
      await tester.pump();
      if (s.computing) sawComputing++;
      final Object? e = tester.takeException();
      if (e != null) broken.add('$id: $e');
    }
    // ignore: avoid_print
    print('GUARD routes=${_ids().length} sawComputing=$sawComputing broken=${broken.length}');
    expect(broken, isEmpty);
    // The whole point: the screens were opened while the design was running.
    expect(sawComputing, greaterThan(0));

    // And the answer still arrives once the gate opens.
    s.debugDesignGate!.complete();
    await tester.runAsync(() async {
      int waited = 0;
      while (s.computing && waited < 60000) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        waited += 10;
      }
    });
    await tester.pump();
    expect(s.computing, isFalse);
    expect(s.reading(), isNotNull);
    // ignore: avoid_print
    print('GUARD answered=${s.reading() != null} error=${s.lastDesignError}');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('a design that throws leaves the computing state, not a wait',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final AppState s = await _open(tester, fail: true);
    s.debugDesignGate!.complete();
    await tester.runAsync(() async {
      int waited = 0;
      while (s.computing && waited < 60000) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        waited += 10;
      }
    });
    await tester.pump();
    // ignore: avoid_print
    print('FAILPATH computing=${s.computing} error=${s.lastDesignError}');
    expect(s.computing, isFalse, reason: 'a failed design must not wait for ever');
    expect(s.lastDesignError, isNotNull);
    expect(s.reading(), isNull);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
