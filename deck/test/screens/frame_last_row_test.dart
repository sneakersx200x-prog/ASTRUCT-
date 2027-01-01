// The frame tab at 1080x2400, scrolled to its last row: a picture of it, and a
// measurement of it.
//
// The report that opened this audit was "the Base row sits below the edge and
// cannot be reached". The tab returns a ListView from its root, so the row is
// reachable - and what says so is the assertion, not the picture: a golden of
// the bottom edge cannot tell a scrolled page from one that never moved. The
// first version of this file dragged `find.byType(Scrollable).first`, which in
// this shell is the sidebar's list, so nothing scrolled and the picture was the
// top of the page with a card title cut by the bottom edge - a picture that
// reads as a tab that cannot scroll.
//
// The picture is taken at a pixel ratio of 1.0, so 1080x2400 is the size of the
// file. The phone the report was photographed on is 411x914 points at 2.625, and
// that layout is measured by the second test: a sidebar window and a phone are
// two different pages, and the one that was reported is the phone.
//
// First run creates the file: flutter test --update-goldens test/screens/frame_last_row_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/check_row.dart';
import 'package:astruct/state/project_store.dart';

// Without the app's fonts every glyph in the picture is a box, and a golden of
// boxes is an empty picture that looks like a pass. Same faces, same files as
// test/screens/projects_screen_shot_test.dart.
Future<void> _loadFonts() async {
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

/// The app on the frame tab at 1080x2400 physical pixels.
Future<void> _pump(WidgetTester tester, {required double dpr}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  // The tab's own id is 'portal_frame'. 'frame' is no id at all, and the shell
  // answered it with the projects page - which is what the first run of this
  // golden photographed.
  final Project project = Project(
    name: 'frame',
    modules: <String, Map<String, dynamic>>{
      'model': <String, dynamic>{
        'xSpans': <double>[5, 5],
        'ySpans': <double>[6, 6],
        'floors': 2,
        'storeyHeights': <double>[3.0, 3.0],
        'columnSideM': 0.5,
        'beamWidthM': 0.25,
        'slabThicknessM': 0.14,
      },
      'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0, 'cover': 20.0},
    },
  );
  final AppState state = AppState(webFonts: false, isAr: true)
    ..openProject(project)
    ..navId = 'portal_frame';
  addTearDown(state.dispose);
  await tester.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      builder: (BuildContext c, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      debugShowCheckedModeBanner: false,
      home: const AppShell(),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 400));
  // The page the picture claims to be, before the picture is taken: a golden
  // of some other screen is worse than a blank one, because it looks right.
  // The tab is checked by the key the shell carries, which is the nav id and
  // is never translated: an assertion on a translated title protects the
  // translation, not the screen.
  expect(find.byKey(const ValueKey<String>('portal_frame')), findsOneWidget,
      reason: 'the app is not on the portal frame tab, so this is not its golden');
}

/// Scrolls the page - the tab's own scrollable, not the first one in the tree -
/// to the end of its content, and returns the page's box and the last row's.
Future<(Rect, Rect, ScrollPosition)> _scrollToTheEnd(WidgetTester tester) async {
  final Finder page = find
      .descendant(
        of: find.byKey(const ValueKey<String>('portal_frame')),
        matching: find.byType(Scrollable),
      )
      .first;
  final ScrollableState scroll = tester.state<ScrollableState>(page);
  for (int i = 0;
      i < 60 && scroll.position.pixels < scroll.position.maxScrollExtent - 0.5;
      i++) {
    await tester.drag(page, const Offset(0, -400));
    await tester.pump();
  }
  expect(scroll.position.pixels,
      moreOrLessEquals(scroll.position.maxScrollExtent, epsilon: 0.5),
      reason: 'the page did not reach the end of its own content');
  // Reached, and visible: the last row of the last card, inside the page and
  // not behind the bottom bar. A row laid out below the page is a row the reader
  // cannot get to, whatever the scroll position says.
  final Rect pageRect =
      tester.getRect(find.byKey(const ValueKey<String>('portal_frame')));
  final Rect lastRow = tester.getRect(find.byType(CheckRow).last);
  expect(lastRow.top, greaterThanOrEqualTo(pageRect.top - 0.5),
      reason: 'the last row starts above the top of the page: '
          '$lastRow vs $pageRect');
  expect(lastRow.bottom, lessThanOrEqualTo(pageRect.bottom + 0.5),
      reason: 'the last row of the frame tab sits below the bottom of the page '
          'and cannot be reached: $lastRow vs $pageRect');
  return (pageRect, lastRow, scroll.position);
}

void main() {
  setUpAll(_loadFonts);

  // The page prints when it saved, so a picture taken on the wall clock is a
  // baseline that fails a minute later. The clock is frozen the way the other
  // shot tests freeze it, and the golden is taken once on it.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  testWidgets('the frame tab scrolls to its last row at 1080x2400',
      (WidgetTester tester) async {
    await _pump(tester, dpr: 1.0);
    await _scrollToTheEnd(tester);
    await expectLater(
      find.byType(AppShell),
      matchesGoldenFile('goldens/frame_1080x2400_last_row.png'),
    );
  }, tags: 'golden');

  // The same question on the phone the report came from: 1080x2400 physical
  // pixels at 2.625, which is 411x914 points. No picture, because the picture of
  // a phone in a golden is a picture at the phone's logical size, and the claim
  // here is a measurement, not an appearance.
  testWidgets('the last row is reachable on the phone the report came from',
      (WidgetTester tester) async {
    await _pump(tester, dpr: 2.625);
    final (Rect pageRect, Rect lastRow, ScrollPosition position) =
        await _scrollToTheEnd(tester);
    expect(position.maxScrollExtent, greaterThan(0),
        reason: 'the page has more content than the phone shows');
    expect(lastRow.height, greaterThan(0));
    expect(pageRect.width, lessThan(420),
        reason: 'this is the phone layout, not the sidebar window: $pageRect');
  });
}
