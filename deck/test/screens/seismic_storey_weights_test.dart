// The storey weights, as data and as a line.
//
// Two questions, two tests. The data one asks whether the number the page will
// show is the model's number; the widget one asks whether the line that says so
// prints what it should. Reading the page itself would answer neither: a lazy
// page does not build what is below the viewport, so a finder that comes back
// empty says the widget was not built, not that it was not written.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/quantities/storey_weights.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/storey_weight_notes.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

StoreyWeights _referenceWeights() {
  final Project p = referenceProject();
  final BuildingModel m = modelFor3D(p)!;
  return storeyWeightsOf(
    project: p,
    model: m,
    reading: ProjectReading.read(project: p, model: m),
  );
}

Widget _page(Widget child) => MaterialApp(
  theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
  debugShowCheckedModeBanner: false,
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(body: Padding(padding: const EdgeInsets.all(12), child: child)),
  ),
);

void main() {
  setUpAll(() async {
    await _load('Inter', 'assets/fonts/Inter.ttf');
    await _load('IBM Plex Sans Arabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _load('Roboto', 'assets/fonts/Inter.ttf');
    await _load('MaterialIcons', 'test/fixtures/fonts/MaterialIcons-Regular.otf');
  });

  test('the numbers the page shows are the model\'s', () {
    final StoreyWeights w = _referenceWeights();
    expect(w.missingEn, isNull);
    expect(w.storeys.length, 5);
    // What the page prints, to one decimal.
    expect(w.totalDeadKN.toStringAsFixed(1), '8548.2');
    expect(w.totalLiveKN.toStringAsFixed(1), '1800.0');
    expect(w.storeys.first.deadKN.toStringAsFixed(1), '1745.5');
    // The part of the building the model cannot count is named, not zero.
    expect(w.storeys.first.notCountedEn.join(' '), contains('the walls'));
  });

  testWidgets('the line says where the number came from and what is not in it', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    await tester.pumpWidget(_page(StoreyWeightNotes(
      weights: _referenceWeights(),
      overridden: const <int>{},
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('من الموديل'), findsOneWidget);
    expect(find.textContaining('8548.2'), findsOneWidget);
    expect(find.textContaining('1800.0'), findsOneWidget);
    expect(find.textContaining('غير معدود'), findsOneWidget);
    // The page prints the dictionary's sentence, not the engine's field: the
    // engine carries the fact, and the words are looked up. While the Arabic
    // for the key is not in the dictionary the two are the same string, and
    // this test says so rather than pretending the page reads Arabic.
    expect(
      find.text(
        '${tr('not counted')}: '
        '${tr('the walls: the material takeoff has no inputs for this building, so their weight is not in this number')}',
      ),
      findsOneWidget,
    );
    // No storey was typed over, so the line that names them is not there.
    expect(find.textContaining('مكتوب بالإيد'), findsNothing);
  });

  testWidgets('a storey typed over the model\'s is named by its number', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    await tester.pumpWidget(_page(StoreyWeightNotes(
      weights: _referenceWeights(),
      overridden: const <int>{0, 2},
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('مكتوب بالإيد على الشاشة'), findsOneWidget);
    expect(find.textContaining('\u20661\u2069'), findsOneWidget,
        reason: 'the storey number is isolated inside the Arabic sentence');
    expect(find.textContaining('\u20663\u2069'), findsOneWidget);
  });

  testWidgets('a project the model cannot weigh prints no number at all', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    await tester.pumpWidget(_page(const StoreyWeightNotes(
      weights: null,
      overridden: <int>{},
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('من الموديل'), findsNothing);
  });

  testWidgets('the line, as a picture', (WidgetTester tester) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    await tester.binding.setSurfaceSize(const Size(360, 150));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          key: const ValueKey<String>('shot'),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: StoreyWeightNotes(
                weights: _referenceWeights(),
                overridden: const <int>{0},
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final RenderRepaintBoundary boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey<String>('shot')));
    final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    });
    expect(bytes, isNotNull);
    Directory('/downloads').createSync(recursive: true);
    File('/downloads/seismic-storey-weights.png').writeAsBytesSync(bytes!);
    // ignore: avoid_print
    print('SHOT /downloads/seismic-storey-weights.png');
  });
}
