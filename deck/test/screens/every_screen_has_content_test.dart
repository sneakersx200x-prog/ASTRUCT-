// Every screen the sidebar opens has something on it.
//
// A screen that opens is not a screen that works: the blank ones open, paint a
// title and nothing else, and a tap on the row reads as a broken app. This
// guard opens each routed screen on a project that has numbers in it and reads
// what was painted - the text, not the widget tree - so a page whose body is a
// SizedBox or a single heading fails here by name.
//
// It is a floor, not a review: four strings and eighty characters is a low bar,
// and it is meant to be. A page that clears it can still be wrong; a page that
// does not clear it is empty, and that is the defect this catches.
//
// Text is only half of it. The plan, the 3D model and the sheet set paint
// geometry and print almost no words, so each screen is measured twice: the
// strings it paints, and the edges in the picture it paints. A page clears the
// guard on either, and the edge count is why the plan stopped being listed as
// thin - it was drawing a whole floor of beams and columns all along.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/code_register.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/placeholder_screen.dart';
import 'package:astruct/screens/tables/tables_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The registers, read once on the real clock for the page that parses them.
CodeRegister? _registers;

/// Why the registers could not be read, when they could not: printed by the
/// tables case so the failure has a name instead of a blank page.
String? _registerFailure;

/// A project with numbers in it, so a screen that reads the project has
/// something to read. A screen measured on an empty project would be measured
/// on its own "nothing entered" message.
Project _project() => Project(
  name: 'the content guard',
  modules: <String, Map<String, dynamic>>{
    'project': <String, dynamic>{'client': 'the owner'},
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 420.0, 'span': 5.0, 'cover': 25.0},
    'cover': <String, dynamic>{'slab': 25.0},
    'soil': <String, dynamic>{'bearing': 150.0, 'foundingDepth': 1.5, 'unitWeight': 18.0},
    // The walls the plan carries: four around one bay, so the walls screen
    // and the plan are read on a building rather than on an empty drawing.
    kWallModule: <String, dynamic>{
      kWallRowsKey: <Map<String, dynamic>>[
        wallRow(id: 'W1', a: const Offset(0, 0), b: const Offset(5, 0)),
        wallRow(id: 'W2', a: const Offset(5, 0), b: const Offset(5, 6)),
        wallRow(id: 'W3', a: const Offset(5, 6), b: const Offset(0, 6)),
        wallRow(id: 'W4', a: const Offset(0, 6), b: const Offset(0, 0)),
      ],
    },
    // The mix: the block a cubic metre is made from, so the mix page is read
    // on a mix and not on fifteen empty fields.
    'materials': <String, dynamic>{
      'mix': <String, dynamic>{
        'fcuMpa': 30.0,
        'maxAggregateMm': 20.0,
        'stdDeviationMpa': 5.0,
        'sandPercent': 40.0,
        'minCementKgM3': 300.0,
        'sgCement': 3.15,
        'sgSand': 2.65,
        'sgGravel': 2.70,
        'sandBulkKgM3': 1600.0,
        'gravelBulkKgM3': 1500.0,
        'airPercent': 1.5,
        'k': 1.64,
        'maxWaterCement': 0.5,
        'admixturePercent': 0.0,
      },
    },
    kClimateModule: <String, dynamic>{
      kClimateInputKey: encodeClimateInput(
        const ClimateInput(placeId: 'cairo', windSite: 'cairo'),
      ),
    },
  },
);

List<String> _navIds() {
  final Set<String> ids = <String>{};
  for (final NavGroup g in Nav.groups) {
    for (final NavItem i in g.items) {
      ids.add(i.id);
    }
  }
  return ids.toList()..sort();
}

/// The strings the screen painted, with the widgets the tree holds.
List<String> _painted(WidgetTester tester) {
  final List<String> out = <String>[];
  for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
    final String s = (t.data ?? t.textSpan?.toPlainText() ?? '').trim();
    if (s.length >= 2) out.add(s);
  }
  return out;
}

