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
    expect(find.textContaining('Not computed', skipOffstage: false), findsWidgets);
    expect(find.textContaining('Concrete unit weight', skipOffstage: false), findsWidgets);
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
    // The results sit under the wall card, below the fold on a phone: the row is
    // in the tree even when the list has not been scrolled to it.
    expect(find.textContaining('13.00', skipOffstage: false), findsOneWidget);
  });

  testWidgets('a missing slab thickness refuses and names it', (
    WidgetTester tester,
  ) async {
    final p = Project(name: 'loads');
    await tester.pumpWidget(_host(LoadsScreen(project: p)));
    expect(find.textContaining('Slab thickness', skipOffstage: false), findsWidgets);
  });
  testWidgets('the wall weight is computed from the three inputs it shows', (
    WidgetTester tester,
  ) async {
    final p = Project(name: 'wall');
    await tester.pumpWidget(_host(LoadsScreen(project: p, slabThicknessMm: 140)));
    // Solid clay 250 mm with 20 mm of plaster both faces: 18 x 0.25 = 4.50,
    // plus 2 x 0.020 x 21 = 0.84, is 5.34 kN/m2.
    await tester.tap(find.byKey(const ValueKey<String>('brick')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Red brick 25x12x6').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey<String>('thicknessMm')), '250');
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey<String>('plasterMm')), '20');
    await tester.pump();
    expect(p.value<String>('wall', 'brick'), 'red_25x12x6');
    expect(p.maybeNumber('wall', 'thicknessMm'), 250);
    expect(p.maybeNumber('wall', 'plasterMm'), 20);
    expect(find.textContaining('5.34', skipOffstage: false), findsOneWidget);
  });

}
