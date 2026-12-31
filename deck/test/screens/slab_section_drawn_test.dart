// The slab's two other drawings, the ones the reference project never reaches:
// the solid panel's section and the ribbed one. Both are gated behind a
// design, so a test that opens the page with an empty project sees neither and
// reads as "the page has one drawing" - which is how a painter that never runs
// passes for a painter that works.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/slab_section_painter.dart';
import 'package:astruct/painters/ribbed_section_painter.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/screen_png.dart';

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

/// A panel with every input the design refuses without, at 5.00 by 6.00 m and
/// 140 mm, and the exposure section the cover is read from.
Project _panel({double type = 0}) => Project(
  name: 'بلاطة',
  modules: <String, Map<String, dynamic>>{
    'cover': <String, dynamic>{'crackSection': 'second', 'slab': 20.0},
    'slab': <String, dynamic>{
      'fcu': 30.0,
      'fy': 400.0,
      'barDia': 10.0,
      'thickness': 140.0,
      'spanM': 5.0,
      'otherSpanM': 6.0,
      'wu': 12.5,
      'wLive': 2.0,
      'shortContinuity': 0.0,
      'longContinuity': 0.0,
      'type': type,
      // The ribbed panel's own numbers, so the ribbed branch has a member to
      // draw rather than a refusal.
      if (type != 0) ...<String, dynamic>{
        'ribSpacingMm': 600.0,
        'ribWidthMm': 150.0,
        'toppingMm': 80.0,
        'ribDepthMm': 300.0,
      },
    },
  },
);

final GlobalKey shot = GlobalKey();

Future<Set<String>> _open(WidgetTester t, Project p) async {
  final AppState app = AppState(webFonts: false)..isAr = true;
  app.openProject(p);
  addTearDown(app.dispose);
  await t.pumpWidget(AppScope(
    state: app,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: RepaintBoundary(
          key: shot, child: const Scaffold(body: SlabScreen())),
    ),
  ));
  await t.pumpAndSettle();
  final Set<String> found = <String>{};
  void collect() {
    for (final CustomPaint cp
        in t.widgetList<CustomPaint>(find.byType(CustomPaint))) {
      final CustomPainter? pt = cp.painter;
      if (pt == null) continue;
      final String n = pt.runtimeType.toString();
      if (n == 'SlabSectionPainter' || n == 'RibbedSectionPainter') found.add(n);
    }
  }

  collect();
  final Iterable<ScrollableState> scs =
      t.stateList<ScrollableState>(find.byType(Scrollable));
  if (scs.isNotEmpty) {
    final ScrollableState sc = scs.first;
    final double max = sc.position.maxScrollExtent;
    for (double y = 0; y <= max + 400; y += 400) {
      sc.position.jumpTo(y.clamp(0.0, max));
      await t.pumpAndSettle();
      collect();
    }
    sc.position.jumpTo(0);
    await t.pumpAndSettle();
  }
  return found;
}

void main() {
  setUpAll(_fonts);

  testWidgets('the solid panel draws its section', (WidgetTester t) async {
    t.view.devicePixelRatio = 2.0;
    t.view.physicalSize = const Size(720, 12000);
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    final Set<String> found = await _open(t, _panel());
    // ignore: avoid_print
    print('SOLID PAINTERS: $found');
    expect(found, contains('SlabSectionPainter'),
        reason: 'the section is drawn when the panel has its inputs');
    expect(t.takeException(), isNull);

    final File png = await savePng(t, shot, 'slab_section_full_360');
    expect(png.existsSync(), isTrue);
  });

  testWidgets('the ribbed panel draws its section', (WidgetTester t) async {
    t.view.devicePixelRatio = 2.0;
    t.view.physicalSize = const Size(720, 12000);
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    final Set<String> found = await _open(t, _panel(type: 1));

    // The four ribbed numbers are the project's own keys (`ribSpacingMm` and
    // its three, seeded into the fields on open): a project that carries them
    // draws the section without anybody typing.
    final Set<String> after = <String>{};
    for (final CustomPaint cp in t.widgetList<CustomPaint>(find.byType(CustomPaint))) {
      final CustomPainter? pt = cp.painter;
      if (pt is RibbedSectionPainter) after.add(pt.runtimeType.toString());
    }
    // ignore: avoid_print
    print('RIBBED PAINTERS: $found -> $after');
    expect(after, contains('RibbedSectionPainter'),
        reason: 'the ribbed branch draws its own section once its numbers are in');
    expect(t.takeException(), isNull);

    final File png = await savePng(t, shot, 'slab_ribbed_360');
    expect(png.existsSync(), isTrue);
  });
}