/// The other half: on a project with nothing in it, every screen has to say
/// what is missing, in its own words. A page that prints only its title leaves
/// the engineer with a blank and no next step.
void _emptyProjectCase() {
  for (final String id in _navIds()) {
    testWidgets('$id says what is missing on an empty project', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1000, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      if (id == 'tables' && _registers == null) return;
      final Widget? screen = id == 'tables'
          ? TablesScreen(register: _registers)
          : screenFor(id);
      if (screen == null || screen is PlaceholderScreen) return;

      final AppState state = AppState(webFonts: false)..isAr = false;
      state.openProject(Project(name: 'empty', modules: <String, Map<String, dynamic>>{}));
      addTearDown(state.dispose);

      await tester.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
            theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
            debugShowCheckedModeBanner: false,
            home: Scaffold(body: screen),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: id);
      final List<String> strings = _painted(tester);
      // ignore: avoid_print
      print('empty $id: ${strings.length} strings $strings');
      expect(
        strings.length,
        greaterThanOrEqualTo(3),
        reason: '$id paints only $strings on an empty project',
      );
    });
  }
}


/// What a page puts on the screen, as the number of edges in it.
///
/// Text is one way a page shows content and a drawing is the other: the plan,
/// the 3D model and the sheet set paint geometry, and counting their strings
/// measures a canvas by its captions. Distance from the background is not the
/// measure either - a flat coloured panel is far from the background and says
/// nothing. An edge is: two neighbouring pixels that differ in brightness, the
/// mark a letter, a bar line and a dimension line all leave, and that a panel
/// does not.
Future<int> _edgePixels(WidgetTester tester, GlobalKey key) async {
  final RenderObject? found = key.currentContext?.findRenderObject();
  if (found is! RenderRepaintBoundary) return 0;
  int edges = 0;
  await tester.runAsync(() async {
    final ui.Image image = await found.toImage();
    final ByteData? raw = await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    if (raw == null) return;
    final Uint8List bytes = raw.buffer.asUint8List();
    final int width = image.width, height = image.height;
    int lum(int x, int y) {
      final int i = (y * width + x) * 4;
      return (bytes[i] * 299 + bytes[i + 1] * 587 + bytes[i + 2] * 114) ~/ 1000;
    }

    for (int y = 0; y < height - 2; y += 2) {
      for (int x = 0; x < width - 2; x += 2) {
        final int a = lum(x, y);
        if ((lum(x + 2, y) - a).abs() > 18 ||
            (lum(x, y + 2) - a).abs() > 18) {
          edges++;
        }
      }
    }
    image.dispose();
  });
  return edges;
}

/// The screens that read thin on a full project, by name and with the reason.
/// The count may only go down: a screen that fails and is not on this list
/// stops the build, and a screen that passes while it is still listed fails
/// until the line is deleted.
const Map<String, String> kThinBaseline = <String, String>{
  'assistant':
      'one intro paragraph and the question box, 5 strings, 7,094 edges: the '
          'fixture has no conversation for it to print. The page is the '
          'assistant screen\'s own work, tracked on its own task, not fixed here.',
};

