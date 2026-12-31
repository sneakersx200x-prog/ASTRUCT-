// The button on the tools page writes a report, and the file it writes names
// the build and the pages he came from.
//
// The store is a fake folder here: what is under test is the card's path from
// the tap to the file, not the phone's own directories.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_version.dart';
import 'package:astruct/diagnostics/feedback_store.dart';
import 'package:astruct/screens/tools/feedback_card.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

class _Folder implements FeedbackFiles {
  final Map<String, String> files = <String, String>{};

  @override
  String get folderName => '(test)';

  @override
  Future<List<String>> names() async => files.keys.toList()..sort();

  @override
  Future<String?> read(String name) async => files[name];

  @override
  Future<void> write(String name, String data) async => files[name] = data;

  @override
  Future<void> remove(String name) async => files.remove(name);
}

void main() {
  testWidgets('the button writes a report with a commit and a trail',
      (WidgetTester tester) async {
    final _Folder folder = _Folder();
    final FeedbackStore store = FeedbackStore(files: folder);

    await tester.pumpWidget(AppScope(
      state: AppState(),
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: Scaffold(
          body: SingleChildScrollView(
            child: FeedbackCard(
              store: store,
              shot: () async => null,
              where: () => ('columns', <String>['dashboard', 'columns', 'tools']),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save the report'));
    await tester.pumpAndSettle();

    final reports = await store.all();
    expect(reports.length, 1);
    expect(reports.single.screen, 'columns');
    expect(reports.single.trail, <String>['dashboard', 'columns', 'tools']);
    expect(reports.single.commit, isNotEmpty);
    expect(reports.single.commit, kAppCommit.isEmpty ? 'no-commit' : kAppCommit);
    expect(reports.single.build, kAppBuild);
    // No picture was taken, so no file is claimed.
    expect(reports.single.shot, isNull);
    expect(folder.files.keys.where((String n) => n.endsWith('.png')), isEmpty);
  });
}
