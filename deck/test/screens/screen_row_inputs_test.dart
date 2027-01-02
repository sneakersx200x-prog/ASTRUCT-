// Do the seven pages that move nothing when typed into take their input
// through a row you tap?
//
// The census types into every TextField on a page. A page whose real input is a
// row that opens an editor - the wall page's Lf, k, support case and bracing
// class are four such rows - comes back as "fields, nothing moved", which reads
// as dead when it is not. This asks that question on its own, with the editor
// driven the way a reader drives it: tap the row, type, press Save, come back,
// and read the page's numbers again.
//
// A row that opens an editor and changes nothing when its value is saved is not
// evidence of an input; the numbers have to move. The value written is ten per
// cent off the one already there, so the page stays in the same range.
@Tags(<String>['golden'])
library;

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

const List<String> kSilent = <String>[
  'assistant',
  'columns',
  'combined_footing',
  'geotech',
  'project',
  'tie_beams',
  'walls',
];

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

/// The page's numbers, and only its numbers: the sentence a page prints as a
/// result carries digits, its furniture does not.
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

ScrollableState? _vertical(WidgetTester t) {
  for (final Element e in find.byType(Scrollable).evaluate()) {
    final ScrollableState s = (e as StatefulElement).state as ScrollableState;
    if (s.position.axis == Axis.vertical) return s;
  }
  return null;
}

void main() {
  setUpAll(_fonts);
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  final List<String> lines = <String>[];
  tearDownAll(() {
    // ignore: avoid_print
    for (final String l in lines) {
      print('ROW $l');
    }
  });

  for (final String id in kSilent) {
    testWidgets('row input: $id', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Directory dir = Directory('/tmp/row-inputs/$id');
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

      Future<void> settle([int rounds = 5]) async {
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

      final Set<String> before = _digits(tester);
      String opened = 'none';
      bool moved = false;

      for (int step = 0; step < 10 && !moved; step++) {
        final List<Element> rows = find
            .descendant(
                of: find.byType(AppShell),
                matching: find.byWidgetPredicate((Widget w) => w is InkWell))
            .evaluate()
            .toList();
        for (final Element e in rows) {
          if (moved) break;
          final InkWell w = e.widget as InkWell;
          if (w.onTap == null) continue;
          final String label = (find
                      .descendant(of: find.byWidget(w), matching: find.byType(Text))
                      .evaluate()
                      .map((Element t) => (t.widget as Text).data ?? '')
                      .firstWhere((String s) => s.trim().isNotEmpty,
                          orElse: () => '') as String)
              .trim();
          try {
            await tester.tap(find.byWidget(w), warnIfMissed: false);
          } catch (_) {
            continue;
          }
          await pump();
          await settle(3);
          // The editor is a page with one field and one Save.
          final Finder save = find.byType(FilledButton);
          final Finder field = find.byType(TextField);
          if (save.evaluate().isEmpty || field.evaluate().isEmpty) {
            if (state.navId != id) {
              state.setNav(id);
              await pump();
              await settle(2);
            }
            continue;
          }
          opened = label;
          final TextEditingController? c =
              tester.widget<TextField>(field.first).controller;
          final double? v = double.tryParse((c?.text ?? '').trim());
          final String value = v == null || v == 0
              ? '3200'
              : (v * 0.9).round().toString();
          try {
            await tester.enterText(field.first, value);
            await pump();
            await tester.tap(save.first, warnIfMissed: false);
            await pump();
            await settle(3);
          } catch (_) {}
          final Set<String> after = _digits(tester);
          if (before.length != after.length ||
              before.difference(after).isNotEmpty ||
              after.difference(before).isNotEmpty) {
            moved = true;
            lines.add('id=$id row="$label" value=$value moved=true '
                'before=${before.length} after=${after.length}');
          }
          if (!moved) {
            lines.add('id=$id row="$label" value=$value moved=false');
          }
        }
        final ScrollableState? s = _vertical(tester);
        if (s == null) break;
        final double from = s.position.pixels;
        try {
          s.position.jumpTo((from + 500).clamp(0.0, s.position.maxScrollExtent));
        } catch (_) {
          break;
        }
        await pump();
        await settle(2);
        if ((_vertical(tester)?.position.pixels ?? 0) == from) break;
      }
      if (!moved) {
        lines.add('id=$id row="$opened" moved=false (no row moved a number)');
      }
      // ignore: avoid_print
      print('ROW id=$id opened="$opened" moved=$moved');
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
