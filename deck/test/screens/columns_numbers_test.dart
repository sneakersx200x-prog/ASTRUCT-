import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The number on the page is the number the engine returned, in its own row.
///
/// The golden beside this file says the page looks the same. It cannot say the
/// page says the truth: the columns golden kept drawing 393.9 / 2087 / 9.66
/// while the engine returned 377.1 / 1986 / 9.43, and a picture that testifies
/// to a number is worse than a red test, because a red test gets read.
///
/// The design has to be the screen's own design. The first version of this test
/// built the workbook's frozen reference and compared it with a page designed
/// from the project: it reported a disagreement of 1041.1 against 377.1 that
/// was two different buildings, not two different numbers. The screen designs
/// the project's model, so the test does too.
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

Project _project() => Project(
  name: 'columns page',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
  },
);

/// The value cell's text, built the way the page builds it.
String _cell(ColumnCheck row) {
  final bool ceiling = row.atMost;
  final double? required = ceiling ? row.value : row.limit;
  final double? available = ceiling ? row.limit : row.value;
  if (row.verdict == CheckVerdict.notComputed ||
      required == null ||
      available == null) {
    return '';
  }
  return '${required.toStringAsFixed(1)} / ${available.toStringAsFixed(1)} '
      '${row.unit}';
}

final RegExp _bidi = RegExp(r'[\u2066\u2067\u2068\u2069]');

List<String> _drawn(WidgetTester tester) {
  final List<String> out = <String>[];
  for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
    final String? d = t.data ?? t.textSpan?.toPlainText();
    if (d == null || d.isEmpty) continue;
    out.add(d.replaceAll(_bidi, ''));
  }
  return out;
}

void main() {
  setUpAll(_fonts);

  testWidgets('every row prints its own numbers', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);

    // The design the screen itself designs: the project's model, its grades.
    final ColumnsConfig config = columnsConfigOf(
      model: state.model!,
      project: state.project,
      fcu: 30,
      fy: 420,
    );
    final ColumnsDesign design = modelColumnDesign(state.model!, config);

    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Scaffold(body: ColumnsScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    final List<String> drawn = _drawn(tester);
    final List<String> missing = <String>[];
    var rows = 0;
    var empty = 0;
    for (final ColumnGroupResult g
        in design.groups.where((ColumnGroupResult g) => g.active)) {
      for (final ColumnCheck r in columnChecks(
        g,
        lambdaLimit: design.config.lambdaLimit,
      )) {
        rows++;
        final String want = _cell(r);
        if (want.isEmpty) {
          empty++;
          continue;
        }
        if (!drawn.contains(want)) {
          missing.add('${g.code}/${r.id}: the engine makes "$want", the page '
              'does not print it');
        }
      }
    }
    expect(rows, greaterThan(50), reason: 'the loop found almost no rows');
    expect(missing, isEmpty,
        reason: 'the page prints numbers the engine did not make:\n'
            '${missing.take(10).join('\n')}');
    // ignore: avoid_print
    print('ROWS=$rows EMPTY=$empty');
    clearLanguageOverride();
  });
}
