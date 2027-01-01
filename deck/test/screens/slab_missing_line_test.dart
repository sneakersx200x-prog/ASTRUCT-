// The line a slab sheet prints when it cannot compute.
//
// Two things the parent asked for, and one thing the sheet was already doing
// that must not break: the grades print the project's numbers even when the
// cover is missing, the gap line names the first gap and where it is entered,
// and it counts the gaps behind it instead of printing them all in a row.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// A project that is not the app's defaults: fcu 25 and fy 360 are numbers no
/// default holds, so a row that prints them is reading the project.
Project _project({bool longContinuity = false, bool spans = true}) => Project(
  name: 'slab gaps',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[4.2, 4.2],
      'ySpans': <double>[5.5, 5.5],
      'floors': 3,
      'storeyHeights': <double>[3.1, 3.1, 3.1],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
      'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5,
    },
    'slab': <String, dynamic>{
      'fcu': 25, 'fy': 360, 'barDia': 12, 'thickness': 140,
      if (spans) 'spanM': 4.2,
      if (spans) 'otherSpanM': 5.5,
      'shortContinuity': 0,
      if (longContinuity) 'longContinuity': 1,
      'sustainedLiveFraction': 0.3,
    },
  },
);

Future<List<String>> _open(WidgetTester t, Project p) async {
  useLanguageForSession('ar');
  t.view.physicalSize = const Size(720, 12000);
  t.view.devicePixelRatio = 2.0;
  addTearDown(t.view.reset);
  final AppState s = AppState(isAr: true, webFonts: false)..openProject(p);
  addTearDown(s.dispose);
  await t.pumpWidget(AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: const Scaffold(body: SlabScreen()),
    ),
  ));
  await t.pumpAndSettle();
  return t
      .widgetList<Text>(find.byType(Text))
      .map((Text w) => w.data ?? '')
      .where((String x) => x.trim().isNotEmpty)
      .toList();
}

String _gapLine(List<String> texts) => texts.firstWhere(
  (String x) => x.contains(tr('Not computed')) && x.contains(tr('missing')),
  orElse: () => '',
);

void main() {
  testWidgets('the grades print the project while the cover is missing',
      (WidgetTester t) async {
    final List<String> texts = await _open(t, _project());
    final List<String> fields = t
        .widgetList<TextField>(find.byType(TextField))
        .map((TextField w) => w.controller?.text ?? '')
        .take(3)
        .toList();
    expect(fields[0], '25', reason: 'fcu comes from the project');
    expect(fields[1], '360', reason: 'fy comes from the project');
    expect(fields[2], '', reason: 'the cover is the number that is absent');
    expect(_gapLine(texts), isNotEmpty);
  });

  testWidgets('the line names the first gap and where it is entered',
      (WidgetTester t) async {
    // This project has two gaps: the cover, and the long-way continuity. The
    // line names the cover and counts the continuity behind it.
    final String line = _gapLine(await _open(t, _project()));
    expect(line, contains(tr('Clear cover')));
    expect(line, contains(tr('cover card')));
    expect(line, contains(trf('and {0} more', <String>['1'])));
    // And the grades are not gaps: the project holds them.
    expect(line, isNot(contains(tr('Concrete fcu'))));
    expect(line, isNot(contains(tr('Steel fy'))));
  });

  testWidgets('the gaps behind the first are counted, not listed',
      (WidgetTester t) async {
    final String line = _gapLine(await _open(t, _project(longContinuity: true)));
    expect(line, contains(tr('Clear cover')));
    // The cover is the only gap left, so there is nothing behind it to count.
    expect(line, isNot(contains(trf('and {0} more', <String>['1']))));
    expect(line, isNot(contains(tr('Continuous edges, long way'))),
        reason: 'the gaps behind the first are counted, not named');
  });

  testWidgets('the sheet says where the cover is entered', (WidgetTester t) async {
    final List<String> texts = await _open(t, _project());
    expect(
      texts.any((String x) => x.contains(tr('the clear cover is not entered: '
          'the cover card holds it, and no row here computes until it does'))),
      isTrue,
    );
  });
}
