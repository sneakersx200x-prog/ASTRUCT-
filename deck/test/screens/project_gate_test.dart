// A page opened before a project exists reads one when it arrives.
//
// Both pages below closed a one-time gate before they looked for a project:
// `frame/portal_frame_screen` kept the app's own frame numbers, and
// `project_data/project_data_screen` kept an empty name in the field that edits
// the name. Neither ever read the project that arrived afterwards.
//
// These tests are the defect: they open the page with no project, open one, and
// require the page to change. On the code before the fix they fail - that is
// what makes them a guard rather than a description.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';
import 'package:astruct/screens/project_data/project_data_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    debugShowCheckedModeBanner: false,
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: Scaffold(body: child),
  ),
);

/// Every number the page is showing, as the fields hold it.
List<String> _fields(WidgetTester tester) => tester
    .widgetList<TextField>(find.byType(TextField))
    .map((TextField f) => f.controller?.text ?? '')
    .toList();

void main() {
  testWidgets('the frame page takes the frame of a project opened after it',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2400));
    final AppState s = AppState(webFonts: false)..isAr = true;
    await tester.pumpWidget(_host(s, const PortalFrameScreen()));
    await tester.pump();
    final List<String> before = _fields(tester);
    expect(before, isNotEmpty, reason: 'the page drew no fields at all');

    // The project arrives after the page did.
    final Project p = Project(name: 'villa');
    p.setValue('portalFrame', 'span', 9.0);
    p.setValue('portalFrame', 'height', 5.5);
    s.openProject(p);
    await tester.pump();

    expect(
      _fields(tester),
      isNot(equals(before)),
      reason: 'the page kept its own numbers after a project was opened',
    );
  });

  testWidgets('the project data page shows the name of a project opened after it',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2400));
    final AppState s = AppState(webFonts: false)..isAr = true;
    await tester.pumpWidget(_host(s, const ProjectDataScreen()));
    await tester.pump();
    // With no project the page has no name field to show at all: it says so.
    // The defect is what happens next - the project arrives and the name stays
    // empty, because the one-time gate had already closed.
    expect(_fields(tester).contains('برج النيل'), isFalse);

    s.openProject(Project(name: 'برج النيل'));
    await tester.pump();

    expect(
      _fields(tester).contains('برج النيل'),
      isTrue,
      reason: 'the name field stayed empty after a project was opened',
    );
  });
}
