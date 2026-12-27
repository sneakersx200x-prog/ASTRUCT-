// The loads screen: what is typed reaches the project under the keys the chain
// reads, and what is missing is named rather than designed on.
//
// The keys are the old tree's own (gConc, finishes, plaster, partitions, extra,
// roofFinishes, live, roofLive), which are also the keys loadsInputsFromProject
// reads - one spelling for the screen and the engine.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/loads/loads_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The app's own tree: the theme carries the tokens, and AppScope carries the
/// language the screen translates its words with. A bare MaterialApp has
/// neither, and the screen throws on the first word it prints.
Widget _host(Widget child) {
  final AppState state = AppState(webFonts: false, isAr: false);
  return AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('eight empty fields say which ones they are waiting for', (
    WidgetTester tester,
  ) async {
    final p = Project(name: 'loads');
    await tester.pumpWidget(_host(LoadsScreen(project: p, slabThicknessMm: 140)));
    expect(find.textContaining('Not computed'), findsWidgets);
    expect(find.textContaining('Concrete unit weight'), findsWidgets);
    // Nothing was typed, so nothing was written.
    expect(p.modules['loads'], isNull);
  });

  testWidgets('typing the eight writes them to the project and computes', (
    WidgetTester tester,
  ) async {
    final p = Project(name: 'loads');
    await tester.pumpWidget(_host(LoadsScreen(project: p, slabThicknessMm: 140)));
    const Map<String, String> typed = <String, String>{
      'gConc': '25',
      'finishes': '1.5',
      'plaster': '0.5',
      'partitions': '1',
      'extra': '0.5',
      'roofFinishes': '2',
      'live': '2',
      'roofLive': '1.5',
    };
    for (final MapEntry<String, String> e in typed.entries) {
      await tester.enterText(find.byKey(ValueKey<String>(e.key)), e.value);
      await tester.pump();
    }
    for (final MapEntry<String, String> e in typed.entries) {
      expect(p.maybeNumber('loads', e.key), double.parse(e.value),
          reason: '${e.key} did not reach the project');
    }
    final r = loadsInputsFromProject(p, slabThicknessMm: 140);
    expect(r.missing, isEmpty);
    expect(r.inputs!.live, 2);
    // self weight 25 * 140/1000 = 3.50; dead floor 3.50 + 3.50 = 7.00;
    // ultimate floor 1.4*7.00 + 1.6*2.00 = 13.00.
    expect(find.textContaining('13.00'), findsOneWidget);
  });

  testWidgets('a missing slab thickness refuses and names it', (
    WidgetTester tester,
  ) async {
    final p = Project(name: 'loads');
    await tester.pumpWidget(_host(LoadsScreen(project: p)));
    expect(find.textContaining('Slab thickness'), findsWidgets);
  });
}
