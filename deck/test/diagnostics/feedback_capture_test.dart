// A defect report has to name the build it came from and the page he was on.
//
// Two failures this holds against: a report with an empty commit, which reads
// as "the app did not bother" and cannot be traced to a tree; and a report that
// names only the page it was made from, which says "tools" for a defect he saw
// on the columns page and walked away from to report.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_version.dart';
import 'package:astruct/diagnostics/feedback_capture.dart';

String get _expectedCommit => kAppCommit.isEmpty ? 'no-commit' : kAppCommit;

void main() {
  testWidgets('the report carries the build, the commit and the trail',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Text('fy 420, 6 bars')));
    final report = await captureReport(
      screen: 'columns',
      trail: const <String>['dashboard', 'columns', 'tools'],
      language: 'ar',
      theme: 'light',
      note: '   ',
    );

    expect(report.commit, isNotEmpty);
    expect(report.commit, _expectedCommit);
    expect(report.version, kAppVersion);
    expect(report.build, kAppBuild);
    // Whitespace is not something he said.
    expect(report.note, isNull);
    expect(report.toText(), contains('where he was: dashboard -> columns -> tools'));
    expect(report.shown, contains('fy 420, 6 bars'));
  });

  testWidgets('the trail is a path, not a history', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Text('x')));
    final report = await captureReport(
      screen: 'tools',
      trail: const <String>['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'],
      language: 'ar',
      theme: 'light',
    );
    expect(report.trail.length, 6);
    // The pages that matter are the last ones, and the last one is the page he
    // is on.
    expect(report.trail, <String>['c', 'd', 'e', 'f', 'g', 'h']);
  });

  testWidgets('the picture is named after the report', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Text('x')));
    final report = await captureReport(
      screen: 'tools',
      language: 'ar',
      theme: 'light',
      withShot: true,
    );
    expect(report.shot, '${report.id}.png');
  });
}
