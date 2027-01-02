// The folder can go while the app is running.
//
// The widget test never sees this: it makes its own folder in /tmp and nothing
// deletes it. The phone can have its folder cleared underneath it - the
// platform empties its temporary folder - and the old answer over a file that
// was nowhere was «the save did not complete». One retry on a folder made
// again, and the answer says the file moved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/save_banner.dart';

void main() {
  test('a folder cleared under the app: the save lands again, and says it '
      'moved', () async {
    final Directory base = Directory.systemTemp.createTempSync('astruct-h1');
    addTearDown(() {
      if (base.existsSync()) base.deleteSync(recursive: true);
    });
    final ProjectStore store = ProjectStore(
      folderPath: '${base.path}/projects',
    );
    final Project p = Project(
      name: 'Villa 04',
      modules: <String, Map<String, dynamic>>{},
    );

    expect((await store.save(p)).ok, isTrue,
        reason: 'the first save did not land, so the test cannot measure the '
            'second one');

    base.deleteSync(recursive: true);

    final SaveResult second = await store.save(p);
    expect(second.ok, isTrue,
        reason: 'the folder went and the save gave up instead of making it '
            'again');
    expect(second.relocated, isTrue,
        reason: 'the save landed in a folder the app had to make again and the '
            'answer does not say so');
    expect(File('${base.path}/projects/${p.id}.json').existsSync(), isTrue,
        reason: 'the answer says saved and the file is not there');
  });

  testWidgets('the bar says the file moved, not that the save failed', (
    WidgetTester tester,
  ) async {
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    state.lastSave = SaveResult.saved(
      DateTime(2027, 1, 2, 9, 0),
      relocated: true,
    );

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          home: const Scaffold(body: SaveBanner()),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('made again'), findsOneWidget,
        reason: 'a file that moved is on screen as a plain «Saved»');
  });
}
