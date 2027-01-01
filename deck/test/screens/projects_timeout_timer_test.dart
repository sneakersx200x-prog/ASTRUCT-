// A page closed while the list is still being read leaves nothing behind.
//
// The timeout was `Future.timeout`, which keeps a Timer of its own that nothing
// cancels when the page goes: the run that opened the projects page and closed
// it before the list arrived ended with
// `A Timer is still pending even after the widget tree was disposed`.
//
// The assertion at the end of this test is the framework's own: a testWidgets
// that finishes with a timer pending fails, so the test fails exactly when the
// defect is back. There is nothing to assert by hand - the defect is a timer
// that outlives the tree, and the harness is the one that can see it.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/projects_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

/// A store whose list never answers: the file system that hung, without a
/// device.
class _HangingStore extends ProjectStore {
  @override
  Future<List<Project>> list() => Completer<List<Project>>().future;
}

Widget _page(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('closing the page before the list arrives leaves no timer', (
    WidgetTester tester,
  ) async {
    final AppState state = AppState(
      isAr: false,
      webFonts: false,
      store: _HangingStore(),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      _page(
        state,
        // Long, so the page is closed long before the timer would fire: the
        // defect was the timer, not the wait.
        const ProjectsScreen(listTimeout: Duration(seconds: 30)),
      ),
    );
    await tester.pump();
    expect(
      find.byType(CircularProgressIndicator),
      findsWidgets,
      reason: 'the page is not reading the list, so no timer was armed',
    );

    // The page goes while the read is still out.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(
      find.byType(CircularProgressIndicator),
      findsNothing,
      reason: 'the page is still on screen after it was replaced',
    );
  });
}
