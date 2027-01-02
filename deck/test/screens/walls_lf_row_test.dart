// Does the wall page take its input through the Lf row?
//
// The census types into every TextField on a page and finds the wall page
// moving nothing. The wall page's real inputs are four rows you tap - Lf, k,
// the support case and the bracing class - and a row is not a field. The row
// probe over the seven silent pages came back `opened=none` for walls, which
// means the probe did not find the row, not that the row is not there. This
// test asks the one question with the one row:
//
//   tap the Lf row -> ValueEditorScreen -> type 3200 -> Save -> back on the
//   page -> do the page's numbers differ?
//
// It also answers why, when the answer is no: whether the label is on the page
// at all, how many tappable rows the page has, and what those rows are called.
// A test that says "not found" without saying what it looked at is a test that
// cannot tell a missing row from a missing search.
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

  testWidgets('the Lf row on the wall page', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Directory dir = Directory('/tmp/walls-lf');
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

    // The wall page refuses until the project names its exposure section
    // (جدول 4-11): without it the page prints «الحوائط مش محسوبة: شرط التعرض»
    // and the design block - with the Lf row inside it - is never built. The
    // section is the engineer's own input, so the fixture enters it here, the
    // way his sheet holds section 3.
    await tester.runAsync(() async {
      project.setValue('cover', 'crackSection', 'third');
      // The cover the wall is designed with is the project's own column cover
      // (walls_inputs_of reads `cover.column`), raised by جدول 4-13.
      project.setValue('cover', 'column', 30);
      await store.save(project);
    });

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

    state.setNav('walls');
    await pump();
    await pump(const Duration(milliseconds: 400));
    await settle(4);

    // Walk the page once: the numbers it prints, where the Lf label is, and
    // what the tappable rows are called - so a "not found" says what it looked
    // at.
    final Set<String> before = <String>{};
    int? lfSlice;
    int rowsSeen = 0;
    final Set<String> rowLabels = <String>{};
    double offset = 0;

    Future<void> walk(Future<void> Function(int slice) at) async {
      final ScrollableState? s = _vertical(tester);
      if (s != null) {
        try {
          s.position.jumpTo(0);
        } catch (_) {}
        await pump();
        await settle(2);
      }
      for (int step = 0; step < 14; step++) {
        await at(step);
        final ScrollableState? cur = _vertical(tester);
        if (cur == null) break;
        final double from = cur.position.pixels;
        try {
          cur.position.jumpTo((from + 500).clamp(0.0, cur.position.maxScrollExtent));
        } catch (_) {
          break;
        }
        await pump();
        await settle(2);
        if ((_vertical(tester)?.position.pixels ?? 0) == from) break;
      }
    }

    await walk((int slice) async {
      before.addAll(_digits(tester));
      final List<Element> inks = find
          .descendant(
              of: find.byType(AppShell),
              matching: find.byWidgetPredicate((Widget w) => w is InkWell))
          .evaluate()
          .toList();
      rowsSeen = rowsSeen < inks.length ? inks.length : rowsSeen;
      for (final Element e in inks) {
        final String label = find
            .descendant(of: find.byWidget(e.widget), matching: find.byType(Text))
            .evaluate()
            .map((Element t) => (t.widget as Text).data ?? '')
            .firstWhere((String s) => s.trim().isNotEmpty, orElse: () => '');
        if (label.trim().isNotEmpty) rowLabels.add(label.trim());
      }
      if (lfSlice == null && find.textContaining('Lf').evaluate().isNotEmpty) {
        lfSlice = slice;
      }
      final ScrollableState? cur = _vertical(tester);
      if (cur != null) offset = cur.position.pixels;
    });

    // ignore: avoid_print
    print('LF rowsSeen=$rowsSeen lfSlice=$lfSlice labels=${rowLabels.take(12).join(" | ")}');
    // ignore: avoid_print
    print('LF texts=${find.descendant(of: find.byType(AppShell), matching: find.byType(Text)).evaluate().map((Element e) => (e.widget as Text).data ?? "").where((String s) => s.trim().isNotEmpty).take(18).join(" | ")}');
    // ignore: avoid_print
    print('LF scrollables=${find.byType(Scrollable).evaluate().length} '
        'inkwells=${find.byType(InkWell).evaluate().length} '
        'gesture=${find.byType(GestureDetector).evaluate().length}');

    final Finder lf = find.textContaining('Lf');
    final bool found = lf.evaluate().isNotEmpty;
    expect(found, isTrue,
        reason: 'the Lf label is nowhere on the walls page after walking it to '
            'the bottom. The page has $rowsSeen tappable rows and their labels '
            'are: ${rowLabels.join(" | ")}. Either the row is not built for '
            'this project, or it is not an InkWell, or the label is not the '
            'translated Lf. The census cannot tell a page that has no input '
            'from a page whose input it cannot reach, and this is the second.');

    // Put the row on the glass and press it.
    await tester.ensureVisible(lf.first);
    await pump();
    await settle(2);
    final Finder row = find.ancestor(of: lf.first, matching: find.byType(InkWell));
    expect(row, findsWidgets,
        reason: 'the Lf label is on the page and it is not inside a tappable '
            'row: the label is printed and nothing behind it can be pressed.');
    await tester.tap(row.first, warnIfMissed: false);
    await pump();
    await settle(3);

    final Finder field = find.byType(TextField);
    final Finder save = find.byType(FilledButton);
    expect(field, findsWidgets,
        reason: 'the Lf row was pressed and no editor opened: no field on the '
            'glass after the tap.');
    expect(save, findsWidgets,
        reason: 'the Lf editor opened and it has no Save button, so a value '
            'typed into it cannot be committed.');

    final String was = tester.widget<TextField>(field.first).controller?.text ?? '';
    await tester.enterText(field.first, '3200');
    await pump();
    await tester.tap(save.first, warnIfMissed: false);
    await pump();
    await settle(10);
    // Did the value reach the project? A page that prints the same numbers
    // because the write never landed is a different defect from a page that
    // prints the same numbers over a value it holds.
    final dynamic design = project.modules['walls']?['design'];
    final dynamic w1 = design is Map ? design['W1'] : null;
    // ignore: avoid_print
    print('LF stored=${w1 is Map ? w1['lf'] : w1}');
    await pump();
    await settle(4);

    // Back on the page, with the value written.
    expect(state.navId, 'walls');
    final Set<String> after = <String>{};
    await walk((int slice) async {
      after.addAll(_digits(tester));
    });

    // THE DEFECT THIS FILE EXISTS FOR, named here so nobody reads it as a
    // detail of the comparison:
    //
    //   the row shows the number that was written into it, and the design does
    //   not read that number.
    //
    // A row that shows nothing after an edit is a row a reader can see is not
    // connected. A row that shows the new value and leaves the design where it
    // was is worse: the reader sees 3200 mm on the page, believes it, and never
    // looks again. So the two are counted apart, and both are asserted:
    //
    //   echo   the row's own value moved (2960 mm -> 3200 mm). It must, or the
    //          row is not even taking the input;
    //   design one of the page's other numbers moved. It must not, on this
    //          head, or walls is connected and the census has to say so.
    //
    // The guard the whole app should carry: a row that takes an input has to
    // prove one design number moved with it, or say in words that it is display
    // only. This test is that guard for this row.
    bool mentions(String s, String v) =>
        RegExp('(?<![0-9.])${RegExp.escape(v)}(?![0-9.])').hasMatch(s);
    final List<String> echoAppeared =
        after.difference(before).where((String s) => mentions(s, '3200')).toList();
    final List<String> echoGone =
        before.difference(after).where((String s) => mentions(s, '2960')).toList();
    final bool echoMoved = echoAppeared.isNotEmpty || echoGone.isNotEmpty;
    final List<String> appeared = after
        .difference(before)
        .where((String s) => !mentions(s, '3200') && !mentions(s, '2960'))
        .toList();
    final List<String> gone = before
        .difference(after)
        .where((String s) => !mentions(s, '3200') && !mentions(s, '2960'))
        .toList();
    // ignore: avoid_print
    print('LF was="$was" wrote=3200 before=${before.length} after=${after.length} '
        'appeared=${appeared.take(6).join(" | ")} gone=${gone.take(6).join(" | ")}');
    // ignore: avoid_print
    print('LF echo=$echoMoved design=${appeared.isNotEmpty || gone.isNotEmpty} '
        'echoShown=${echoAppeared.join(" | ")} echoHidden=${echoGone.join(" | ")}');
    // ignore: avoid_print
    print('LF VERDICT ${appeared.isEmpty && gone.isEmpty ? "not connected" : "connected"}');

    // The row takes the value and shows it. If this goes false, the row stopped
    // writing and the finding is a different one.
    expect(echoMoved, isTrue,
        reason: 'Lf was written as 3200 and the row still shows the old value: '
            'the row is not taking the input at all, which is a different '
            'defect from the one this file pins.');

    // Pinned, the way the census pins its counts. Measured on this head: the
    // row opens, 3200 is saved into the project (walls.design.W1.lf reads
    // 3200.0 afterwards), and not one of the page's fifty numbers moves. That
    // is a page proven not connected - not a row the test could not find.
    //
    // When the wall page starts reading Lf, this test goes red on purpose: the
    // red is the instruction to move walls out of the seven in the census and
    // to take the field count up with it.
    final bool connected = appeared.isNotEmpty || gone.isNotEmpty;
    expect(connected, isFalse,
        reason: 'the wall page now reads Lf: walls is no longer one of the '
            'pages that print the same numbers after a value is written. Move '
            'it in the census and take kResponds up by one. Numbers that '
            'appeared: ${appeared.take(6).join(" | ")}; gone: '
            '${gone.take(6).join(" | ")}.');
  }, timeout: const Timeout(Duration(minutes: 6)));
}
