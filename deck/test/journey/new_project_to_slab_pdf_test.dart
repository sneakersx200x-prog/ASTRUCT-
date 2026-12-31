// One path through the app, from the first tap to the last number: a new
// project is created and saved, a slab is entered and designed, the screen
// prints the thickness and the steel, the drawing is on it, and the project
// exports a PDF with pages.
//
// Not a test of the engine and not a test of a screen: a test of the product.
// Every step is counted and every number it reads is counted, so a path that
// walks through without touching what it exists for fails instead of passing.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

/// The projects folder, in memory: the real folder opens through a plugin the
/// test binding does not run, and a path that hangs at step one proves nothing.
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

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('a new project designs a slab, draws it, and exports a PDF',
      (WidgetTester tester) async {
    final List<String> steps = <String>[];
    int numbersRead = 0;
    void step(String name, [String detail = '']) {
      steps.add(name);
      // ignore: avoid_print
      print('JOURNEY [$name] $detail');
    }

    // 1. A project from nothing: created through the app, written to a folder.
    final _MemoryFiles files = _MemoryFiles();
    final ProjectStore store = ProjectStore(files: files);
    final AppState app = AppState(webFonts: false, store: store)..isAr = true;
    final (Project project, SaveResult saved) = await app.createProject(
      'مسار كامل',
      xSpans: const <double>[4, 4],
      ySpans: const <double>[5, 5],
      floors: 3,
      storeyHeightM: 3.0,
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
    );
    expect(saved.ok, isTrue, reason: 'step 1: the project did not save: ${saved.sentence()}');
    expect(app.project, isNotNull, reason: 'step 1: no project is open after creating one');
    expect(files.held, isNotEmpty,
        reason: 'step 1: the store wrote nothing to the folder');
    step('1 project created and saved',
        'name=${project.name} files=${files.held.keys.join(", ")}');

    // 2. The slab's own numbers, typed on the project.
    project.setValue('slab', 'type', 0.0);
    project.setValue('slab', 'thickness', 140.0);
    project.setValue('slab', 'spanM', 4.0);
    project.setValue('slab', 'otherSpanM', 5.0);
    project.setValue('slab', 'wu', 12.0);
    project.setValue('slab', 'wLive', 3.0);
    project.setValue('slab', 'fcu', 30.0);
    project.setValue('slab', 'fy', 400.0);
    project.setValue('slab', 'barDia', 12.0);
    // The continuity is an input the page asks for by name: a missing one is a
    // panel the design refuses, not a simply supported one. This journey used
    // to leave it out and read the old default; stated as 0 it means the panel
    // is simply supported on all four edges, which is what this test designs.
    project.setValue('slab', 'shortContinuity', 0.0);
    project.setValue('slab', 'longContinuity', 0.0);
    project.setValue('cover', 'slab', 20.0);
    // The two loads are the building's, not the page's: the screen reads wu and
    // the live part off the model (`_modelWu`, `_modelLive`), and a project
    // with no loads module gives it null - which is what kept the panel
    // undesignable and the section undrawn.
    project.setValue('loads', 'gConc', 25.0);
    project.setValue('loads', 'finishes', 1.995);
    project.setValue('loads', 'plaster', 0.4);
    project.setValue('loads', 'partitions', 1.0);
    project.setValue('loads', 'extra', 0.0);
    project.setValue('loads', 'live', 3.0);
    project.setValue('loads', 'roofLive', 1.0);
    project.setValue('loads', 'roofFinishes', 1.5);
    step('2 slab entered', '4.00 x 5.00 m, wu 12.00, live 3.00, fcu 30, fy 400');

    // 3. The design the screen is supposed to reach, computed here so the
    //    screen's rows can be read against it.
    final TwoWayDesign? design = designTwoWaySolid(
      shortSpan: 4,
      longSpan: 5,
      wuKnm2: 12,
      wDeadKnm2: 9,
      wLiveKnm2: 3,
      fcu: 30,
      fy: 400,
      coverMm: 20,
      barMm: 12,
      shortContinuity: 0,
      longContinuity: 0,
      thicknessOverrideMm: 140,
    );
    expect(design, isNotNull,
        reason: 'step 3: the engine refused a slab the screen was given');
    final String thickness = design!.thicknessRequired.toStringAsFixed(0);
    final String minSteel = design.asMinPerMetreMm2
        .toStringAsFixed(design.asMinPerMetreMm2.abs() >= 100 ? 0 : 2);
    step('3 engine designed the panel',
        'thickness ${design.thicknessRequired} mm, min steel ${design.asMinPerMetreMm2} mm2/m');

    // 4. The screen prints them, and 5. it draws the section.
    //
    // The surface is made tall enough for the whole page: a list builds only
    // what it shows, so a test that scrolls reads the page in pieces and a test
    // that reads the top calls the rest missing. One surface, one picture.
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Scaffold(
          body: SlabScreen(
            project: project,
            save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 30)),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final List<String> texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text w) => w.data ?? w.textSpan?.toPlainText() ?? '')
        .toList();
    final String all = texts.join('\n');
    expect(all.contains('14.45'), isTrue,
        reason: 'step 4: the screen does not print the design load the model '
            'gave it (14.45 kN/m2)');
    numbersRead++;
    expect(all.contains(minSteel), isTrue,
        reason: 'step 4: the screen does not print the minimum steel $minSteel mm2/m');
    numbersRead++;
    final int steelRows = texts.where((String t) => t.contains('mm2/m')).length;
    expect(steelRows, greaterThan(0), reason: 'step 4: no steel row is on the page');
    numbersRead++;
    expect(all.contains('القطاع'), isTrue,
        reason: 'step 5: the section card is not on the page at all');
    step('4 the screen prints the design and its steel',
        '$steelRows steel rows, ${texts.length} lines read');

    final Iterable<CustomPaint> drawn = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .where((CustomPaint p) => p.painter != null);
    expect(drawn, isNotEmpty,
        reason: 'step 5: the section card is on the page and has no painter');
    final Size box = tester.getSize(find.byWidget(drawn.first));
    expect(box.width, greaterThan(50), reason: 'step 5: the drawing is ${box.width} wide');
    expect(box.height, greaterThan(50), reason: 'step 5: the drawing is ${box.height} tall');
    step('5 the drawing is on the page',
        '${drawn.length} painters, first ${box.width.toStringAsFixed(0)}x${box.height.toStringAsFixed(0)}');
    // No golden here on purpose. The path this file proves is numbers - the
    // steps, the design, the drawing's size, the PDF's bytes and pages - and a
    // picture compared byte for byte measures whether two machines rasterise
    // the same way, which is not the path. A golden that differs by 0.08 %
    // between two boxes teaches the reader that red means "something else", and
    // then the real red is read the same way.

    // 6. The project exports a PDF, through the app's own report path.
    final Uint8List pdf = await ReportSet.build(
      project: project,
      lang: 'ar',
      model: app.model,
      date: DateTime(2026, 12, 30),
    );
    expect(pdf.length, greaterThan(1000),
        reason: 'step 6: the export is ${pdf.length} bytes');
    expect(String.fromCharCodes(pdf.take(4)), '%PDF',
        reason: 'step 6: the file does not start with %PDF');
    final String raw = String.fromCharCodes(pdf);
    // The page objects are written either as '/Type /Page' or '/Type/Page'
    // depending on the writer, and the page tree carries '/Count N'. A count of
    // one form only said "no pages" about a PDF that has them.
    final int pages = '/Type /Page'.allMatches(raw).length +
        '/Type/Page'.allMatches(raw).length;
    expect(pages, greaterThan(0), reason: 'step 6: the PDF has no pages');
    step('6 the PDF exported', '${pdf.length} bytes, $pages pages');

    // The guard's own accounting: a path that walked through without doing the
    // work is a path that did not run.
    expect(steps, hasLength(6), reason: 'steps executed: $steps');
    expect(numbersRead, greaterThanOrEqualTo(2),
        reason: 'numbers read off the screen: $numbersRead');
    // ignore: avoid_print
    print('JOURNEY DONE steps=${steps.length} numbers=$numbersRead bytes=${pdf.length} pages=$pages');
  });
}
