// The results page's plan is the plan page's own drawing.
//
// There is one plan in this app: `PlanCanvas`, the painter the «المسقط» page
// draws with. The results page shows it as a picture - same metric grid, same
// blue, same dimension chains - with the columns and the beams from the model's
// own geometry on top. These tests hold the two things that would quietly break
// that: a second painter coming back, and the picture taking a finger.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/results/quantities_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/theme/tokens.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};

  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async => held[name] = contents;
}

/// A 15 x 12 m grid: three 5 m spans one way and two 6 m spans the other, with
/// 500 mm columns and 250 mm beams - the geometry the drawing has to show.
BuildingModel _model() {
  final Project p = Project(name: 'grid');
  p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 3);
  p.put(StorageKey.modelStoreyHeights, <double>[3.1, 3.1, 3.1]);
  p.put(StorageKey.modelColumnSideM, 0.5);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  final AppState s = AppState(
    isAr: true,
    themeMode: ThemeMode.light,
    webFonts: false,
    store: ProjectStore(files: _MemoryFiles()),
  );
  s.openProject(p);
  final BuildingModel m = s.model!;
  s.dispose();
  return m;
}

void main() {
  setUp(() => currentLanguage = 'ar');

  test('the structural drawing writes one number per span and one per overall',
      () {
    final BuildingModel m = _model();
    final List<Rect> labels = <Rect>[];
    final PlanCanvasPainter painter = PlanCanvasPainter(
      t: AppTokens.light,
      view: PlanView.fitBox(const Size(400, 320), m.widthM, m.depthM, pad: 68),
      source: PlanSource.none,
      label: const TextStyle(fontSize: 12),
      structure: m,
      readOnly: true,
      labelSink: labels,
    );
    final ui.PictureRecorder rec = ui.PictureRecorder();
    painter.paint(Canvas(rec), const Size(400, 320));
    rec.endRecording();

    // Three x spans, two y spans, and the two overalls: seven dimension
    // numbers. Then the axes in their bubbles - four along X, three along Y -
    // and one line load on each of the four beam lines' spans the drawing can
    // fit a number on. The chain only adds up if every one of them is on the
    // sheet, and each is a number a man reads off the drawing.
    // Seven dimensions and seven axes at the least. The line loads are added on
    // top, on the spans wide enough to hold a number - a number written over a
    // span too short to read is not a number, so the count of them is the
    // drawing's business and this asks only that they are not missing.
    expect(labels.length, greaterThanOrEqualTo(7 + 4 + 3),
        reason: 'dimensions and axes: a missing one is a number the drawing '
            'does not carry');
    for (final Rect r in labels) {
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.top, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(400));
      expect(r.bottom, lessThanOrEqualTo(320));
    }
  });

  testWidgets('a read-only canvas takes no finger', (WidgetTester t) async {
    int walls = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 300,
              child: PlanCanvas(
                source: PlanSource.none,
                readOnly: true,
                structure: _model(),
                label: const TextStyle(fontSize: 12),
                onWallDrawn: (Offset a, Offset b) => walls++,
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.tapAt(t.getCenter(find.byType(PlanCanvas)));
    await t.pump();
    // A second tap would end a wall on an editable canvas; here there is no
    // second tap, because there is no first one.
    await t.tapAt(t.getTopLeft(find.byType(PlanCanvas)) + const Offset(30, 30));
    await t.pump();
    expect(walls, 0, reason: 'a picture must not draw a wall');
  });

  testWidgets('the results page mounts the plan page\'s canvas, as a picture',
      (WidgetTester t) async {
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    final Project p = Project(name: 'grid');
    p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
    p.put(StorageKey.modelYSpans, <double>[6, 6]);
    p.put(StorageKey.modelFloors, 2);
    p.put(StorageKey.modelStoreyHeights, <double>[3.0, 3.0]);
    p.put(StorageKey.modelColumnSideM, 0.5);
    p.put(StorageKey.modelBeamWidthM, 0.25);
    p.put(StorageKey.modelSlabThicknessM, 0.14);
    state.openProject(p);
    addTearDown(state.dispose);

    t.view.physicalSize = const Size(390, 2600);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      AppScope(
        state: state,
        child: Builder(
          builder: (BuildContext context) {
            final AppState s = AppScope.of(context);
            return MaterialApp(
              theme: AppTheme.build(Brightness.light, isAr: s.isAr, webFonts: false),
              builder: (BuildContext c, Widget? child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child ?? const SizedBox.shrink(),
              ),
              home: const Scaffold(body: SafeArea(child: QuantitiesScreen())),
            );
          },
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));

    final Finder plan = find.descendant(
      of: find.byKey(const ValueKey<String>('results-plan')),
      matching: find.byType(PlanCanvas),
    );
    expect(plan, findsOneWidget, reason: 'the plan is the app\'s own canvas');
    final PlanCanvas canvas = t.widget<PlanCanvas>(plan);
    expect(canvas.readOnly, isTrue, reason: 'a page of numbers is not a tool');
    expect(canvas.structure, isNotNull);
    expect(canvas.structure!.xSpans, <double>[5, 5, 5]);
  });
}
