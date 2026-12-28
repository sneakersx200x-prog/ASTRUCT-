// The reports page: every card says its state before it is pressed.
//
// A grey button with nothing beside it reads as a fault in the app. The page
// holds three of them, and the point of this file is that each one is either
// live with what it will carry named, or dead with the reason printed beside it -
// the readiness the documents are built from, shown instead of hidden.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/reports/reports_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The geometry the 3D view needs, the same rows the 3D page's own test writes.
Project _withGeometry(Project p) {
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  return p;
}

Project _slabProject() {
  final Project p = Project(name: 'Nile building');
  final Map<String, dynamic> slab = <String, dynamic>{
    'fcu': 30,
    'fy': 400,
    'cover': 25,
    'barDia': 12,
    'thickness': 180,
    'spanM': 4.0,
    'otherSpanM': 8.0,
    'wu': 12.5,
    'continuity': 1,
  };
  slab.forEach((String k, dynamic v) => p.setValue('slab', k, v));
  return p;
}

Widget _host(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: const Scaffold(body: ReportsScreen()),
  ),
);

bool _live(WidgetTester tester, String key) =>
    tester.widget<FilledButton>(find.byKey(Key(key))).onPressed != null;

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('a computed slab makes the report and the drawings live',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_slabProject());
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(_live(tester, 'export-pdf'), isTrue);
    expect(_live(tester, 'export-dxf'), isTrue);
    // The card says what the file will carry, not only that a button exists.
    expect(find.textContaining('Carries: Slab'), findsWidgets);
    // The modules the report cannot read are named with the reason: a set that
    // silently leaves the column out reads as a set that has no column.
    expect(find.textContaining('does not read the Beam'), findsWidgets);
  });

  testWidgets('the 3D card is dead with its reason on it',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    // A slab with no geometry is a project the 3D view cannot draw, and the
    // card says which of the two is missing instead of going grey.
    state.openProject(_slabProject());
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(_live(tester, 'export-3d'), isFalse);
    expect(find.byKey(const Key('export-3d-why')), findsOneWidget);
    expect(find.textContaining('needs its geometry'), findsOneWidget);
  });

  testWidgets('a project with geometry makes the 3D export live',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_withGeometry(_slabProject()));
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(_live(tester, 'export-3d'), isTrue);
    expect(find.textContaining('200 dpi'), findsOneWidget);
  });

  testWidgets('with no project every card is dead and says why',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(find.text(tr('No project is open')), findsOneWidget);
    expect(_live(tester, 'export-pdf'), isFalse);
    expect(_live(tester, 'export-dxf'), isFalse);
    expect(find.textContaining('Open a project and compute an element'),
        findsWidgets);
  });
}
