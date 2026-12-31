// The ink on the paper is dark in the dark theme too.
//
// The defect this guards: a surface that is a sheet of paper - white, fixed -
// with its ink taken from the theme. In the dark theme the theme's ink is near
// white, and white on white is a drawing that is not there. It happened four
// times: the dimension lines, a column section's frame, a footing's panel, and
// the plan and elevation in the quantities page.
//
// A widget test on a light theme cannot see it, and neither can a golden of a
// dark page read by eye at a glance. So this measures the pixels: inside the
// paper's own rectangle, there is ink that is darker than the paper by a wide
// margin. In the broken shape that count is zero.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/results/quantities_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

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

const MixInputs _mix = MixInputs(
  fcuMpa: 30,
  slump: SlumpClass.s50to100,
  maxAggregateMm: 20,
  stdDeviationMpa: 5,
  sandPercent: 40,
  minCementKgM3: 300,
  sgCement: 3.15,
  sgSand: 2.65,
  sgGravel: 2.7,
  sandBulkKgM3: 1600,
  gravelBulkKgM3: 1500,
  airPercent: 2,
  k: 1.64,
  maxWaterCement: 0.5,
  admixturePercent: 0,
);

const MaterialInputs _materials = MaterialInputs(
  openingsPercent: 12,
  externalBrick: BrickType.red25x12x6,
  internalBrick: BrickType.red25x12x6,
  brickWastePercent: 5,
  externalThicknessMm: 250,
  internalThicknessMm: 120,
  wallHeightM: 3.0,
  internalWallLengthPerM2: 0.45,
  plasterThicknessMm: 15,
  floorMortarThicknessMm: 50,
  sandFillThicknessMm: 100,
  masonryMortar: MortarMix.oneToFour,
  plasterMortar: MortarMix.oneToThree,
  mix: _mix,
);

Project _project({double? qAllow}) {
  final Project p = Project(name: 'grid');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('soil', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  if (qAllow != null) p.setValue('soil', 'bearing', qAllow);
  p.setValue('cover', 'slab', 20);
  p.setValue('cover', 'crackSection', 'first');
  p.setValue('model', 'braceConditions', true);
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  _materials.saveTo(p);
  return p;
}


/// The white sheets on the page: a fixed paper, not a card.
Finder _papers() => find.byWidgetPredicate((Widget w) {
  if (w is! Container) return false;
  final Decoration? d = w.decoration;
  return d is BoxDecoration && d.color == Colors.white;
});

/// Pixels of [img] inside [rect] that are darker than [limit], and how many
/// are paper-bright. The paper is white by construction; the ink is what the
/// theme gave the drawing.
({int ink, int paper, int mid}) _counts(ui.Image img, ByteData px, Rect rect,
    int limit) {
  int ink = 0;
  int paper = 0;
  int mid = 0;
  final int w = img.width;
  for (int y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
    for (int x = rect.left.ceil(); x < rect.right.floor(); x++) {
      if (x < 0 || y < 0 || x >= w || y >= img.height) continue;
      final int i = (y * w + x) * 4;
      final int r = px.getUint8(i);
      final int g = px.getUint8(i + 1);
      final int b = px.getUint8(i + 2);
      final int lum = ((r * 299 + g * 587 + b * 114) / 1000).round();
      if (lum < limit) ink++;
      if (lum > 240) paper++;
      if (lum >= limit && lum <= 235) mid++;
    }
  }
  return (ink: ink, paper: paper, mid: mid);
}

Future<({int ink, int paper, int mid, int sheets})> _measure(
    WidgetTester tester, Brightness brightness) async {
  currentLanguage = 'ar';
  final AppState state = AppState(
    isAr: true,
    themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    webFonts: false,
    store: ProjectStore(files: _MemoryFiles()),
  );
  state.openProject(_project(qAllow: 175));

  tester.view.physicalSize = const Size(390, 2900);
  tester.view.devicePixelRatio = 1.0;

  const Key shot = ValueKey<String>('shot');
  await tester.pumpWidget(
    RepaintBoundary(
      key: shot,
      child: AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(brightness, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const Scaffold(body: SafeArea(child: QuantitiesScreen())),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));

  final Finder papers = _papers();
  final RenderRepaintBoundary boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(shot));
  late ui.Image img;
  late ByteData px;
  await tester.runAsync(() async {
    img = await boundary.toImage();
    px = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  });

  int ink = 0;
  int paper = 0;
  int mid = 0;
  int sheets = 0;
  for (int i = 0; i < papers.evaluate().length; i++) {
    final Rect r = tester.getRect(papers.at(i));
    if (r.width < 40 || r.height < 40) continue;
    sheets++;
    final ({int ink, int paper, int mid}) c = _counts(img, px, r, 120);
    ink += c.ink;
    paper += c.paper;
    mid += c.mid;
  }
  img.dispose();
  state.dispose();
  tester.view.reset();
  await tester.pumpWidget(const SizedBox.shrink());
  return (ink: ink, paper: paper, mid: mid, sheets: sheets);
}

void main() {
  testWidgets('the paper in the dark theme carries ink, not white on white',
      (WidgetTester tester) async {
    final ({int ink, int paper, int mid, int sheets}) light =
        await _measure(tester, Brightness.light);
    final ({int ink, int paper, int mid, int sheets}) dark =
        await _measure(tester, Brightness.dark);

    // The paper is white in both themes, so the rectangles found must be
    // sheets and not dark cards. The light pass is the control: it says the
    // page does draw sheets at all, so a dark pass that finds none is the page
    // and not the theme.
    expect(light.sheets, greaterThan(0),
        reason: 'the page drew no paper, so this test measures nothing');
    // Measured on this page, dark theme, both sheets together: 18280 ink
    // pixels out of 144349 paper pixels is the shape that is right. With the
    // paper wrapped in a light theme removed - the defect - the same two
    // sheets hold 11844 out of 154667. The floor sits between them, and a
    // drawing that loses its ink falls under it.
    //
    // ignore: avoid_print
    print('PAPER light=$light dark=$dark');
    expect(dark.ink * 100, greaterThanOrEqualTo(dark.paper * 10),
        reason: 'the paper in the dark theme holds ${dark.ink} ink pixels of '
            '${dark.paper} paper pixels (${(dark.ink * 100 / dark.paper).toStringAsFixed(1)}%): '
            'the drawing is taking its colour from the theme, and white on white '
            'is a drawing that is not there');
  });
}
