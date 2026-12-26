@Tags(['golden'])
library;

// The key is measured in the language it is read in.
//
// A painter has no BuildContext, so it asks the app which language it is in and
// lays the sentence out in that direction. Measuring an Arabic sentence in the
// Latin direction measures a different shape, and a shape that is too narrow is
// a sentence cut off on the drawing. This compares what the painter computes
// with what the app would draw for the same string.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/design/tokens.dart';
import 'package:astruct/l10n.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_doc.dart';
import 'package:astruct/plan_editor/plan_editor_screen.dart' hide planTracking;
import 'package:astruct/plan_editor/plan_legend.dart';
import 'package:astruct/project_store.dart';

import 'app_frame.dart';

Future<void> _loadFonts() async {
  const fonts = {
    'Manrope': 'Manrope.ttf',
    'NotoSansArabic': 'NotoSansArabic-Regular.ttf',
  };
  for (final e in fonts.entries) {
    final file = File('assets/fonts/${e.value}');
    if (!file.existsSync()) continue;
    final loader = FontLoader(e.key)
      ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
}

Offset _screenOf(WidgetTester tester, Offset model) {
  final rect = tester.getRect(find.byType(PlanCanvas));
  final vp = tester.widget<PlanCanvas>(find.byType(PlanCanvas)).viewport;
  return rect.topLeft + vp.toScreen(model);
}

Future<void> _wall(WidgetTester tester, Offset a, Offset b) async {
  await tester.tap(find.text('حيطة'));
  await tester.pump();
  await tester.tapAt(_screenOf(tester, a));
  await tester.pump();
  await tester.tapAt(_screenOf(tester, b));
  await tester.pump();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  late Directory docs;
  late ProjectStore store;

  setUp(() async {
    docs = await Directory.systemTemp.createTemp('astruct-legend');
    store = ProjectStore(docsRoot: docs);
    AppState.instance.store = store;
    await AppState.instance.createProject(
      name: 'legend',
      xSpans: const [6, 6],
      ySpans: const [4, 4],
      floors: 1,
      storeyHeightM: 3.0,
    );
    for (final k in ['finishes', 'plaster', 'partitions', 'extra']) {
      AppState.instance.setLoad(k, 1.0);
    }
    AppState.instance.setLoad('live', 2.0);
  });

  tearDown(() async {
    store.dispose();
    if (await docs.exists()) await docs.delete(recursive: true);
    AppState.instance.project = null;
  });

  test('the direction follows the app, not a constant', () {
    AppState.instance.setLanguage('en');
    expect(legendDirection(), TextDirection.ltr);
    AppState.instance.setLanguage('ar');
    expect(legendDirection(), TextDirection.rtl);
  });

  testWidgets('the key measured in Arabic is the width the app draws', (
    tester,
  ) async {
    AppState.instance.setLanguage('ar');
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      appFrame(const PlanEditorScreen(initial: PlanDoc.empty), language: 'ar'),
    );
    await _settle(tester);
    await _wall(tester, const Offset(0, 0), const Offset(6, 0));
    await _settle(tester);

    final doc = tester.widget<PlanCanvas>(find.byType(PlanCanvas)).doc;
    final entries = planLegend(doc, hasSlab: true);
    expect(entries, isNotEmpty, reason: 'the sheet has a key to measure');

    // The style the painter uses for the word of a row.
    final style = TextStyle(
      fontFamily: 'Manrope',
      fontFamilyFallback: const ['NotoSansArabic'],
      fontSize: MTypeSheet.forPalette(SheetPalette.cad).unit.fontSize,
      fontWeight: FontWeight.w600,
      letterSpacing: planTracking(0.2),
      color: SheetPalette.cad.ink,
    );

    for (final e in entries) {
      final text = tr(e.label);
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: legendDirection(),
      )..layout();

      // What the app draws for the same string, in the same direction. The
      // Text is given loose constraints and no wrapping, so its box is the
      // string's own width and not the width of the page.
      await tester.pumpWidget(
        appFrame(
          Center(
            child: Text(
              text,
              style: style,
              textDirection: legendDirection(),
              softWrap: false,
            ),
          ),
          language: 'ar',
        ),
      );
      await tester.pump();
      final drawn = tester.getSize(find.text(text)).width;
      expect(
        painter.width,
        closeTo(drawn, 1.0),
        reason: 'the key measures "$text" as the app draws it',
      );
    }

    // The tooltips the taps opened are timers: they are let run out, so the
    // test reports the key and not a timer it made itself.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });
}
