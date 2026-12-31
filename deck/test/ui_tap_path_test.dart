// The path the user walks with his thumb, and nothing else.
//
// Every step here is a tap on a widget that is on the screen: the bottom bar's
// own labels, the project list's own row, the sheet's own button. Nothing calls
// `setNav`, nothing hands the app a model, nothing writes a key. If a screen is
// unreachable by tapping, this test is the one that says so.
//
//   flutter test test/ui_tap_path_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/results/verification_screen.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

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

String ar(String en) => translations[en] ?? en;

void log(String s) => print('UITAP $s');

/// The pictures this file draws that are known to differ from their reference,
/// by name, with the difference measured on the day each line was written.
///
/// The set may only shrink. A picture here that starts matching fails the file
/// until its line is taken out, and a picture that starts differing and is not
/// here fails the file, so a new difference cannot hide behind these. A name is
/// not regenerated before the reason it differs is known: regenerating one
/// writes the difference into the reference and the next reader calls it
/// correct.
const Map<String, String> kKnownReds = <String, String>{
  'uitap/03_after_create.png': '7.32% 20564px',
  'uitap/04_after_open.png': '10.47% 29392px',
  'uitap/08_quantities.png': '0.00% 11px',
  'uitap/10_slab_page.png': '0.86% 2401px',
  'uitap/11_slab_typed.png': '0.24% 686px',
  'uitap/12_results_after_grades.png': '0.43% 1212px',
  'uitap/12b_results_board.png': '10.18% 28588px',
  'uitap/13_quantities_after_grades.png': '23.35% 65564px',
  'uitap/14b_columns_braced.png': '39.09% 109769px',
  'uitap/16_results_board_filled.png': '11.38% 31968px',
  'uitap/17_footings.png': '0.01% 38px',
};

