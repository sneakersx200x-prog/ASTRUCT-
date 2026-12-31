// A defect report has to name the build it came from and the page he was on.
//
// Two failures this holds against: a report with an empty commit, which reads
// as "the app did not bother" and cannot be traced to a tree; and a report that
// names only the page it was made from, which says "tools" for a defect he saw
// on the columns page and walked away from to report.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_version.dart';
import 'package:astruct/diagnostics/feedback_capture.dart';
import 'package:astruct/diagnostics/feedback_store.dart';
import 'package:astruct/report/identity.dart';

String get _expectedCommit => kAppCommit.isEmpty ? 'no-commit' : kAppCommit;

void main() {
  testWidgets('the report carries the build, the commit and the trail',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Text('fy 420, 6 bars')));
    // The page the button is on is the page he walked to; the defect is on the
    // one before it.
    final report = await captureReport(
      screen: 'tools',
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
    // The page he walked to in order to report is the last one; the page that
    // failed is the one before it, and that is the line a reader needs.
    final String text = report.toText();
    expect(text, contains('where he was: columns'));
    expect(text, contains('went to: tools'));
    expect(text, contains('the way there: dashboard -> columns -> tools'));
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

  test('a report written by the previous schema still reads', () async {
    // A real file on disk, in the shape /1 wrote, read back through the store
    // the app uses: tolerance claimed in a comment is tolerance nobody checked.
    final Directory dir = await Directory.systemTemp.createTemp('feedback-v1');
    addTearDown(() => dir.delete(recursive: true));
    final Directory folder = Directory('${dir.path}/feedback')
      ..createSync(recursive: true);
    File('${folder.path}/20261230-abc.json').writeAsStringSync(
      '{"schema":"$kAppName-FEEDBACK/1","id":"20261230-abc",'
      '"at":"2026-12-30T09:00:00.000","screen":"columns","subtitle":"",'
      '"app":{"version":"1.0.0","build":57,"commit":"1abf35c"},'
      '"device":{"language":"ar","theme":"light"},'
      '"note":"the chips froze","shown":["fy 420"],"log":["started"],'
      '"shot":null}',
    );

    final FeedbackStore store =
        FeedbackStore(files: await openFeedbackFiles(rootPath: dir.path));
    final reports = await store.all();

    expect(reports.length, 1);
    expect(reports.single.screen, 'columns');
    expect(reports.single.commit, '1abf35c');
    expect(reports.single.build, 57);
    expect(reports.single.note, 'the chips froze');
    expect(reports.single.shown, <String>['fy 420']);
    // No trail in /1, and the report says so rather than inventing one.
    expect(reports.single.trail, isEmpty);
    expect(reports.single.toText(), contains('where he was: (not recorded)'));
    expect(reports.single.toText(), contains('went to: columns'));
    // The report a reader would hold, printed so the shape of a /1 file read
    // back by /2 is visible and not just asserted line by line.
    // ignore: avoid_print
    print(reports.single.toText());
  });
}
