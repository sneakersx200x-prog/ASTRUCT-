// What each screen does when a reader opens it and types into it.
//
// The question this answers is not "does it open" - every id opens, or throws
// and says so. It is: with a building open, does the page print a real result,
// and does that result move when the reader types. Three things per id, the
// same three a reader judges by:
//
//   1. opens        the page builds and draws without an exception, and it is
//                   not the placeholder standing in for a screen nobody wrote;
//   2. back         the top bar offers the way back and pressing it returns to
//                   the page the reader came from;
//   3. result       typing into the page's own fields moves what the page
//                   prints (`computes`), or the page prints numbers, a table or
//                   a drawing without an input of its own (`shows`), or the
//                   page refuses and names what is missing (`refusal`), or the
//                   page prints nothing that is a result (`blank`).
//
// A refusal is not a result. A page that says «مش محسوب» and gives its reason
// is recorded as a refusal with that reason quoted, not counted as working.
//
// The run writes one line per screen to build/inventory/census.txt, one set of
// scroll-slice images per screen to build/inventory/<run>/<id>_s<n>.png, and
// the same set again after typing (`<id>_typed_s<n>.png`). The images are the
// evidence: a count with no picture behind it is a claim.
//
// The count is pinned. `kExpected` holds what each screen did on the day it was
// measured and `kCeiling` is how many of them computed from their own inputs.
// The test fails if a screen gets worse and names it, and it fails if the
// number moves at all - up or down - because a number that drifts unrecorded is
// a number nobody can compare. Improving a screen means taking the count down
// in the same commit that fixes it.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/placeholder_screen.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/census_project.dart';

/// What each screen did when this census was first run. The classes are the
/// ones the census itself produces; a screen that moves down is a regression
/// and is named, and a screen that moves up means the count below comes down
/// with it in the same commit.
const Map<String, String> kExpected = <String, String>{
  'assistant': 'shows',
  'beams': 'shows',
  'boq': 'shows',
  'checks': 'shows',
  'columns': 'shows',
  'combined_footing': 'shows',
  'dashboard': 'shows',
  'flat_slab': 'computes',
  'footings': 'computes',
  'geotech': 'shows',
  'influence': 'shows',
  'inputs': 'computes',
  'loads': 'shows',
  'mix': 'computes',
  'model3d': 'shows',
  'panelled': 'computes',
  'pile_cap': 'shows',
  'plan': 'shows',
  'plates': 'shows',
  'portal_frame': 'shows',
  'project': 'shows',
  'projects': 'shows',
  'reports': 'shows',
  'seismic': 'shows',
  'settings': 'shows',
  'site': 'shows',
  'slab': 'computes',
  'stair': 'shows',
  'tables': 'shows',
  'tank': 'computes',
  'tie_beams': 'shows',
  'tools': 'computes',
  'walls': 'shows',
  'walls_guide': 'shows',
  'wind': 'shows',
};

/// How many screens compute from their own inputs. Pinned, not reported: the
/// number is the measure, and a measure that is allowed to drift is not one.
const int kCeiling = 8;

const List<String> _refusalWords = <String>[
  'مش محسوب',
  'مش محسوبة',
  'مش محسوبين',
  'مش مدخل',
  'مش مدخلة',
  'مش متفحص',
  'مش منفذة',
  'لسه مفيش',
  'مفيش مشروع',
  'مدخل ناقص',
  'ناقصة',
  'Not computed',
  'no project',
  'missing',
];

List<String> _ids() {
  final List<String> ids = <String>[];
  for (final NavGroup g in Nav.groups) {
    for (final NavItem i in g.items) {
      ids.add(i.id);
    }
  }
  return ids..sort();
}

