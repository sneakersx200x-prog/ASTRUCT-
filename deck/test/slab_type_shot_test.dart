// The slab page's type, on a 360-wide phone in Arabic: solid, then ribbed.
//
//   flutter test test/slab_type_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/design/slab/slab_ribbed_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plate_kernel/bridge/bar_rows.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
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

void log(String s) => print('SLABTYPE $s');

/// A golden compared with a tolerance, because the same tree does not draw the
/// same pixels twice.
///
/// The same commit rendered on the same machine differs by about 0.03 per cent
/// on glyph edges alone, and a different machine differs by 0.35 to 0.44 per
/// cent - which is why `analyze.yml` excludes the golden tag and why this stays
/// a local check. A gate that goes red on font noise is a gate people learn to
/// skip, and a skipped gate protects nothing.
///
/// What this tolerance does NOT do is let a changed page through: a page whose
/// text moved is tens of per cent different, not a fraction of one. The shot
/// that showed the wrong screen after the slab page grew was 31 per cent.
class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile, this.tolerance);

  final double tolerance;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final ComparisonResult probe = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (probe.passed || probe.diffPercent > tolerance) {
      // Over the tolerance, or unreadable: let the real comparator fail with
      // its own message and its own diff images.
      return super.compare(imageBytes, golden);
    }
    return true;
  }
}

