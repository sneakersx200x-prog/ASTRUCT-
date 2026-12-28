import 'package:astruct/diagnostics/self_test.dart';
import 'package:astruct/diagnostics/self_test_button.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The button is the whole test path on a phone: one tap, and the answer is on
/// the screen under it - including the answer "this did not work".
Future<void> _pump(WidgetTester tester, Widget child, {bool arabic = false}) async {
  final AppState state = AppState(isAr: arabic, webFonts: false);
  addTearDown(state.dispose);
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: arabic, webFonts: false),
        darkTheme: AppTheme.build(Brightness.dark, isAr: arabic, webFonts: false),
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    ),
  );
}

DiagnosticsSelfTest _result({List<String> problems = const <String>[]}) =>
    DiagnosticsSelfTest(
      faultFile: '/data/user/0/app/files/diagnostics/faults.txt',
      faultOnDisk: problems.isEmpty,
      reportFolder: '/data/user/0/app/files/feedback',
      reportFile: problems.isEmpty ? '1766000000-1a2b.json' : null,
      pictureTaken: problems.isEmpty,
      problems: problems,
    );

void main() {
  testWidgets('one tap shows where the faults are and what came out',
      (WidgetTester tester) async {
    await _pump(tester, DiagnosticsSelfTestButton(run: () async => _result()));
    await tester.tap(find.text('Run the diagnostics check'));
    await tester.pumpAndSettle();

    expect(find.textContaining('faults: /data/user/0/app/files/diagnostics'),
        findsOneWidget);
    expect(find.textContaining('fault recorded: yes'), findsOneWidget);
    expect(find.textContaining('report written: 1766000000-1a2b.json'),
        findsOneWidget);
    expect(find.textContaining('all three worked'), findsOneWidget);
  });

  testWidgets('a check that found a failure says which one, on the same screen',
      (WidgetTester tester) async {
    await _pump(
      tester,
      DiagnosticsSelfTestButton(
        run: () async => _result(problems: <String>['no picture: none taken']),
      ),
    );
    await tester.tap(find.text('Run the diagnostics check'));
    await tester.pumpAndSettle();

    expect(find.textContaining('did not work'), findsOneWidget);
    expect(find.textContaining('no picture'), findsOneWidget);
    expect(find.textContaining('all three worked'), findsNothing);
  });

  testWidgets('a check that throws shows the error instead of nothing',
      (WidgetTester tester) async {
    await _pump(
      tester,
      DiagnosticsSelfTestButton(run: () async => throw StateError('no folder')),
    );
    await tester.tap(find.text('Run the diagnostics check'));
    await tester.pumpAndSettle();

    expect(find.textContaining('The check could not run'), findsOneWidget);
    expect(find.textContaining('no folder'), findsOneWidget);
  });
}