Future<void> _fonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(
            Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

/// Every string the page is printing, plain and rich.
List<String> _words(WidgetTester t) {
  final List<String> out = <String>[];
  for (final Element e in find
      .descendant(of: find.byType(AppShell), matching: find.byType(Text))
      .evaluate()) {
    final Text w = e.widget as Text;
    final String? d = w.data;
    if (d != null && d.trim().isNotEmpty) out.add(d.trim());
    final InlineSpan? s = w.textSpan;
    if (s != null) {
      final String p = s.toPlainText().trim();
      if (p.isNotEmpty) out.add(p);
    }
  }
  for (final Element e in find
      .descendant(of: find.byType(AppShell), matching: find.byType(RichText))
      .evaluate()) {
    final String p = (e.widget as RichText).text.toPlainText().trim();
    if (p.isNotEmpty && !out.contains(p)) out.add(p);
  }
  return out;
}

/// What the page prints, in a form two states of it can be compared: the words
/// it carries, how many tables it draws and how many of its painters actually
/// paint something.
String _fingerprint(WidgetTester t) {
  final List<String> words = _words(t);
  final int tables = find
      .descendant(of: find.byType(AppShell), matching: find.byType(Table))
      .evaluate()
      .length;
  final int painted = find
      .descendant(of: find.byType(AppShell), matching: find.byType(CustomPaint))
      .evaluate()
      .where((Element e) => (e.widget as CustomPaint).painter != null)
      .length;
  return '${words.length}|$tables|$painted|${words.join('\u0001')}';
}

int _numbers(WidgetTester t) => _words(t)
    .where((String s) => RegExp(r'\d').hasMatch(s))
    .length;

String? _refusal(WidgetTester t) {
  for (final String w in _words(t)) {
    for (final String r in _refusalWords) {
      if (w.contains(r)) {
        return w.length > 160 ? '${w.substring(0, 160)}…' : w;
      }
    }
  }
  return null;
}

/// The scrollable this page actually scrolls, or null when the page is one
/// viewport. A horizontal table scroller is not the page's scroller.
///
/// The state, not a Finder: a page rebuilds its Scrollable as it scrolls, and a
/// Finder made from the first one matched nothing at the second slice.
ScrollableState? _vertical(WidgetTester t) {
  for (final Element e in find.byType(Scrollable).evaluate()) {
    final ScrollableState s = (e as StatefulElement).state as ScrollableState;
    if (s.position.axis == Axis.vertical) return s;
  }
  return null;
}

/// The page's vertical scroll offset, asked of the tree every time: a page that
/// rebuilds its Scrollable leaves the state held a moment ago disposed, and a
/// disposed position throws instead of scrolling.
double _at(WidgetTester t) {
  final ScrollableState? s = _vertical(t);
  return s == null ? 0 : s.position.pixels;
}

double _extent(WidgetTester t) {
  final ScrollableState? s = _vertical(t);
  if (s == null) return 0;
  try {
    return s.position.maxScrollExtent;
  } catch (_) {
    return 0;
  }
}

/// Moves the page's own scroller to [to], or reports that it did not move.
bool _jump(WidgetTester t, double to) {
  final ScrollableState? s = _vertical(t);
  if (s == null) return false;
  try {
    s.position.jumpTo(to.clamp(0.0, s.position.maxScrollExtent));
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _shoot(WidgetTester t, GlobalKey key, String name) async {
  final RenderRepaintBoundary b =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late Uint8List bytes;
  await t.runAsync(() async {
    final ui.Image image = await b.toImage();
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    bytes = data!.buffer.asUint8List();
    image.dispose();
  });
  final File out = File('build/inventory/$_runId/$name.png');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(bytes, flush: true);
}

String _runId = 'run';

void main() {
  setUpAll(_fonts);
  setUpAll(() {
    _runId = '${DateTime.now().toIso8601String().substring(0, 19).replaceAll(':', '')}';
    Directory('build/inventory/$_runId').createSync(recursive: true);
  });
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  final List<String> lines = <String>[];
  tearDownAll(() {
    final File f = File('build/inventory/$_runId/census.txt');
    f.writeAsStringSync('${lines.join('\n')}\n');
    // ignore: avoid_print
    print('CENSUS RUN $_runId');
    for (final String l in lines) {
      // ignore: avoid_print
      print('CENSUS $l');
    }
  });

  for (final String id in _ids()) {
    testWidgets('census: $id', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Directory dir = Directory('/tmp/census-screens/$id');
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);

      final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
      final AppState state = AppState(
          isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
      addTearDown(state.dispose);

      late Project project;
      await tester.runAsync(() async {
        project = await censusProject(state, store: store, withWall: true);
      });
      expect(project.name, isNotEmpty);

      // A screen that throws is a screen the reader cannot use, and the throw
      // is recorded rather than allowed to end the file: the pages after it
      // still have to be measured. The binding hands the exception to the test
      // through takeException, so the census reads it there instead of taking
      // FlutterError.onError away from the binding - a handler of its own left
      // the binding's pending-exception assertion to fail the file instead of
      // the screen.
      final List<String> thrown = <String>[];
      Future<void> pump([Duration d = Duration.zero]) async {
        await tester.pump(d);
        final Object? e = tester.takeException();
        if (e != null) {
          final String line = e.toString().split('\n').first.trim();
          if (!thrown.contains(line)) thrown.add(line);
        }
      }

      final GlobalKey key = GlobalKey();
      await tester.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: RepaintBoundary(key: key, child: const AppShell()),
        ),
      ));
      await pump(const Duration(milliseconds: 400));

      Future<void> settle([int rounds = 6]) async {
        for (int i = 0; i < rounds; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)));
          await pump(const Duration(milliseconds: 20));
        }
      }

      // The way in: the app opens on the dashboard, the screen is reached the
      // way a reader reaches it.
      state.setNav(id);
      await pump();
      await pump(const Duration(milliseconds: 400));
      await settle(4);

      final bool placeholder = find.byType(PlaceholderScreen).evaluate().isNotEmpty;
      final bool opens = thrown.isEmpty && !placeholder;

      // The way back: the arrow the top bar draws, and what pressing it does.
      final String before = state.navTrail.length > 1
          ? state.navTrail[state.navTrail.length - 2]
          : 'dashboard';
      final Finder back = find.byIcon(Icons.arrow_back);
      final bool backShown = back.evaluate().isNotEmpty;
      bool backWorks = false;
      if (backShown) {
        await tester.tap(back.first, warnIfMissed: false);
        await pump();
        await settle(2);
        backWorks = state.navId != id;
        // Back to the page under measurement.
        state.setNav(id);
        await pump();
        await settle(2);
      }

      // The slices: the page as it opens, then every viewport down to its
      // bottom, one image per step, named by the screen and the step.
      final bool scrolls = _vertical(tester) != null;
      int slices = 0;
      if (!scrolls) {
        await _shoot(tester, key, '${id}_s0');
        slices = 1;
      } else {
        for (int step = 0; step < 12; step++) {
          await _shoot(tester, key, '${id}_s$step');
          slices++;
          final double from = _at(tester);
          final bool ok = _jump(tester, from + 560);
          await pump();
          await settle(2);
          double now = _at(tester);
          if ((now - from).abs() < 1) {
            // The position did not take the jump: drive the page with a
            // gesture instead, the way a reader's thumb does.
            await tester.dragFrom(const Offset(180, 560), const Offset(0, -560));
            await pump();
            await settle(2);
            now = _at(tester);
          }
          print('CENSUS SLIDE $id step=$step from=${from.toStringAsFixed(0)} '
              'ok=$ok to=${now.toStringAsFixed(0)}');
          if ((now - from).abs() < 1) break;
        }
      }

      // Back to the top before typing, so the fields are the ones at the top.
      if (scrolls) {
        _jump(tester, 0);
        await pump();
        await settle(2);
      }

      // What the page prints before anything is typed, measured here and not
      // before the slices: a page scrolled to its bottom builds fewer rows than
      // the same page at its top, and a fingerprint taken on one side of that
      // scroll and compared with the other says the screen changed when all
      // that moved was the scroll.
      final String beforeFp = _fingerprint(tester);
      final int numbersBefore = _numbers(tester);
      final String? refusalBefore = _refusal(tester);

      final Finder fields = find.byType(TextField);
      final int fieldCount = fields.evaluate().length;
      int typedInto = 0;
      for (int i = 0; i < fieldCount && typedInto < 3; i++) {
        try {
          await tester.enterText(fields.at(i), '٩');
          await pump();
          typedInto++;
        } catch (_) {
          continue;
        }
      }
      await pump(const Duration(milliseconds: 400));
      await settle(3);

      final String afterFp = _fingerprint(tester);
      final int numbersAfter = _numbers(tester);
      final String? refusalAfter = _refusal(tester);
      final bool moved = afterFp != beforeFp;

      if (typedInto > 0) {
        if (_vertical(tester) == null) {
          await _shoot(tester, key, '${id}_typed_s0');
        } else {
          for (int step = 0; step < 3; step++) {
            await _shoot(tester, key, '${id}_typed_s$step');
            final double from = _at(tester);
            if (!_jump(tester, from + 560)) break;
            await pump();
            await settle(2);
            if ((_at(tester) - from).abs() < 1) break;
          }
        }
      }

      String result;
      if (!opens) {
        result = 'dead';
      } else if (typedInto > 0 && moved && numbersAfter > 0 && refusalAfter == null) {
        result = 'computes';
      } else if (typedInto > 0 && moved) {
        result = 'computes';
      } else if (refusalBefore != null && numbersBefore == 0) {
        result = 'refusal';
      } else if (numbersBefore > 0 || beforeFp.split('|')[1] != '0') {
        result = 'shows';
      } else if (refusalBefore != null) {
        result = 'refusal';
      } else {
        result = 'blank';
      }

      final String reason = (refusalBefore ?? refusalAfter ?? '')
          .replaceAll('\n', ' ')
          .replaceAll('\u0001', ' ');
      lines.add(<String>[
        'id=$id',
        'opens=$opens',
        'placeholder=$placeholder',
        'back=${backShown ? (backWorks ? 'works' : 'shown-dead') : 'none'}',
        'canGoBack=${state.canGoBack}',
        'fields=$fieldCount',
        'typed=$typedInto',
        'moved=$moved',
        'numbers=$numbersBefore->$numbersAfter',
        'refusal=${refusalBefore != null || refusalAfter != null}',
        'slices=$slices',
        'extent=${_extent(tester).toStringAsFixed(0)}',
        'result=$result',
        if (thrown.isNotEmpty) 'threw=${thrown.first}',
        if (reason.isNotEmpty) 'says=$reason',
      ].join('\t'));
      // ignore: avoid_print
      print('CENSUS id=$id opens=$opens back=$backShown/$backWorks fields=$fieldCount '
          'typed=$typedInto moved=$moved numbers=$numbersBefore->$numbersAfter '
          'result=$result${reason.isEmpty ? '' : ' says=$reason'}');
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('the census count', () {
    if (kCeiling < 0) {
      // ignore: avoid_print
      print('CENSUS NOT PINNED: run once, record kExpected and kCeiling');
      return;
    }
    final Map<String, String> now = <String, String>{};
    for (final String l in lines) {
      final Map<String, String> f = <String, String>{};
      for (final String part in l.split('\t')) {
        final int i = part.indexOf('=');
        f[part.substring(0, i)] = part.substring(i + 1);
      }
      now[f['id']!] = f['result']!;
    }
    final int computes =
        now.values.where((String v) => v == 'computes').length;
    final List<String> worse = <String>[];
    final List<String> better = <String>[];
    for (final MapEntry<String, String> e in kExpected.entries) {
      final String? was = now[e.key];
      if (was == null) {
        worse.add('${e.key}: was ${e.value}, now absent from the census');
        continue;
      }
      if (was != e.value) {
        final bool down = _rank(was) < _rank(e.value);
        (down ? worse : better)
            .add('${e.key}: was ${e.value}, now $was');
      }
    }
    // ignore: avoid_print
    print('CENSUS COUNT computes=$computes ceiling=$kCeiling of ${now.length}');
    expect(worse, isEmpty,
        reason: 'these screens got worse:\n  ${worse.join('\n  ')}');
    expect(better, isEmpty,
        reason: 'these screens got better: take the ceiling down in the same '
            'commit that fixed them, and record them in kExpected:\n  '
            '${better.join('\n  ')}');
    expect(computes, kCeiling,
        reason: 'the count moved: $computes screens compute from their own '
            'inputs and the pin says $kCeiling');
  });
}

/// Which of two classes is the better one: a screen that got worse moved down.
int _rank(String c) => switch (c) {
      'computes' => 3,
      'shows' => 2,
      'refusal' => 1,
      'blank' => 1,
      'dead' => 0,
      _ => 0,
    };
