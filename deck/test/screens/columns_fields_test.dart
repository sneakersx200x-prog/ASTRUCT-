// The columns page: does the number reach the project, and does the page read it?
//
// The census types into the page's three fields and finds the page printing the
// same numbers. That is two different failures wearing one face:
//
//   * the field does not write, so the project never gets the value;
//   * the field writes, and the design the page prints was built before the
//     write and is not rebuilt after it.
//
// This asks both, per field: what the field is called, what it held, what was
// typed, which key of the project changed (read back from the project itself,
// not inferred from the page), and whether the page's numbers moved.
@Tags(<String>['golden'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/census_project.dart';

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

Set<String> _digits(WidgetTester t) {
  final Set<String> out = <String>{};
  for (final Element e in find
      .descendant(of: find.byType(AppShell), matching: find.byType(Text))
      .evaluate()) {
    final Text w = e.widget as Text;
    final String? d = w.data;
    if (d != null && RegExp(r'\d').hasMatch(d)) out.add(d.trim());
    final InlineSpan? s = w.textSpan;
    if (s != null) {
      final String p = s.toPlainText();
      if (RegExp(r'\d').hasMatch(p)) out.add(p.trim());
    }
  }
  return out;
}

/// Every value the project holds, flattened to `module.key = value` so a diff
/// names the key that changed.
Map<String, String> _flat(Project p) {
  final Map<String, String> out = <String, String>{};
  for (final MapEntry<String, Map<String, dynamic>> m in p.modules.entries) {
    for (final MapEntry<String, dynamic> v in m.value.entries) {
      out['${m.key}.${v.key}'] = jsonEncode(v.value);
    }
  }
  return out;
}

List<String> _diff(Map<String, String> a, Map<String, String> b) {
  final List<String> out = <String>[];
  for (final String k in <String>{...a.keys, ...b.keys}) {
    if (a[k] != b[k]) out.add('$k: ${a[k]} -> ${b[k]}');
  }
  return out;
}

void main() {
  setUpAll(_fonts);
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  testWidgets('the columns page, field by field', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Directory dir = Directory('/tmp/columns-probe');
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

    Future<void> pump([Duration d = Duration.zero]) async {
      await tester.pump(d);
      tester.takeException();
    }

    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const AppShell(),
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

    state.setNav('columns');
    await pump();
    await pump(const Duration(milliseconds: 400));
    await settle(4);

    // The page's fields are under the fold: the top viewport holds none. Walk
    // it the way the census walks it.
    ScrollableState? scroller() {
      for (final Element e in find.byType(Scrollable).evaluate()) {
        final ScrollableState st = (e as StatefulElement).state as ScrollableState;
        if (st.position.axis == Axis.vertical) return st;
      }
      return null;
    }

    final Set<String> seenFields = <String>{};
    final List<Finder> toType = <Finder>[];
    for (int step = 0; step < 14; step++) {
      final int n = find.byType(TextField).evaluate().length;
      for (int i = 0; i < n; i++) {
        final Finder f = find.byType(TextField).at(i);
        final TextField w = tester.widget<TextField>(f);
        final String id = '${w.controller?.hashCode}';
        if (seenFields.add(id)) toType.add(f);
      }
      final ScrollableState? sc = scroller();
      if (sc == null) break;
      final double from = sc.position.pixels;
      try {
        sc.position.jumpTo((from + 400).clamp(0.0, sc.position.maxScrollExtent));
      } catch (_) {}
      await pump();
      await settle(2);
      if ((scroller()?.position.pixels ?? 0) == from) break;
    }
    // ignore: avoid_print
    print('COL fields=${toType.length} pageDigits=${_digits(tester).length}');

    for (int i = 0; i < toType.length; i++) {
      final Finder f = toType[i];
      try {
        await tester.ensureVisible(f);
        await pump();
        await settle(2);
      } catch (_) {}
      final TextField w = tester.widget<TextField>(f);
      final String label = w.decoration?.labelText ?? '';
      final String was = w.controller?.text ?? '';
      final double? v = double.tryParse(was.trim());
      final String value = v == null || v == 0 ? '450' : (v * 0.9).round().toString();

      final Map<String, String> before = _flat(project);
      final Set<String> digitsBefore = _digits(tester);

      await tester.enterText(f, value);
      await pump();
      try {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      } catch (_) {}
      await pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await pump();
      await settle(6);

      final List<String> changed = _diff(before, _flat(project));
      final Set<String> digitsAfter = _digits(tester);
      final List<String> appeared = digitsAfter.difference(digitsBefore).toList();
      final List<String> gone = digitsBefore.difference(digitsAfter).toList();
      // ignore: avoid_print
      print('COL f$i label="$label" was="$was" wrote=$value '
          'project=${changed.isEmpty ? "no change" : changed.take(3).join(" ; ")} '
          'page=${appeared.isEmpty && gone.isEmpty ? "same" : "moved"}');
      if (appeared.isNotEmpty || gone.isNotEmpty) {
        // ignore: avoid_print
        print('COL f$i appeared=${appeared.take(5).join(" | ")} '
            'gone=${gone.take(5).join(" | ")}');
      }
    }

    final Set<String> end = _digits(tester);
    // ignore: avoid_print
    print('COL end pageDigits=${end.length} navId=${state.navId}');
  }, timeout: const Timeout(Duration(minutes: 6)));
}
