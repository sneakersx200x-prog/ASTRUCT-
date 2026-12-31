// The portal frame screen, rendered as a stated frame, with every row of
// 6-8-2-3-2 held to the engine's own list.
//
// The clause builds its rows itself: passed, failed, preferred, not asked and
// not computed all come out of `frameJointChecks`. The page's job is to print
// them all, so the count is checked against the engine rather than written down
// here, and the picture is the report's evidence.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame_joint_checks.dart';
import 'package:astruct/engine/design/frame/portal_frame_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart' show DuctilityLevel;
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/check_row.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

/// A frame with every input the page asks for, at the adequate grade so the
/// whole of 6-8-2-3-2 is asked rather than turned away.
const PortalFrameInput _stated = PortalFrameInput(
  fcu: 30,
  fy: 420,
  spanM: 6,
  heightM: 4,
  beamWidthMm: 250,
  beamDepthMm: 600,
  columnWidthMm: 300,
  columnDepthMm: 500,
  coverMm: 50,
  deadKNm: 20,
  liveKNm: 10,
  columnFaceBars: 2,
  columnSideBars: 1,
  columnBarMm: 16,
  topBarMm: 16,
  bottomBarMm: 16,
  stirrupMm: 8,
  ductility: DuctilityLevel.adequate,
  columnStirrupSpacingMm: 100,
  beamAxisOffsetMm: 0,
);

Widget _app(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: RepaintBoundary(
        key: const ValueKey<String>('shot'),
        child: Scaffold(body: child),
      ),
    ),
  );
}


/// The page in an app whose project is the caller's, so a test can look at what
/// the page wrote.
Widget _appWith(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: child),
  ),
);

void main() {
  setUpAll(() async {
    await _load('Inter', 'assets/fonts/Inter.ttf');
    await _load('IBM Plex Sans Arabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _load('Roboto', 'assets/fonts/Inter.ttf');
    await _load('MaterialIcons', 'test/fixtures/fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('every row of 6-8-2-3-2 is on the page, in its own state', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    await tester.binding.setSurfaceSize(const Size(360, 12000));
    final PortalFrameDesign d = designPortalFrame(_stated);
    final List<FrameJointCheck> all = allJointChecks(_stated);
    expect(all.length, 9,
        reason: 'the three clauses build nine rows: 6-8-2-1 (g1, g2), '
            '6-8-2-3-2 (a1, a2, b, c) and 6-8-2-2-3 (so, soRest, faces)');
    expect(d.jointChecks.length, lessThan(all.length),
        reason: 'the verdict reads the governing clause only; the page prints '
            'every clause');

    await tester.pumpWidget(_app(const PortalFrameScreen(initial: _stated)));
    await tester.pumpAndSettle();

    final int rows = find.byType(CheckRow).evaluate().length;
    expect(rows, all.length,
        reason: 'the page drew $rows rows for ${all.length} joint checks: a row '
            'the clause built and the page did not print is a question the '
            'reader cannot see was asked');

    final List<String> missing = <String>[
      for (final FrameJointCheck c in all)
        if (find.textContaining('${c.clause} · ${c.page}').evaluate().isEmpty)
          c.key,
    ];
    expect(missing, isEmpty, reason: 'rows the page did not print: $missing');
  });

  testWidgets('a frame with no grade declared says so on every row', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    await tester.binding.setSurfaceSize(const Size(360, 12000));
    const PortalFrameInput noGrade = PortalFrameInput(fcu: 30, fy: 420);
    final PortalFrameDesign d = designPortalFrame(noGrade);
    expect(allJointChecks(noGrade).every((FrameJointCheck c) => !c.pass), isTrue,
        reason: 'a frame nobody declared of a grade is not a passing frame');

    await tester.pumpWidget(_app(const PortalFrameScreen(initial: noGrade)));
    await tester.pumpAndSettle();
    expect(find.byType(CheckRow).evaluate().length,
        allJointChecks(noGrade).length);
  });

  testWidgets('the page as two pictures: the frame, and its rows', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    await tester.binding.setSurfaceSize(const Size(360, 2200));
    await tester.pumpWidget(_app(const PortalFrameScreen(initial: _stated)));
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      final RenderRepaintBoundary boundary =
          tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey<String>('shot')),
      );
      final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
        final ui.Image image = await boundary.toImage(pixelRatio: 1.5);
        final ByteData? data = await image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        return data?.buffer.asUint8List();
      });
      expect(bytes, isNotNull);
      try {
        Directory('/downloads').createSync(recursive: true);
        File('/downloads/$name').writeAsBytesSync(bytes!);
        // ignore: avoid_print
        print('SHOT /downloads/$name');
      } on FileSystemException {
        // A runner without the folder still ran the page.
      }
    }

    await shot('frame-screen.png');
    await tester.drag(find.byType(ListView), const Offset(0, -2400));
    await tester.pumpAndSettle();
    await shot('frame-joint-rows.png');
  });

  // The declared grade has one home, and this page is a reader of it.
  //
  // The chip used to change a copy in the widget's state: the grade was gone
  // when the page closed, and the seismic input - the one the base shear reads
  // - never heard of it. These hold both halves: the pick writes the seismic
  // input, and a page opened afterwards prints what the project holds.
  testWidgets('the declared grade is written to the seismic input and read '
      'back from it', (WidgetTester tester) async {
    useLanguageForSession('en');
    await tester.binding.setSurfaceSize(const Size(360, 12000));
    final AppState s = AppState(webFonts: false);
    s.openProject(Project(name: 'frame grade'));
    await tester.pumpWidget(_appWith(s, const PortalFrameScreen()));
    await tester.pumpAndSettle();
    // A page that has not been told anything declares nothing.
    expect(ductilityOf(s.project), isNull);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Limited'));
    await tester.pumpAndSettle();
    // Written where the seismic page reads it, and not into this widget.
    expect(ductilityOf(s.project), DuctilityLevel.limited);
    expect(
      '${s.project!.modules[kSeismicModule]?[kSeismicInputKey]}',
      contains('"ductility":"limited"'),
    );

    // A fresh page, same project: the grade outlives the widget that set it.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_appWith(s, const PortalFrameScreen()));
    await tester.pumpAndSettle();
    final ChoiceChip limited = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Limited'),
    );
    expect(limited.selected, isTrue);
  });
}
