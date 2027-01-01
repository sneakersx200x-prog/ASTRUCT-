// What the projects screen does when the list never arrives.
//
// The screen had no timeout and no catch: a store whose list threw or never
// finished left `_loading` true, and it spun for ever under «Reading the
// projects from the files». A screen that is waiting and a screen that is stuck
// looked the same, and nothing on it said which one it was.
//
// The timeout is a parameter of the widget, so this test measures the failure
// with fifty milliseconds instead of waiting five real seconds for a number
// nobody typed.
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
  testWidgets('a list that never arrives says so, and offers to read again', (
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
        const ProjectsScreen(listTimeout: Duration(milliseconds: 50)),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsWidgets,
        reason: 'the screen does not say it is reading the projects');

    await tester.pump(const Duration(milliseconds: 80));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing,
        reason: 'the spinner is still turning after the list was given up on');
    expect(find.text('The projects could not be read'), findsOneWidget,
        reason: 'the screen gave up on the list without saying so');
    expect(find.text('Try again'), findsOneWidget,
        reason: 'the failure is on screen with no way to read the list again');
  });
}
