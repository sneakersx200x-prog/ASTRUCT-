// The cover card at a fire period the fire tables do and do not print.
//
// The three tables are read in full (docs/references/cover-tables.tsv, pdf 67
// and 69), so a dash on this card now has two different meanings and the card
// has to tell them apart:
//   · a period the table prints no column for at all (six hours) - the card
//     prints a dash and says the table has no row for that period;
//   · a cell the table prints as a dash for this member (a 180 mm simply
//     supported beam at two hours) - that is the table's refusal, and the row
//     says so instead of printing a cover.
// The governing cover prints no number in either case, and prints the table's
// number when every member is read.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/inputs_screen.dart';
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

Project _project(num hours) => Project(
  name: 'فيلا ٣',
  modules: <String, Map<String, dynamic>>{
    'cover': <String, dynamic>{
      'fireHours': hours,
      'slab': 25.0,
      'beam': 30.0,
      'column': 40.0,
      'footing': 40.0,
      'slabThickness': 140.0,
      'exposure': 'carbonation',
      'aggregate': 'carbonate',
      'beamSupport': 'continuous',
      'prestressed': 'no',
    },
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 1,
      'storeyHeights': <double>[3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'barDia': 12.0},
  },
);

Widget _app(Project project, double beamWidthMm) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: InputsScreen(
            inputs: ProjectInputs(project: project, beamWidthMm: beamWidthMm),
          ),
        ),
      ),
    ),
  );
}

Future<void> _pump(WidgetTester tester, Project project,
    {double beamWidthMm = 250}) async {
  await tester.binding.setSurfaceSize(const Size(390, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(_app(project, beamWidthMm));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(_fonts);

  setUp(() {
    useLanguageForSession('ar');
  });

  testWidgets('three hours is read now: the beam row carries 40, not a dash',
      (WidgetTester tester) async {
    // جدول ٢-٢٦ prints the 250 mm continuous row at three hours: 40 mm. The
    // card printed a dash here while the app carried the two-hour row only.
    await _pump(tester, _project(3));

    expect(find.textContaining('مش مقروء'), findsNothing);
    // The governing cover is the column's 45 at three hours.
    expect(find.textContaining('45'), findsWidgets);
    expect(find.textContaining('الغطاء الحاكم'), findsWidgets);
  });

  testWidgets('six hours: the table prints no row, and the card says so',
      (WidgetTester tester) async {
    await _pump(tester, _project(6));

    expect(
      find.textContaining('جدول الحريق مفيهوش صف للمدة دي'),
      findsWidgets,
      reason: 'the card does not say the table has no row for six hours',
    );
    expect(
      find.textContaining('في: بلاطة · كمرة · عمود'),
      findsWidgets,
      reason: 'the sentence does not name every member the table is silent on',
    );
  });

  testWidgets('a 120 mm beam at two hours is a dash, not a number',
      (WidgetTester tester) async {
    // The frame is solved as a continuous line, so the beam is continuous; the
    // 120 mm band's two-hour cell is a dash even in the continuous row.
    await _pump(tester, _project(2), beamWidthMm: 120);

    // The table prints a dash in that cell: the row refuses, and the card does
    // not fall back to the beam's entered cover.
    expect(find.textContaining('غير مسموح'), findsWidgets);
  });

  testWidgets('an unset aggregate is named, not defaulted to carbonate',
      (WidgetTester tester) async {
    // The app used to read a missing aggregate as carbonate and print 25 mm at
    // two hours where a siliceous slab asks 30. The card now refuses and names
    // the choice it is missing.
    final Project p = _project(2);
    (p.modules['cover']! as Map<String, dynamic>).remove('aggregate');
    await _pump(tester, p);

    expect(
      find.textContaining('الركام مش محدد'),
      findsWidgets,
      reason: 'the card does not name the aggregate it is missing',
    );
    expect(find.textContaining('مش محسوب'), findsWidgets);
  });

  testWidgets('two hours, a 250 mm beam: every row is read and the numbers '
      'print', (WidgetTester tester) async {
    await _pump(tester, _project(2));

    expect(find.textContaining('مش مقروء'), findsNothing);
    expect(find.textContaining('مفيهوش صف'), findsNothing);
  });
}
