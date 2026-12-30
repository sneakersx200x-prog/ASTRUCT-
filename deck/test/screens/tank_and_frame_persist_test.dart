// The two pages that had no writer at all.
//
// The water section and the portal frame kept their numbers in controllers and
// nowhere else: he typed a wall thickness or a span, left the page, and the page
// opened again on the app's own suggestions. A page that cannot keep what he
// typed is a page he works in and loses.
//
// The last test is the other half of the rule: every write goes through the
// app's one store, so a save that fails is a failure the screen can print, not a
// store built on the spot whose answer goes nowhere.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';
import 'package:astruct/screens/tank_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project() => Project(
  name: 'P',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

Widget _page(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

/// A folder that refuses every write, with the platform's own words.
class _RefusingFiles implements ProjectFiles {
  _RefusingFiles(this.dir);

  final Directory dir;

  @override
  String get path => dir.path;

  @override
  Future<List<String>> names() async => <String>[];

  @override
  Future<bool> exists(String name) async => false;

  @override
  Future<String> read(String name) async => '';

  @override
  Future<void> write(String name, String contents) async =>
      throw FileSystemException('No space left on device', name);

  @override
  Future<void> delete(String name) async {}
}

/// A bounded pump: `pumpAndSettle` waits for every frame to stop, and a text
/// field's blinking cursor never stops, so a page with a focused field would
/// hold the test for its ten-minute timeout instead of failing.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  late AppState state;
  late Directory dir;

  // Made here, not inside a test: a `testWidgets` body runs in a fake-async
  // zone, and a real file-system future never completes there, so a temp folder
  // made in the body holds the test until its ten-minute timeout.
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('astruct-screen-');
    state = AppState(isAr: false, webFonts: false);
    state.openProject(_project());
  });

  tearDown(() async {
    state.dispose();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  testWidgets('the water section keeps the wall thickness he types',
      (WidgetTester tester) async {
    await tester.pumpWidget(_page(state, const TankScreen()));
    await _settle(tester);

    await tester.enterText(find.byKey(const ValueKey<String>('tank-t')), '900');
    await _settle(tester);
    expect(state.project!.numberAt(StorageKey.tankT), 900,
        reason: 'the thickness did not reach the project');

    // Built again from nothing, as leaving the page and coming back does.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_page(state, const TankScreen()));
    await _settle(tester);

    final TextField field =
        tester.widget<TextField>(find.byKey(const ValueKey<String>('tank-t')));
    expect(field.controller!.text, '900', reason: 'the number did not come back');
  });

  testWidgets('the portal frame keeps the span he types',
      (WidgetTester tester) async {
    await tester.pumpWidget(_page(state, const PortalFrameScreen()));
    await _settle(tester);

    await tester.enterText(find.byKey(const ValueKey<String>('pf-span')), '7.5');
    await _settle(tester);
    expect(state.project!.numberAt(StorageKey.portalFrameSpan), 7.5,
        reason: 'the span did not reach the project');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_page(state, const PortalFrameScreen()));
    await _settle(tester);

    final TextField field =
        tester.widget<TextField>(find.byKey(const ValueKey<String>('pf-span')));
    expect(field.controller!.text, '7.5',
        reason: 'the number did not come back');
  });

  testWidgets('an emptied field is withdrawn, not read as zero',
      (WidgetTester tester) async {
    await tester.pumpWidget(_page(state, const TankScreen()));
    await _settle(tester);
    await tester.enterText(find.byKey(const ValueKey<String>('tank-rho')), '0.4');
    await _settle(tester);
    expect(state.project!.numberAt(StorageKey.tankRho), 0.4);

    await tester.enterText(find.byKey(const ValueKey<String>('tank-rho')), '');
    await _settle(tester);
    expect(state.project!.holds(StorageKey.tankRho), isFalse,
        reason: 'an emptied field is an input withdrawn, not a zero');
  });

  testWidgets('a save that fails reaches the app, not a store of its own',
      (WidgetTester tester) async {
    final AppState refusing =
        AppState(isAr: false, webFonts: false, store: ProjectStore(files: _RefusingFiles(dir)));
    addTearDown(refusing.dispose);
    refusing.openProject(_project());

    await tester.pumpWidget(_page(refusing, const TankScreen()));
    await _settle(tester);
    await tester.enterText(find.byKey(const ValueKey<String>('tank-t')), '900');
    await _settle(tester);

    expect(refusing.lastSave, isNotNull,
        reason: 'the write went to a store the app does not hold');
    expect(refusing.lastSave!.ok, isFalse);
    expect(refusing.lastSave!.failure!.kind, StorageCause.noSpace);
  });
}
