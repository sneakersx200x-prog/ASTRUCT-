// Four pictures for the parent, written straight to /downloads: home, the plan
// page with a wall drawn on it, the frame's element table, and the code tables.
// Written as files, not compared to a golden: a golden compares two machines,
// and the machine that made these goldens is not this one.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/screens/tables/tables_screen.dart';
import 'package:astruct/data/code_register.dart';
import 'package:astruct/data/code_tables.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

Project _project() => referenceProject();

Widget _app(AppState state, Widget page) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: RepaintBoundary(
      key: const ValueKey<String>('shot'),
      child: Scaffold(body: page),
    ),
  ),
);

Future<AppState> _pump(WidgetTester tester, Widget page, {Size size = const Size(390, 844)}) async {
  addTearDown(tester.view.reset);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  final AppState state = AppState(isAr: true, webFonts: false);
  addTearDown(state.dispose);
  state.openProject(_project());
  await tester.pumpWidget(_app(state, page));
  await tester.pumpAndSettle();
  return state;
}

Future<void> _shoot(WidgetTester tester, String name) async {
  final RenderRepaintBoundary b = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey<String>('shot')),
  );
  final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
    final ui.Image image = await b.toImage(pixelRatio: 2.0);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  });
  expect(bytes, isNotNull, reason: 'no pixels for $name');
  Directory('/downloads').createSync(recursive: true);
  File('/downloads/parent-shot-$name.png').writeAsBytesSync(bytes!);
  // ignore: avoid_print
  print('SHOT /downloads/parent-shot-$name.png ${bytes.length} bytes');
}

Future<void> _arm(WidgetTester tester) async {
  final Rect canvas = tester.getRect(find.byType(PlanCanvas));
  final Offset empty = canvas.topLeft + const Offset(18, 18);
  await tester.tapAt(empty);
  await tester.pump(const Duration(milliseconds: 60));
  await tester.tapAt(empty);
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await _load('Inter', 'assets/fonts/Inter.ttf');
    await _load('IBM Plex Sans Arabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _load('Roboto', 'assets/fonts/Inter.ttf');
    await _load('MaterialIcons', 'test/fixtures/fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('home', (WidgetTester tester) async {
    await _pump(tester, const DashboardScreen());
    await _shoot(tester, 'home');
  });

  testWidgets('plan with one wall drawn', (WidgetTester tester) async {
    await _pump(tester, const PlanEditorScreen());
    await _arm(tester);
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final TestGesture g = await tester.startGesture(canvas.topLeft + const Offset(120, 470));
    await tester.pump();
    await g.moveTo(canvas.topLeft + const Offset(300, 474));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    await _shoot(tester, 'plan-wall');
  });

  testWidgets('the frame element table', (WidgetTester tester) async {
    await _pump(tester, const PortalFrameScreen(), size: const Size(390, 1400));
    await _shoot(tester, 'frame-table');
  });

  testWidgets('the code tables', (WidgetTester tester) async {
    // The same two files the app reads from its bundle, read here from disk so
    // the picture is of the shipped data and not of an empty default.
    Future<CodeRegister> reg() async => parseCodeRegister(
      tablesTsv: File('docs/references/table-page-map.tsv').readAsStringSync(),
      clauseMarkdown: File('docs/clause-readings.md').readAsStringSync(),
      chapterFourTsv: File('docs/references/ch4-page-reads.tsv').readAsStringSync(),
    );
    Future<Map<String, CodeTable>> cells() async =>
        parseCodeTables(File('docs/references/code-tables.json').readAsStringSync());
    await _pump(
      tester,
      TablesScreen(loader: reg, tablesLoader: cells),
      size: const Size(390, 1400),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    await _shoot(tester, 'code-tables');
  });

  testWidgets('a new project with no storeys: a drag on the sheet draws a wall',
      (WidgetTester tester) async {
    final AppState state = AppState(isAr: true, webFonts: false);
    state.openProject(Project(name: 'مشروع جديد'));
    // The direction the app gives every page, stated here as well as in the
    // host: a test that measures an Arabic page measures the page the user
    // sees, and the guard that holds this rule reads the test block.
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: _app(state, const PlanEditorScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await _arm(tester);
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final TestGesture g = await tester.startGesture(canvas.center - const Offset(90, 0));
    await tester.pump();
    await g.moveTo(canvas.center - const Offset(30, 0));
    await tester.pump();
    await g.moveTo(canvas.center + const Offset(90, 0));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    final int walls = wallRows(state.project).length;
    // ignore: avoid_print
    print('WALLS AFTER DRAG ON A NEW PROJECT: $walls');
    await _shoot(tester, 'plan-new-project');
    expect(walls, greaterThan(0),
        reason: 'the sheet took the drag and drew nothing on a project with no storey');
  });

  testWidgets('a tap on an empty sheet with the pen on: what does it write?',
      (WidgetTester tester) async {
    final AppState state = AppState(isAr: true, webFonts: false);
    state.openProject(Project(name: 'مشروع جديد'));
    // The direction the app gives every page, stated here as well as in the
    // host: a test that measures an Arabic page measures the page the user
    // sees, and the guard that holds this rule reads the test block.
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: _app(state, const PlanEditorScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await _arm(tester);
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    await tester.tapAt(canvas.center);
    await tester.pump(const Duration(milliseconds: 200));
    final List<Map<String, dynamic>> rows = wallRows(state.project);
    // ignore: avoid_print
    print('AFTER ONE TAP: ${rows.length} rows -> $rows');
    await tester.pumpAndSettle();
    await _shoot(tester, 'plan-after-tap');
  });

  testWidgets('a wall photographed while the finger is still down', (WidgetTester tester) async {
    final AppState state = AppState(isAr: true, webFonts: false);
    state.openProject(referenceProject());
    // The direction the app gives every page, stated here as well as in the
    // host: a test that measures an Arabic page measures the page the user
    // sees, and the guard that holds this rule reads the test block.
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: _app(state, const PlanEditorScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await _arm(tester);
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final TestGesture g = await tester.startGesture(canvas.center - const Offset(110, 60));
    await tester.pump();
    await g.moveTo(canvas.center - const Offset(40, 30));
    await tester.pump();
    await g.moveTo(canvas.center + const Offset(90, 20));
    await tester.pump();
    // Photographed here, before the finger lifts: this is the frame that used
    // to be identical to the one before the drag started.
    await _shoot(tester, 'plan-mid-drag');
    await g.up();
    await tester.pumpAndSettle();
  });
}