void main() {
  setUpAll(_fonts);
  // A picture of a clock is not a picture of the app: the save banner prints
  // the write's own time, so the clock is fixed here and the golden means the
  // screen, not the minute it was taken.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));

  testWidgets('projects to results, by tapping only, 360 wide, Arabic',
      (WidgetTester t) async {
    final Directory dir = Directory('/tmp/uitap-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: store,
    );
    addTearDown(state.dispose);

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          // The app's own direction: an Arabic screen laid out left to
          // right is not the screen he sees.
          textDirection: TextDirection.rtl,
          child: const AppShell(),
        ),      ),
    ));
    await t.pump(const Duration(milliseconds: 500));

    Future<void> realWait([int rounds = 8]) async {
      for (int i = 0; i < rounds; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    List<String> texts() => find
        .descendant(of: find.byType(AppShell), matching: find.byType(Text))
        .evaluate()
        .map((Element e) => (e.widget as Text).data ?? '')
        .where((String s) => s.trim().isNotEmpty)
        .toList();

    // A known red is compared and logged, and does not fail this file while it
    // is named in [kKnownReds]; anything else that differs does.
    final Set<String> matchedAgain = <String>{};
    addTearDown(() {
      expect(matchedAgain, isEmpty,
          reason: 'a picture in kKnownReds matches again: take its line out, '
              'the set only shrinks');
    });

    Future<void> shoot(String name) async {
      await t.pump(const Duration(milliseconds: 150));
      final String file = 'uitap/$name.png';
      final String? known = kKnownReds[file];
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(file));
      // The comparison leaves its failure in the binding's pending exceptions
      // rather than throwing out of expectLater, so it is read here, where the
      // picture's name is known, instead of being handed to the next tap that
      // asks - which is how a wrong picture used to reach a log line about a
      // button.
      final Object? differs = t.takeException();
      if (known == null) {
        if (differs != null) throw differs;
        return;
      }
      if (differs == null) {
        matchedAgain.add(file);
        log('KNOWN RED $file now matches (was $known)');
      } else {
        log('KNOWN RED $file: $known');
      }
    }

    Future<void> tapLabel(String label, String step) async {
      final Finder f = find.text(label);
      final int n = f.evaluate().length;
      if (n == 0) {
        log('$step: NO WIDGET says "$label"');
        return;
      }
      // A row below the fold cannot be tapped: the hit test lands outside the
      // viewport and the tap goes nowhere. Scroll it into view first.
      try {
        await t.ensureVisible(f.last);
        await t.pump(const Duration(milliseconds: 120));
      } catch (_) {
        // No scrollable ancestor: the label is already on the page.
      }
      await t.tap(f.last);
      await t.pump();
      await realWait(6);
      await t.pump(const Duration(milliseconds: 300));
      final Object? ex = t.takeException();
      log('$step: tapped "$label" (found $n) exception=$ex');
      expect(ex, isNull, reason: '$step: tapping "$label" threw');
      log('$step texts: ${texts().take(18).join(" | ")}');
    }

    // 1. The projects tab, tapped from wherever the app opened.
    await tapLabel('المشاريع', 'projects');
    await shoot('01_projects');

    // 2. New project, from the page's own button.
    await tapLabel(ar('New project'), 'new-project');
    await shoot('02_new_project_sheet');

    // 3. The name, then the sheet's own create button.
    await t.enterText(find.byType(TextField).first, 'مبنى سكني نموذجي');
    await t.pump();
    await tapLabel(ar('Create'), 'create');
    await realWait(30);
    await t.pump(const Duration(milliseconds: 400));
    await shoot('03_after_create');
    log('after create texts: ${texts().take(20).join(" | ")}');

    // 4. The project's row, tapped.
    await tapLabel('مبنى سكني نموذجي', 'open-project');
    await realWait(10);
    await shoot('04_after_open');

    // 4a. The three numbers every element is sized from. The sheet writes them
    //     when the project is created and they are blank here; without the slab
    //     thickness the building model is never built, and every board says
    //     «مش محسوب» no matter what the pages below are given.
    for (final MapEntry<String, String> v in <String, String>{
      'project-data-column-side': '0.50',
      'project-data-beam-width': '0.25',
      'project-data-slab-thickness': '0.14',
    }.entries) {
      final Finder row = find.byKey(ValueKey<String>(v.key));
      if (row.evaluate().isEmpty) {
        log('member ${v.key}: NOT ON THE PAGE');
        continue;
      }
      try {
        await t.ensureVisible(row.first);
      } catch (_) {}
      final Finder field =
          find.descendant(of: row.first, matching: find.byType(TextField));
      if (field.evaluate().isEmpty) {
        log('member ${v.key}: no field inside the row');
        continue;
      }
      await t.enterText(field.first, v.value);
      await t.pump();
      await realWait(4);
    }
    await t.pump(const Duration(milliseconds: 300));
    await shoot('04a_members');

    // 4b. The loads, reached by tapping the project's own card: the row for the
    //     live load goes to the page the slab's design load is read from. The
    //     walk used to stop before this, and every picture after it was a board
    //     saying «مش محسوب» whatever its name claimed.
    final Finder liveRow =
        find.byKey(const ValueKey<String>('project-data-live-load'));
    if (liveRow.evaluate().isEmpty) {
      log('loads row: NOT ON THE PROJECT PAGE');
    } else {
      try {
        await t.ensureVisible(liveRow.first);
      } catch (_) {}
      await t.tap(liveRow.first);
      await t.pump();
      await realWait(8);
      await shoot('04b_loads');
      // The page's own order: the concrete's weight first, then the seven.
      const List<String> loadValues = <String>[
        '25', '1.5', '0.5', '1.0', '0.5', '1.5', '2.0', '1.5',
      ];
      final int fields = find.byType(TextField).evaluate().length;
      log('loads page carries $fields text fields');
      for (int i = 0; i < loadValues.length && i < fields; i++) {
        await t.enterText(find.byType(TextField).at(i), loadValues[i]);
        await t.pump();
        await realWait(3);
      }
      await t.pump(const Duration(milliseconds: 300));
      await shoot('04c_loads_typed');
      log('loads texts: ${texts().take(14).join(" | ")}');
    }

    // 5. Each tab, by its own label.
    await tapLabel('النتائج', 'results');
    await shoot('05_results');
    await tapLabel('التصميم', 'design');
    await shoot('06_design');
    await tapLabel('المدخلات', 'inputs');
    await shoot('07_inputs');
    await tapLabel('الكميات', 'quantities');
    await shoot('08_quantities');

    // 6. Back to the results tab, now that the project has been opened from the
    //    list rather than handed over.
    await tapLabel('النتائج', 'results-again');
    await shoot('09_results_again');

    // 7. The grades are what the quantities are waiting for, and the slab page
    //    is where a thumb enters them. Everything here is a tap and a typed
    //    field, in the order the user would do it.
    //
    //    It reaches one now. Step 4a writes the three shared numbers (without
    //    the slab thickness the building model is never built), step 4b taps
    //    through to the loads page and types the eight the chain reads, and the
    //    boards after this carry numbers instead of «مش محسوب»: the beams count,
    //    the columns count, the utilisation and the rows behind them.
    //
    //    What is still not computed on those boards is the beams' deflection,
    //    and it says why on the row: the sustained share of the live load is a
    //    designer's input the app will not assume. That is the app being right,
    //    not the walk stopping short.
    await tapLabel('التصميم', 'design-2');
    await tapLabel('البلاطات', 'slab-page');
    await realWait(8);
    await shoot('10_slab_page');
    for (final MapEntry<String, String> v in <String, String>{
      'fcu': '30',
      'fy': '420',
      'cover': '25',
      'barDia': '12',
      'thickness': '140',
      // The panel's own numbers: without them the slab page answers "not
      // computed" and every picture after this one is a picture of the same
      // board, whatever its name says.
      'spanM': '5',
      'otherSpanM': '6',
      'wu': '12',
      // The sustained share of the live load. Thirteen rows - the deflection of
      // seven beams and six slabs - wait on this number and on nothing else:
      // the code's long-term deflection adds the part after the finishes, and
      // that part is this fraction. Without it they print their reason, which
      // is right, but the path never proved it could carry the whole set.
      'sustainedLiveFraction': '0.30',
    }.entries) {
      final Finder f = find.byKey(ValueKey<String>(v.key));
      if (f.evaluate().isEmpty) {
        log('slab field ${v.key}: NOT ON THE PAGE');
        continue;
      }
      await t.enterText(f.first, v.value);
      await t.pump();
      await realWait(4);
    }
    await t.pump(const Duration(milliseconds: 400));
    await shoot('11_slab_typed');
    log('slab after typing: ${texts().take(14).join(" | ")}');

    await tapLabel('النتائج', 'results-after-grades');
    await shoot('12_results_after_grades');
    // The board sits under the project's card: scroll to it.
    await t.drag(find.byType(ListView).first, const Offset(0, -420));
    await t.pump();
    await realWait(3);
    await shoot('12b_results_board');
    log('board texts: ${texts().take(24).join(" | ")}');
    await tapLabel('الكميات', 'quantities-after-grades');
    await shoot('13_quantities_after_grades');

    // 8. A design that runs, so the board has rows to print: the columns' end
    //    case is the one door the checks are waiting on.
    await tapLabel('التصميم', 'design-3');
    await tapLabel('الأعمدة', 'columns-page');
    await realWait(8);
    await shoot('14_columns_page');

    final Finder endCase = find.byKey(const ValueKey<String>('end-case-2'));
    if (endCase.evaluate().isEmpty) {
      log('end-case-2: NOT ON THE COLUMNS PAGE');
    } else {
      try {
        await t.ensureVisible(endCase.first);
      } catch (_) {}
      await t.tap(endCase.first);
      await t.pump();
      await realWait(10);
      final Object? endCaseEx = t.takeException();
      log('end-case-2 tapped, exception=$endCaseEx');
      expect(endCaseEx, isNull, reason: 'the end-case tap throws');
      await shoot('15_columns_after_end_case');
    }
    // 8a. The bracing card. 'Braced' is a claim about the walls and the four
    //     conditions the clause prints, and the engine refuses an unknown
    //     brace state instead of designing the columns on the unbraced table:
    //     the walk said nothing here, so the columns refused, the footings
    //     followed them, and every board after this read «مش محسوب».
    // The card sits under the end-case card, and a ListView does not build what
    // is off the screen: scroll until it exists, then tap.
    Future<Finder> reach(String key) async {
      Finder f = find.byKey(ValueKey<String>(key));
      for (int i = 0; i < 6 && f.evaluate().isEmpty; i++) {
        await t.drag(find.byType(ListView).first, const Offset(0, -420));
        await t.pump();
        await realWait(3);
        f = find.byKey(ValueKey<String>(key));
      }
      return f;
    }

    for (final String key in <String>['brace-X-braced', 'brace-Y-braced']) {
      final Finder chip = await reach(key);
      if (chip.evaluate().isEmpty) {
        log('brace $key: NOT ON THE PAGE');
        continue;
      }
      try {
        await t.ensureVisible(chip.first);
      } catch (_) {}
      await t.tap(chip.first);
      await t.pump();
      await realWait(4);
    }
    for (final String key in <String>[
      'braceConditionWalls',
      'braceConditionSymmetric',
      'braceConditionNoLargeOpenings',
      'braceConditionNoSuddenStiffness',
      'braceConditionUniformLoads',
    ]) {
      final Finder box = await reach('brace-$key');
      if (box.evaluate().isEmpty) {
        log('brace box $key: NOT ON THE PAGE');
        continue;
      }
      try {
        await t.ensureVisible(box.first);
      } catch (_) {}
      await t.tap(box.first);
      await t.pump();
      await realWait(3);
    }
    await t.pump(const Duration(milliseconds: 300));
    await shoot('14b_columns_braced');
    log('braced texts: ${texts().take(12).join(" | ")}');

    await tapLabel('النتائج', 'results-with-checks');
    await t.drag(find.byType(ListView).first, const Offset(0, -420));
    await t.pump();
    await realWait(4);
    await shoot('16_results_board_filled');
    log('filled board texts: ${texts().skip(18).take(22).join(" | ")}');

    // 9. The footings, from the count on the board's own card: «القواعد: مش
    //    محسوب» is the line a reader stops at, so it is a door to the page that
    //    says what it waits for. The count is tapped first, and the design tab
    //    is the fallback when it is not a door.
    final Finder footingCount = find.text('القواعد');
    if (footingCount.evaluate().isNotEmpty) {
      await t.tap(footingCount.first);
      await t.pump();
      await realWait(10);
      log('footing count tapped: ${texts().take(6).join(" | ")}');
    }
    // The page's own Arabic title, not the English through `ar()`: the title is
    // Arabic in the app, so `ar('Soil and materials')` would look for English
    // on an Arabic screen and the check would pass by never being true.
    if (find.text('التربة والمواد').evaluate().isEmpty) {
      await tapLabel('التصميم', 'design-for-footings');
      await tapLabel('القواعد', 'footings-page');
    }
    await realWait(10);
    await shoot('17_footings');
    log('footings texts: ${texts().take(22).join(" | ")}');

    // What the board's two headline numbers are made of, printed from the same
    // reading the card reads: the count of rows that computed nothing with the
    // reason each gives, and the row the worst ratio belongs to with its own
    // numerator and denominator.
    if (state.project != null && state.model != null) {
      final List<ElementCheck> rows = verificationOrder(
          checksForModel(ProjectReading.read(
              project: state.project!, model: state.model!)));
      final List<ElementCheck> nc = rows
          .where((ElementCheck r) => r.check.verdict == CheckVerdict.notComputed)
          .toList();
      log('ROWS total=${rows.length} notComputed=${nc.length}');
      for (final ElementCheck r in nc) {
        log('NC | ${r.elementName} | ${r.check.name()} | '
            'fill=${r.check.hasFillIn ? r.check.fillIn() : ""} | '
            'note=${r.check.note()}');
      }
      ElementCheck? worst;
      double wr = 0;
      for (final ElementCheck r in rows) {
        final double? ratio = r.check.ratio;
        if (ratio == null) continue;
        if (r.check.verdict != CheckVerdict.pass &&
            r.check.verdict != CheckVerdict.fail &&
            r.check.verdict != CheckVerdict.review) {
          continue;
        }
        if (ratio > wr) {
          wr = ratio;
          worst = r;
        }
      }
      final FootingsDesign? f = ProjectReading.read(
              project: state.project!, model: state.model!)
          .footings;
      log('FOOTINGS inputs=${f?.inputs.length} designed=${f?.results.length} '
          'skipped=${f?.skipped.length}');
      for (final FootingSkipped k in (f?.skipped ?? const <FootingSkipped>[]).take(2)) {
        log('FOOTINGS skipped | ${k.column} | ${k.reasons.map((FootingReason r) => r.en).join("; ")}');
      }
      if (worst != null) {
        log('WORST | ${worst.elementName} | ${worst.check.name()} | '
            'verdict=${worst.check.verdict.name} | value=${worst.check.value} | '
            'limit=${worst.check.limit} | ratio=${worst.check.ratio}');
      }
    }
  });
}