void main() {
  setUpAll(_fonts);
  // A picture of a clock is not a picture of the app: the save banner prints
  // the write's own time, so the clock is fixed here and the golden means the
  // screen, not the minute it was taken.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));

  // 0.2 per cent: above the local glyph noise, far below any real change.
  setUpAll(() {
    // The comparator takes the test FILE, not the directory: it derives the
    // golden's folder from the file's own folder.
    goldenFileComparator = _TolerantComparator(
      Uri.base.resolve('test/slab_type_shot_test.dart'),
      0.002,
    );
  });

  testWidgets('slab type, solid then ribbed, 360 wide, Arabic', (WidgetTester t) async {
    final Directory dir = Directory('/tmp/slabtype-projects');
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
    )..navId = 'projects';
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

    Future<void> shoot(String name) async {
      // The save banner prints the time it saved at, to the minute. A golden
      // that carries a clock fails a minute after it was written, and a test
      // that is red for the clock is a test nobody reads. The banner is closed
      // before the picture: what these pictures are for is the page.
      state.lastSave = null;
      // A plain field assignment does not notify, and the banner would keep the
      // save time it was built with. Navigating to the page already open is the
      // cheapest notification the state offers, and it changes nothing.
      state.setNav(state.navId);
      // The caret blinks, and a picture taken on a blink is a different picture
      // from the one taken between blinks: the field is left unfocused so the
      // golden holds the page and not the phase of a cursor.
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(AppShell), matchesGoldenFile('slabtype/$name.png'));
    }

    Future<void> type(Map<String, String> v) async {
      for (final MapEntry<String, String> e in v.entries) {
        final Finder f = find.byKey(ValueKey<String>(e.key));
        if (f.evaluate().isEmpty) {
          log('MISSING field ${e.key}');
          continue;
        }
        await t.enterText(f.first, e.value);
        await t.pump();
        await realWait(4);
      }
    }

    await t.tap(find.text(ar('New project')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.enterText(find.byType(TextField).first, 'بلاطة هوردي');
    await t.pump();
    await t.tap(find.text(ar('Create')));
    await t.pump();
    await realWait(30);
    await t.pump(const Duration(milliseconds: 400));
    if (state.project == null) {
      await t.tap(find.text('بلاطة هوردي').first);
      await t.pump();
      await realWait();
    }
    log('project: ${state.project?.name}');

    // The loads are the building's, typed where they live: the slab page reads
    // them now instead of holding a second copy.
    state.setNav('loads');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await realWait(4);
    const List<String> loadValues = <String>[
      '25', '1.5', '0.5', '1.0', '0.5', '1.5', '4.0', '1.5',
    ];
    for (int i = 0; i < loadValues.length; i++) {
      final Finder f = find.byType(TextField).at(i);
      if (f.evaluate().isEmpty) continue;
      await t.enterText(f, loadValues[i]);
      await t.pump();
      await realWait(3);
    }
    log('model wu=${state.model?.loads.factoredKnm2} live=${state.model?.loads.liveKnm2}');

    state.setNav('slab');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await realWait();

    await type(<String, String>{
      'fcu': '30',
      'fy': '420',
      'cover': '25',
      'barDia': '12',
      'thickness': '140',
      'wDead': '7.0',
    });
    await t.drag(find.byType(ListView).first, const Offset(0, -520));
    await t.pump();
    await realWait(2);
    await shoot('01_solid_type_card');
    await t.drag(find.byType(ListView).first, const Offset(0, -380));
    await t.pump();
    await realWait(2);
    await shoot('01b_durability_chips');
    await t.drag(find.byType(ListView).first, const Offset(0, 380));
    await t.pump();
    await realWait(2);
    log('type chips visible: ${find.byKey(const ValueKey<String>('slab-type-1')).evaluate().length}');
    log('rib fields visible while solid: '
        '${find.byKey(const ValueKey<String>('ribSpacingMm')).evaluate().length}');

    // The page grew: the type chips sit below the fold now, and a tap on an
    // off-screen chip lands on the bottom navigation instead - which is how
    // this shot once captured the projects screen and passed. Scrolling to the
    // widget first is what makes the tap hit the chip it names.
    await t.ensureVisible(find.byKey(const ValueKey<String>('slab-type-1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey<String>('slab-type-1')));
    await t.pump();
    await realWait(6);
    await shoot('02_ribbed_type_card');
    log('rib fields visible while ribbed: '
        '${find.byKey(const ValueKey<String>('ribSpacingMm')).evaluate().length}');
    log("project slab type now: ${state.project?.maybeNumber("slab", "type")}");

    await type(<String, String>{
      'ribSpacingMm': '500',
      'ribWidthMm': '120',
      'toppingMm': '60',
      'ribDepthMm': '300',
      'toppingBarMm': '10',
    });
    await shoot('03_ribbed_filled');
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await t.pump();
    await realWait(2);
    await shoot('04_ribbed_results');
    final List<String> texts = find
        .descendant(of: find.byType(AppShell), matching: find.byType(Text))
        .evaluate()
        .map((Element e) => (e.widget as Text).data ?? '')
        .where((String s) => s.trim().isNotEmpty)
        .toList();
    log('ribbed texts: ${texts.take(80).toList()}');

    // Does the card come back with the numbers in it after leaving the page?
    // A card that opens empty on a project that holds values is worse than a
    // card that refuses: he would save the empty fields back over them.
    // The real test of a card that could open empty: restart the app on the
    // same project and read the fields back. A card that opens blank on a
    // project that holds numbers is worse than a card that refuses.
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    final ProjectStore store2 = ProjectStore(files: IoProjectFiles(dir));
    final AppState state2 = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: store2,
    )..navId = 'projects';
    addTearDown(state2.dispose);
    await t.pumpWidget(AppScope(
      state: state2,
      child: MaterialApp(
        key: const ValueKey<String>('restarted-app'),
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          // The app's own direction: an Arabic screen laid out left to
          // right is not the screen he sees.
          textDirection: TextDirection.rtl,
          child: const AppShell(),
        ),      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    await realWait(10);
    await t.tap(find.text(ar('Open')).first);
    await t.pump();
    await realWait(16);
    state2.setNav('slab');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await realWait(4);
    for (int i = 0; i < 8; i++) {
      if (find.byKey(const ValueKey<String>('ribSpacingMm')).evaluate().isNotEmpty) {
        break;
      }
      await t.drag(find.byType(ListView).first, const Offset(0, -300));
      await t.pump();
      await realWait(2);
    }
    final List<String> ribTexts = <String>[];
    for (final String key in <String>[
      'ribSpacingMm',
      'ribWidthMm',
      'toppingMm',
      'ribDepthMm',
      'toppingBarMm',
    ]) {
      final Finder f = find.byKey(ValueKey<String>(key));
      final Iterable<Element> found = f.evaluate();
      ribTexts.add(
          '$key=${found.isEmpty ? 'MISSING' : ((found.first.widget as TextField).controller?.text ?? '')}');
    }
    log('after restart: type=${state2.project?.maybeNumber("slab", "type")}');
    log('after restart, the card shows: $ribTexts');
    log('project still holds: ${state2.project?.maybeNumber("slab", "ribSpacingMm")} / '
        '${state2.project?.maybeNumber("slab", "toppingBarMm")}');

    // The acceptance number: the panel's steel on the page, in the schedule and
    // in the bill, for this project, from this project's own model.
    if (state2.project != null && state2.model != null) {
      final BuildingModel model = state2.model!;
      final RibbedPanels ribbed = ribbedPanelsForModel(model);
      final ProjectReading reading =
          ProjectReading.read(project: state2.project!, model: model);
      log('ACCEPT panels=${ribbed.panels.length} missing=${ribbed.missing} '
          'refused=${ribbed.refused} type=${state2.project?.maybeNumber("slab", "type")}');
      for (final RibbedPanel p in ribbed.panels) {
        final double page = ribbedPanelSteelKg(p);
        final double bill = reading.schedule!.slabMarks
            .where((SlabMark k) => k.panel == p.id)
            .fold<double>(0, (double a, SlabMark k) => a + k.row.weightKg);
        final double table = barRowsForModel(model, state2.project!)
            .where((BarRow r) => r.element == p.id)
            .fold<double>(
                0,
                (double a, BarRow r) =>
                    a +
                    r.count *
                        (r.cutLengthMm / 1000) *
                        0.00785 *
                        3.141592653589793 *
                        r.diameterMm *
                        r.diameterMm /
                        4);
        // The fourth number: the report sheet's own total, read back out of
        // the PDF the set makes for this same project.
        double reportKg = 0;
        if (p.id == ribbed.panels.first.id) {
          final Uint8List pdf = await ReportSet.build(
            project: state2.project!,
            lang: 'en',
            model: model,
          );
          final File f = File('/tmp/accept-set.pdf')..writeAsBytesSync(pdf);
          final ProcessResult r = Process.runSync(
            'pdftotext',
            <String>[f.path, '-'],
            stdoutEncoding: utf8,
          );
          if (r.exitCode == 0) {
            final String said = r.stdout as String;
            final RegExpMatch? m =
                RegExp(r'Total\s+([0-9]+\.[0-9])').firstMatch(said);
            if (m != null) reportKg = double.parse(m.group(1)!);
          }
        }
        log('ACCEPT ${p.id}: report=${reportKg.toStringAsFixed(2)} '
            'live=${p.inputs.liveKnm2} wu=${p.inputs.wuKnm2} '
            'span=${p.inputs.shortSpanM}×${p.inputs.longSpanM} '
            'page=${page.toStringAsFixed(2)} '
            'table=${table.toStringAsFixed(2)} bill=${bill.toStringAsFixed(2)}');
        // The acceptance rule: one number in three places, or the work is not
        // done.
        expect(page, greaterThan(0));
        expect(table, closeTo(page, 0.01),
            reason: 'the schedule and the page differ for ${p.id}');
        expect(bill, closeTo(page, 0.01),
            reason: 'the bill and the page differ for ${p.id}');
        if (reportKg > 0) {
          expect(reportKg, closeTo(page, 0.1),
              reason: 'the report sheet and the page differ for ${p.id}');
        }
      }
    }

    await t.scrollUntilVisible(find.text(ar('The section')), 200,
        scrollable: find.byType(Scrollable).first);
    await t.pump();
    await realWait(2);
    await shoot('06_section_drawing');

    // The type card sits above the results: scroll back up to it.
    await t.scrollUntilVisible(
      find.byKey(const ValueKey<String>('slab-type-2')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pump();
    await realWait(2);
    await t.ensureVisible(find.byKey(const ValueKey<String>('slab-type-2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey<String>('slab-type-2')));
    await t.pump();
    await realWait(6);
    await t.drag(find.byType(ListView).first, const Offset(0, -400));
    await t.pump();
    await realWait(2);
    await shoot('05_waffle_note');
    log('project slab type now: ${state.project?.maybeNumber("slab", "type")}');
  });
}
