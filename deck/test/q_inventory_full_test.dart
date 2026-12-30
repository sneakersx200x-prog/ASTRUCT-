// The inventory: every nav id, opened with a real project in it, measured and
// photographed at 360 wide in Arabic.
//
// Widget test only. What this file measures per screen: whether it threw, how
// many strings it printed, how many of those carry a digit, how many CustomPaint
// widgets it put on the tree, how many input fields, how many buttons, and
// whether the page still carries a refusal phrase with the project open.
//
// What it does NOT measure: whether a CustomPaint drew anything. A painter on
// the tree can paint nothing at all. That half is read off the pictures, by eye,
// and the report says so.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

import 'support/census_project.dart';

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
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

/// The phrases a page says when it has nothing to show. With a project open and
/// its numbers entered, a page that still says one of these is a page that has
/// not produced a result.
const List<String> _refusals = <String>[
  'مفيش مشروع مفتوح',
  'مش محسوب',
  'غير مدخل',
  'مش مدخل',
  'لسه مفيش',
  'ناقص',
  'No project',
];

void main() {
  setUpAll(_fonts);

  testWidgets('the inventory: 29 ids, one project, one picture each',
      (WidgetTester t) async {
    final Directory dir = Directory('/tmp/inv-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    t.view.physicalSize = const Size(360, 2000);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state = AppState(
        isAr: true, themeMode: ThemeMode.dark, webFonts: false, store: store);
    addTearDown(state.dispose);

    late Project project;
    await t.runAsync(() async {
      project = await censusProject(state, store: store, withWall: true);
    });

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
    await t.pump(const Duration(milliseconds: 400));

    Future<void> realWait([int rounds = 4]) async {
      for (int i = 0; i < rounds; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    // Every screen's own exception is caught and named, so one broken page does
    // not cost the other twenty-eight their measurement.
    String screenId = 'start-up';
    final List<String> thrown = <String>[];
    final void Function(FlutterErrorDetails)? previous = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails d) {
      final String line = d.exceptionAsString().split('\n').first.trim();
      thrown.add('$screenId: $line');
    };
    addTearDown(() => FlutterError.onError = previous);

    print('INV project=${project.name} floors=${project.maybeNumber('model', 'floors')} '
        'ids=${Nav.all.length}');
    final List<String> rows = <String>[];
    for (final NavItem item in Nav.all) {
      screenId = item.id;
      state.setNav(item.id);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await realWait(3);
      // A spinner is not the page.
      for (int i = 0; i < 30; i++) {
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
        await realWait(1);
      }
      final List<String> texts = find
          .descendant(of: find.byType(AppShell), matching: find.byType(Text))
          .evaluate()
          .map((Element e) => (e.widget as Text).data ?? '')
          .where((String s) => s.trim().isNotEmpty)
          .toList();
      final int numbers =
          texts.where((String s) => RegExp(r'\d').hasMatch(s)).length;
      final int paints = find
          .descendant(
              of: find.byType(AppShell), matching: find.byType(CustomPaint))
          .evaluate()
          .length;
      final int fields = find
          .descendant(
              of: find.byType(AppShell), matching: find.byType(TextField))
          .evaluate()
          .length;
      final int buttons = find
          .descendant(of: find.byType(AppShell), matching: find.byType(InkWell))
          .evaluate()
          .length;
      final bool refusal = texts.any((String s) =>
          _refusals.any((String r) => s.contains(r)));
      final String line = 'INV ${item.id} texts=${texts.length} numbers=$numbers '
          'paint=$paints fields=$fields buttons=$buttons refusal=$refusal';
      rows.add(line);
      print(line);
      print('INV ${item.id} first=${texts.take(6).join(" | ")}');
      var ext = -1.0;
      for (final Element e in find.byType(Scrollable).evaluate()) {
        final ScrollableState st = (e as StatefulElement).state as ScrollableState;
        if (st.position.maxScrollExtent > ext) ext = st.position.maxScrollExtent;
      }
      // ignore: avoid_print
      print('INVX ${item.id} extent=${ext.toStringAsFixed(0)}');
      // Any run of two or more Latin words in a rendered line is a sentence
      // fragment in the wrong language, whether or not Arabic shares the line.
      // What this measures: the rendered text only. It does not measure whether
      // the fragment is a word (a defect) or a symbol pair (not one), so the
      // unit/symbol list below carries that judgement and is the thing to widen.
      const units = <String>{
        'mm', 'cm', 'm', 'm2', 'm3', 'mm2', 'kN', 'kNm', 'kg', 'MPa', 'N',
        'mm²', 'm²', 'm³', 'kN/m2', 'kN/m²', 'N/mm2', 'N/mm²', '%', 'x', 'X',
        'Y', 'Z', 'D', 'L', 'E', 'W', 'T', 'U', 'C', 'B', 'A', 'P', 'M', 'H',
      };
      final runs = <String>[];
      for (final String t in texts) {
        for (final RegExpMatch m
            in RegExp(r"[A-Za-z][A-Za-z'\u2019\-]*([ ,]+[A-Za-z][A-Za-z'\u2019\-]*)+")
                .allMatches(t)) {
          final words = m
              .group(0)!
              .split(RegExp(r'[ ,]+'))
              .where((String w) => w.isNotEmpty)
              .toList();
          if (words.length < 2) continue;
          final words_ = words.where((String w) => !units.contains(w)).length;
          if (words_ < 1) continue;
          runs.add(t.trim());
          break;
        }
      }
      if (runs.isNotEmpty) {
        // ignore: avoid_print
        print('INVL ${item.id} :: ${runs.take(6).join(" ~ ")}');
      }
      await expectLater(find.byType(AppShell),
          matchesGoldenFile('../shots/invfull/${item.id}.png'));
    }
    FlutterError.onError = previous;
    print('INV thrown=${thrown.length} ${thrown.join(" ;; ")}');
    print('INV summary rows=${rows.length}');
    final int withNumbers = rows.where((String r) {
      final int n = int.parse(RegExp(r'numbers=(\d+)').firstMatch(r)!.group(1)!);
      return n > 0;
    }).length;
    final int withPaint = rows.where((String r) {
      final int n = int.parse(RegExp(r'paint=(\d+)').firstMatch(r)!.group(1)!);
      return n > 0;
    }).length;
    final int withFields = rows.where((String r) {
      final int n = int.parse(RegExp(r'fields=(\d+)').firstMatch(r)!.group(1)!);
      return n > 0;
    }).length;
    final int withRefusal = rows.where((String r) => r.contains('refusal=true')).length;
    print('INV TOTALS withNumbers=$withNumbers withPaint=$withPaint '
        'withFields=$withFields withRefusal=$withRefusal thrown=${thrown.length}');
  });
}