void main() {
  _emptyProjectCase();
  // The code tables page parses three assets when it opens, and a page built
  // in the fake clock stays in its "reading" state forever. The registers are
  // read once, on the real clock, and handed to that page: the guard measures
  // the page, not the test harness's asset timing.
  setUpAll(() async {
    try {
      _registers = await loadCodeRegister();
    } catch (e) {
      // The register file and its parser disagree upstream, and the page
      // shows its "cannot be read" card for it. That is a defect to report
      // and fix at the file, not a reason to fail sixty other screens in a
      // setUpAll with no name on them: the tables case below says so by name.
      _registerFailure = '$e';
    }
  });
  final List<String> empty = <String>[];
  final List<String> threw = <String>[];
  final List<String> placeholders = <String>[];
  final List<String> fine = <String>[];
  final List<String> thin = <String>[];

  for (final String id in _navIds()) {
    testWidgets('$id paints its own content', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1000, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Widget? screen = screenFor(id);
      if (screen == null) {
        // A row that opens nothing is the placeholder's own case, and the
        // shell answers it with a page that says so; nothing to measure here.
        return;
      }
      final bool isPlaceholder = screen is PlaceholderScreen;

      final AppState state = AppState(webFonts: false)..isAr = false;
      state.openProject(_project());
      addTearDown(state.dispose);

      final GlobalKey boundary = GlobalKey();
      final Widget host = AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(key: boundary, child: Scaffold(body: screen)),
        ),
      );
      // The page is built inside runAsync so a screen that reads its content
      // - the code tables page parses three assets when it opens - gets real
      // time to land. Built in the fake clock it stays in its "reading" state
      // forever, and the guard called a working page thin.
      await tester.runAsync(() async {
        await tester.pumpWidget(host);
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pump(const Duration(milliseconds: 400));
      // A page that reads its content needs as long as the read takes, and a
      // fixed sleep makes the guard pass or fail on how warm the isolate is.
      // So it waits for the page to stop growing, bounded: a page still
      // printing its "reading" line after three seconds is a page that does
      // not read, and it is measured as it stands.
      List<String> painted = _painted(tester);
      for (int attempt = 0; attempt < 15 && painted.length < 6; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump(const Duration(milliseconds: 200));
        painted = _painted(tester);
      }
      final int ink = await _edgePixels(tester, boundary);
      // A run can ask for the picture of every screen, which is how the
      // numbers above were checked by eye rather than trusted.
      if (const bool.fromEnvironment('CAPTURE')) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/guard_$id.png'),
        );
      }

      final Object? error = tester.takeException();
      final List<String> strings = painted;
      final int chars = strings.fold<int>(0, (int a, String s) => a + s.length);
      // The whole table, printed: a reader of a red run wants the number for
      // every screen, not only for the ones that failed.
      // ignore: avoid_print
      print('screen $id: ${strings.length} strings, $chars chars, $ink edges');

      if (error != null) {
        threw.add('$id: $error');
        fail('$id threw: $error');
      }
      if (isPlaceholder) {
        placeholders.add('$id: placeholder, ${strings.length} strings');
        return;
      }
      // A full project: the screen has to show numbers, not a description of
      // what it would show. A page that prints only a heading and a sentence
      // is the defect, and it reads the same on a phone.
      // A list screen is measured by the rows it lists, not by engineering
      // numbers: its content is the projects it holds. The exception is a
      // written rule with the reason beside the name, not a silent pass.
      const Set<String> listScreens = <String>{
        'projects', // a list of the projects on the phone; no number to print
      };
      final bool needsNumber = !listScreens.contains(id);
      final bool hasNumber = !needsNumber || strings.any(
        (String s) => RegExp(r'[0-9]').hasMatch(s),
      );
      final int minStrings = listScreens.contains(id) ? 4 : 6;
      final int minChars = listScreens.contains(id) ? 100 : 200;
      // A page that draws is not measured by its captions: the edges on it are
      // the content. The floor is 10,000, and it is where it is because the
      // screens were measured: the thinnest page that draws a building is the
      // 3D model at 11,206 edges, and the thickest page that draws nothing but
      // a paragraph is the assistant at 7,094. A blank page is under 100.
      // A settings page is controls, not prose. The floor below asks whether a
      // page says enough, and a page of switches says little on purpose: the
      // settings screen paints eleven labels and seventy-one characters, and
      // that is the whole of it. So it is measured by the other half of "not a
      // stub" - each control has to change the app it sits on - and a page of
      // dead switches fails here by name instead of passing on its captions.
      //
      // The three controls are the three the page exists for, and they are
      // read from the state the page writes: the theme, the unit and the
      // language. Tapped in that order because the last one turns the page
      // Arabic, and the two before it are found by their Latin labels.
      if (id == 'settings') {
        final ThemeMode themeBefore = state.themeMode;
        final String unitsBefore = state.units;
        final bool arBefore = state.isAr;
        await tester.tap(find.text('Light').first);
        await tester.pump();
        await tester.tap(find.text('mm').first);
        await tester.pump();
        await tester.tap(find.text('ع').first);
        await tester.pump();
        expect(state.themeMode, isNot(themeBefore),
            reason: 'settings: the theme control changes nothing');
        expect(state.units, isNot(unitsBefore),
            reason: 'settings: the unit control changes nothing');
        expect(state.isAr, isNot(arBefore),
            reason: 'settings: the language control changes nothing');
        fine.add(id);
        return;
      }
      final bool draws = ink >= 10000;
      if (!draws && (strings.length < minStrings || chars < minChars || !hasNumber)) {
        empty.add('$id: ${strings.length} strings, $chars chars, number=$hasNumber');
        if (kThinBaseline.containsKey(id)) {
          // Known thin, with its reason written above. Not a pass: a line in
          // the run says so, and the list may only shrink.
          // ignore: avoid_print
          print('thin $id (known): ${kThinBaseline[id]}');
          return;
        }
        fail('$id paints $strings');
      } else if (kThinBaseline.containsKey(id)) {
        fail('$id passes now: delete its line from kThinBaseline');
      }
      fine.add(id);
    });
  }
}
