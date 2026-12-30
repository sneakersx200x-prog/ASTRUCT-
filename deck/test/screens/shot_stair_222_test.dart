// The stair draws on a project that has no slab in it.
//
// The cover a stair is detailed to was read through the slab: `slabCoverMmFor`
// asked the slab panel for a cover, so a building with a stair and no slab
// entered had no stair either. The page refused with "the project has not typed
// a slab cover", and there is no slab field on that page to type it into.
//
// A stair is a member with a fire rating and an environment of its own: the
// cover is the greatest of the fire row at the project's period and the
// environment row for the condition it chose. That is a number the tables can
// answer without a slab existing, and this test holds the page to it - the
// picture, not the number.
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shot_dir.dart';

import 'package:astruct/engine/input/covers/durability_table.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/stair_view_painter.dart' show StairViewBox;
import 'package:astruct/screens/stair/stair_screen.dart';
import 'package:astruct/state/app_state.dart';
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
    await l.load();
  }
}

/// The master's own stair project - a bay marked, the grades entered - with a
/// cover module that holds the fire period and the environment and **no slab
/// cover at all**.
Project _project({bool withCover = true}) => Project(
  name: 'عبدالرحمن',
  modules: <String, Map<String, dynamic>>{
    'stair': <String, dynamic>{'landingSupport': 'beam'},
    if (withCover)
      'cover': <String, dynamic>{
        'fireHours': 2,
        'aggregate': 'carbonate',
        'prestressed': 'no',
        'exposure': 'carbonation',
        kDurabilityConditionKey: 'chlorides_wet_dry_cycles',
      },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
    'model': <String, dynamic>{
      'xSpans': <double>[4, 4],
      'ySpans': <double>[5],
      'floors': 5,
      'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.15,
      'stairI': 1,
      'stairJ': 0,
    },
  },
);

Widget _page(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: Scaffold(
      body: RepaintBoundary(
        key: const ValueKey<String>('shot'),
        child: const StairScreen(),
      ),
    ),
  ),
);

Future<AppState> _pump(WidgetTester tester, Project p) async {
  await tester.binding.setSurfaceSize(const Size(390, 2000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final AppState state = AppState(isAr: true, webFonts: false);
  addTearDown(state.dispose);
  state.openProject(p);
  await tester.pumpWidget(_page(state));
  await tester.pumpAndSettle();
  return state;
}

void main() {
  setUpAll(() async {
    await _fonts();
    useLanguageForSession('ar');
  });

  testWidgets('a stair on a project with no slab cover is still drawn', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _project());

    // The picture: the plan and the section are on the page.
    expect(find.byType(StairViewBox), findsWidgets);
    expect(find.textContaining('مش مرسوم'), findsNothing);
  });

  testWidgets('the card names the cover the stair is detailed to', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _project());

    // Table (2-22)'s wet and dry cycles with chlorides ask 60 mm; the fire row
    // at two hours asks 25. The card shows the greater, and names the table it
    // came from: 2-22 is the chlorides table, and the fire table (2-25) does
    // not hold this number.
    expect(find.textContaining('60 mm'), findsWidgets);
    expect(find.textContaining('(2-22)'), findsWidgets);
    expect(find.textContaining('2-25'), findsNothing);
    final RenderRepaintBoundary boundary =
        tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey<String>('shot')),
    );
    final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 1.2);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    });
    if (bytes != null) shotFile('stair-page-2-22.png').writeAsBytesSync(bytes);
  });

  testWidgets('with nothing stating a cover the refusal offers the way in', (
    WidgetTester tester,
  ) async {
    // No cover module at all: no typed value, no fire period, no condition.
    // That is the state the master refuses in, and it keeps refusing - but the
    // refusal now carries the button to the page that holds the field, because
    // the stair page has no field of its own.
    await _pump(tester, _project(withCover: false));

    expect(find.textContaining('مش مرسوم'), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('stair-open-cover')),
      findsOneWidget,
    );
  });
}
