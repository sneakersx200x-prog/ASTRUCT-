import 'package:astruct/diagnostics/last_check_line.dart';
import 'package:astruct/update/check_log.dart';
import 'package:astruct/update/release_check.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The line that tells "nothing newer" from "could not ask".
///
/// Both used to read as one word on the screen, and the engineer cannot act on
/// that: one is a normal morning, the other is a phone that will never hear
/// about a release.
void main() {
  Future<void> pump(WidgetTester tester, LastCheck? last) async {
    // The line reads its colours and its language from the app's state, so the
    // test pumps it inside the same scope the real screen has.
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          themeMode: ThemeMode.dark,
          darkTheme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          home: Scaffold(body: LastCheckLine(read: () async => last)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String stateOf(WidgetTester tester) =>
      tester.state<LastCheckLineState>(find.byType(LastCheckLine)).state;

  testWidgets('a phone that never checked says so', (WidgetTester tester) async {
    await pump(tester, null);
    expect(stateOf(tester), 'never');
  });

  testWidgets('a check that found nothing newer is not a fault',
      (WidgetTester tester) async {
    await pump(
      tester,
      LastCheck(at: DateTime(2026, 12, 28, 3, 12), ok: true, source: 'app'),
    );
    expect(stateOf(tester), 'none');
    expect(find.textContaining('مفيش تحديث'), findsOneWidget);
  });

  testWidgets('a check that found a release says which',
      (WidgetTester tester) async {
    await pump(
      tester,
      LastCheck(
        at: DateTime(2026, 12, 28, 3, 12),
        ok: true,
        version: '1.0.0',
        source: 'app',
      ),
    );
    expect(stateOf(tester), 'found');
  });

  testWidgets('a connection that failed is its own state',
      (WidgetTester tester) async {
    await pump(
      tester,
      LastCheck(
        at: DateTime(2026, 12, 28, 3, 12),
        ok: false,
        failure: CheckFailure.noNetwork,
        source: 'app',
      ),
    );
    expect(stateOf(tester), 'offline');
    await pump(
      tester,
      LastCheck(
        at: DateTime(2026, 12, 28, 3, 12),
        ok: false,
        failure: CheckFailure.timeout,
        source: 'app',
      ),
    );
    expect(stateOf(tester), 'offline');
  });

  testWidgets('a repository with no release is not a connection failure',
      (WidgetTester tester) async {
    await pump(
      tester,
      LastCheck(
        at: DateTime(2026, 12, 28, 3, 12),
        ok: false,
        failure: CheckFailure.notFound,
        source: 'app',
      ),
    );
    expect(stateOf(tester), 'norelease');
    expect(find.textContaining('مفيش إصدار منشور'), findsOneWidget);
  });

  testWidgets('anything else the check broke on is a failure with a reason',
      (WidgetTester tester) async {
    await pump(
      tester,
      LastCheck(
        at: DateTime(2026, 12, 28, 3, 12),
        ok: false,
        failure: CheckFailure.noApk,
        source: 'app',
      ),
    );
    expect(stateOf(tester), 'failed');
  });
}
