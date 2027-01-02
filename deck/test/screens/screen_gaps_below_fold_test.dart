// What each screen names as missing, below the fold, on a project that holds
// the frame and nothing else.
//
// The first census opened a complete building - slab numbers, loads, cover, a
// wall - so a page that refuses because a card is empty had its card filled,
// and the sentences it prints about the missing parts were never on the page.
// Eighteen screens came back with no refusal in the first frame, and "no
// refusal in the first frame" is not "nothing missing": the card that names the
// gap can sit a thousand pixels down, and a list view does not build it until
// it is scrolled to.
//
// So this pass opens the same eighteen screens on a project that carries the
// frame only - no cover, no loads, no slab values, no wall, no footings, no
// soil - walks each page to its bottom, and collects every sentence that names
// something missing, with the slice it first appeared in. It does not judge
// whether the page responds to a field: that was measured by the first census
// and pinned by its ceiling. This one only collects names.
//
// Output: build/inventory/sparse/gaps.txt, one line per screen, and one image
// per viewport named `<screen>_sparse_s<n>.png`.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

/// The eighteen screens that printed no missing-input sentence in the first
/// frame of the full-project census.
const List<String> kScreens = <String>[
  'projects',
  'settings',
  'assistant',
  'plan',
  'influence',
  'walls_guide',
  'walls',
  'tie_beams',
  'combined_footing',
  'panelled',
  'stair',
  'wind',
  'seismic',
  'portal_frame',
  'tools',
  'plates',
  'reports',
  'tables',
];

/// The words a page uses when it is naming a gap rather than printing a value.
const List<String> _gapWords = <String>[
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
  'ناقص',
  'ناقصة',
  'Not computed',
  'no project',
  'missing',
  'not entered',
  'مش بتصمم',
  'مفيش مكان',
  'مفيش مسجّل',
  'مفيش مسجل',
  'مفيش حاجة',
  'افتح مشروع',
];

/// The frame and nothing else: the grid, the storeys, the members' sizes. No
/// cover, no loads, no slab values, no wall, no footing, no soil.
Project _frameOnly() => Project(
      name: 'الإطار فقط',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5, 5],
          'ySpans': <double>[6, 6],
          'floors': 5,
          'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
      },
    );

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

/// The sentences on the page that name a gap, cleaned of the direction marks
/// the Arabic layout puts around numbers.
List<String> _gaps(WidgetTester t) {
  final List<String> out = <String>[];
  for (final String w in _words(t)) {
    final String s = w.replaceAll(RegExp(r'[\u2066-\u2069]'), '');
    for (final String g in _gapWords) {
      if (s.contains(g)) {
        if (!out.contains(s)) out.add(s);
        break;
      }
    }
  }
  return out;
}

ScrollableState? _vertical(WidgetTester t) {
  for (final Element e in find.byType(Scrollable).evaluate()) {
    final ScrollableState s = (e as StatefulElement).state as ScrollableState;
    if (s.position.axis == Axis.vertical) return s;
  }
  return null;
}

double _at(WidgetTester t) {
  final ScrollableState? s = _vertical(t);
  if (s == null) return 0;
  try {
    return s.position.pixels;
  } catch (_) {
    return 0;
  }
}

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
  final File out = File('build/inventory/sparse/$name.png');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(bytes, flush: true);
}

void main() {
  setUpAll(_fonts);
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  final List<String> lines = <String>[];
  tearDownAll(() {
    Directory('build/inventory/sparse').createSync(recursive: true);
    File('build/inventory/sparse/gaps.txt')
        .writeAsStringSync('${lines.join('\n')}\n');
    // ignore: avoid_print
    for (final String l in lines) {
      print('GAP $l');
    }
  });

  for (final String id in kScreens) {
    testWidgets('gaps below the fold: $id', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final AppState state = AppState(
          isAr: true, themeMode: ThemeMode.light, webFonts: false);
      addTearDown(state.dispose);
      state.openProject(_frameOnly());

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
      await tester.pump(const Duration(milliseconds: 400));

      Future<void> settle([int rounds = 6]) async {
        for (int i = 0; i < rounds; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)));
          await pump(const Duration(milliseconds: 20));
        }
      }

      state.setNav(id);
      await pump();
      await pump(const Duration(milliseconds: 400));
      await settle(4);

      // Every gap sentence, and the first slice it was seen in. Slice 0 is the
      // first viewport - what the earlier census already looked at - so a
      // sentence whose first slice is above zero is one the fold was hiding.
      final Map<String, int> firstSeen = <String, int>{};
      // Every sentence of any length the page printed, with the slice it was
      // first seen in. The keyword list above is a first pass; the dump is what
      // the reader checks it against, because a gate card that says "this page
      // designs nothing until the project has a place" names a gap without
      // using any of the words.
      final Map<String, int> allSeen = <String, int>{};
      int slices = 0;
      final bool scrolls = _vertical(tester) != null;
      for (int step = 0; step < 14; step++) {
        for (final String g in _gaps(tester)) {
          firstSeen.putIfAbsent(g, () => step);
        }
        for (final String w in _words(tester)) {
          if (w.length >= 12) allSeen.putIfAbsent(w, () => step);
        }
        await _shoot(tester, key, '${id}_sparse_s$step');
        slices++;
        if (!scrolls) break;
        final double from = _at(tester);
        final bool ok = _jump(tester, from + 560);
        await pump();
        await settle(2);
        double now = _at(tester);
        if ((now - from).abs() < 1) {
          await tester.dragFrom(const Offset(180, 560), const Offset(0, -560));
          await pump();
          await settle(2);
          now = _at(tester);
        }
        if (!ok && (now - from).abs() < 1) break;
        if ((now - from).abs() < 1) break;
      }

      final List<String> below = <String>[];
      final List<String> firstFrame = <String>[];
      for (final MapEntry<String, int> e in firstSeen.entries) {
        (e.value == 0 ? firstFrame : below).add(e.key);
      }
      lines.add(<String>[
        'id=$id',
        'slices=$slices',
        'scrolls=$scrolls',
        'inFirstFrame=${firstFrame.length}',
        'belowFold=${below.length}',
        if (firstFrame.isNotEmpty) 'first=${firstFrame.join(' ‖ ')}',
        if (below.isNotEmpty) 'below=${below.join(' ‖ ')}',
        if (thrown.isNotEmpty) 'threw=${thrown.first}',
      ].join('\t'));
      // ignore: avoid_print
      print('GAP id=$id slices=$slices firstFrame=${firstFrame.length} '
          'belowFold=${below.length}');
      for (final String g in <String>[...firstFrame, ...below]) {
        // ignore: avoid_print
        print('GAP   $id [${firstSeen[g]}] $g');
      }
      int shown = 0;
      for (final MapEntry<String, int> e in allSeen.entries) {
        if (shown++ >= 40) break;
        // ignore: avoid_print
        print('TXT   $id [${e.value}] ${e.key}');
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
