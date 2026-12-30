// The three pages that name «no project is open» now hand over the door.
//
// The test asks each page for the door by its key, presses it, and holds the
// shell to the id the door names. A test that looked for the label would pass on
// a page whose label moved; a test that only found the button would pass on a
// button wired to nothing.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

const ValueKey<String> _door = ValueKey<String>('no-project-door');

Future<AppState> _pump(WidgetTester t, String nav) async {
  t.view.physicalSize = const Size(360, 780);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  final AppState state = AppState(webFonts: false, isAr: true)..navId = nav;
  addTearDown(state.dispose);
  await t.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const AppShell(),
    ),
  ));
  for (int i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
  return state;
}

Future<void> _settle(WidgetTester t) async {
  for (int i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  for (final (String id, String name) in <(String, String)>[
    ('checks', 'the verification page'),
    ('boq', 'the results board'),
    ('reports', 'the reports page'),
  ]) {
    testWidgets('$name opens the projects page from its own reason',
        (WidgetTester t) async {
      final AppState state = await _pump(t, id);
      expect(state.project, isNull);
      expect(find.byKey(_door), findsOneWidget,
          reason: '$id has no door on its «no project is open» state');
      await t.tap(find.byKey(_door));
      await _settle(t);
      expect(state.navId, 'projects',
          reason: 'the door on $id does not open the projects page');
    });
  }

  testWidgets('the door is not on a page whose reason is something else',
      (WidgetTester t) async {
    // A project is open and nothing has been designed yet: the reason is that
    // no design has run, and the projects page cannot fix that. A door there
    // would send the reader to the page he has already been to.
    final AppState state = await _pump(t, 'checks');
    await t.runAsync(() async {
      await state.createProject('مشروع بلا تصميم',
          xSpans: <double>[5],
          ySpans: <double>[5],
          floors: 1,
          storeyHeightM: 3.0,
          columnSideM: 0.5,
          beamWidthM: 0.25,
          slabThicknessM: 0.14);
    });
    state.setNav('checks');
    await _settle(t);
    final bool hasDoor = find.byKey(_door).evaluate().isNotEmpty;
    print('DOOR other-reason hasDoor=$hasDoor project=${state.project?.name}');
    expect(state.project, isNotNull);
    expect(hasDoor, isFalse);
  });
}
