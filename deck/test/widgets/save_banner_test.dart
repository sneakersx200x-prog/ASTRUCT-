import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/save_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A save that fails has to say so, in his words, without the machine's.
///
/// "It did not save" and silence look the same on a phone, and the second one
/// is worse: he closes the app believing his work is on disk. The path is the
/// other half of the rule - he can act on "no space left"; he cannot act on
/// /data/user/0/.../projects.
void main() {
  const String internalPath = '/data/user/0/com.example.rc_design_suite_app/projects';

  Future<void> pumpWith(WidgetTester tester, SaveResult result) async {
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    state.lastSave = result;
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          darkTheme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: Column(children: <Widget>[SaveBanner()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a save that failed says so, and names the reason',
      (WidgetTester tester) async {
    await pumpWith(
      tester,
      const SaveResult.failed(
        StorageFailure('save Villa 04', internalPath, 'ENOSPC: no space left'),
      ),
    );
    expect(find.text('No space left on the phone. Free some space, then save again.'),
        findsOneWidget);
    expect(find.textContaining('Saved'), findsNothing);
  });

  testWidgets('nothing machine-shaped reaches the screen: no path, no ENOSPC',
      (WidgetTester tester) async {
    await pumpWith(
      tester,
      const SaveResult.failed(
        StorageFailure(
          'save Villa 04',
          internalPath,
          "FileSystemException: no space left on device, path = '$internalPath'",
        ),
      ),
    );
    expect(find.textContaining('/data/user/0'), findsNothing);
    expect(find.textContaining('ENOSPC'), findsNothing);
    expect(find.textContaining('FileSystemException'), findsNothing);
    // And no disclosure hiding it one tap away: the raw cause lives in the
    // fault record, not behind a link on his screen.
    expect(find.text('Details'), findsNothing);
    // What is left is the sentence he can act on.
    expect(find.text('No space left on the phone. Free some space, then save again.'),
        findsOneWidget);
  });

  test('the raw cause is kept for the fault record', () {
    const StorageFailure f = StorageFailure(
      'save Villa 04',
      '/data/user/0/x/projects',
      'ENOSPC: no space left on device',
    );
    expect(f.forLog(), contains('ENOSPC'));
    expect(f.forLog(), contains('/data/user/0/x/projects'));
  });

  testWidgets('a permission failure reads differently from a full disk',
      (WidgetTester tester) async {
    await pumpWith(
      tester,
      const SaveResult.failed(
        StorageFailure('save Villa 04', internalPath, 'EACCES: permission denied'),
      ),
    );
    expect(find.text('The app is not allowed to write to that folder.'),
        findsOneWidget);
    expect(find.textContaining('no space'), findsNothing);
  });

  testWidgets('a save that worked says when, and does not talk about failure',
      (WidgetTester tester) async {
    await pumpWith(tester, SaveResult.saved(DateTime(2026, 12, 28, 11, 20)));
    expect(find.textContaining('Saved'), findsOneWidget);
    expect(find.text('Details'), findsNothing);
  });

  testWidgets('a permission failure reads differently from a full disk',
      (WidgetTester tester) async {
    await pumpWith(
      tester,
      const SaveResult.failed(
        StorageFailure('save Villa 04', internalPath, 'EACCES: permission denied'),
      ),
    );
    expect(find.text('The app is not allowed to write to that folder.'),
        findsOneWidget);
    expect(find.textContaining('no space'), findsNothing);
  });

  testWidgets('a save that worked says when, and does not talk about failure',
      (WidgetTester tester) async {
    await pumpWith(tester, SaveResult.saved(DateTime(2026, 12, 28, 11, 20)));
    expect(find.textContaining('Saved'), findsOneWidget);
    expect(find.text('Details'), findsNothing);
  });

}
