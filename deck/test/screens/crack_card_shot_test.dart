// The crack card photographed at a phone's width, in both languages, in the
// two states a reader meets it in: a width the engine computed against its
// limit, and a beam whose inputs are missing, where the card refuses and names
// every field it is waiting for.
//
// The picture is the card itself and nothing else: a full page around it would
// make the card a quarter of the frame, and the thing being judged here is
// whether the two numbers, the ratio and the source line are readable at 360.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/beam/beam_crack.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/crack_card.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/crack_card_panel.dart';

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

/// The reference building's X1, the line the crack check was corrected on.
CrackCardData _computed() {
  final AppState app = AppState();
  app.openProject(referenceProject());
  final reading = app.reading()!;
  final b = reading.beams.firstWhere((x) => x.line.name == 'X1');
  final d = b.design;
  final bool onTop = d.inputs.serviceMomentHogging ?? false;
  final double barDiaMm = onTop ? d.inputs.topBarMm : d.inputs.bottomBarMm;
  return crackCardFor(
    result: d.design.crack,
    widthMm: d.design.widthMm,
    depthMm: d.design.depthMm,
    coverMm: d.inputs.coverMm,
    barDiaMm: barDiaMm,
    barCount: barCountFor(
      onTop ? d.design.result!.asNegRight : d.design.result!.asPos,
      barDiaMm,
    ),
    fcu: d.inputs.fcu,
    fy: d.inputs.fy,
    serviceMomentKnm: d.inputs.serviceMomentKnm,
    section: d.inputs.exposureSection,
    elementId: b.line.name,
  );
}

/// A beam with no cover, no service moment and no exposure section.
CrackCardData _refused() => crackCardFor(
      result: beamCrack(
        bMm: 250,
        hMm: 600,
        coverMm: 0,
        barDiaMm: 16,
        barCount: 3,
        fcu: 30,
        fy: 400,
        serviceMomentKnm: null,
        section: null,
      ),
      widthMm: 250,
      depthMm: 600,
      coverMm: 0,
      barDiaMm: 16,
      barCount: 3,
      fcu: 30,
      fy: 400,
      serviceMomentKnm: null,
      section: null,
    );

void main() {
  setUpAll(_fonts);
  tearDown(clearLanguageOverride);

  for (final String lang in <String>['ar', 'en']) {
    testWidgets('the crack card at 360 wide, $lang', (WidgetTester t) async {
      useLanguageForSession(lang);
      t.view.devicePixelRatio = 2.0;
      t.view.physicalSize = const Size(720, 1200);
      addTearDown(t.view.reset);

      final bool ar = lang == 'ar';
      final AppState state = AppState(
        isAr: ar,
        themeMode: ThemeMode.dark,
        webFonts: false,
      );
      addTearDown(state.dispose);
      await t.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
          theme: AppTheme.build(
            Brightness.dark,
            isAr: ar,
            webFonts: false,
          ),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) => Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: w ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: RepaintBoundary(
                key: const ValueKey<String>('shot'),
                child: Padding(
                  // The phone's width, and the page's own 16 point margin.
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      CrackCardPanel(data: _computed()),
                      const SizedBox(height: 12),
                      CrackCardPanel(data: _refused()),
                    ],
                  ),
                ),
              ),
            ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));

      final RenderRepaintBoundary b = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey<String>('shot')),
      );
      final Uint8List? bytes = await t.runAsync<Uint8List?>(() async {
        final ui.Image image = await b.toImage(pixelRatio: 2.0);
        final ByteData? data =
            await image.toByteData(format: ui.ImageByteFormat.png);
        return data?.buffer.asUint8List();
      });
      expect(bytes, isNotNull, reason: 'no pixels for the $lang card');
      Directory('/downloads').createSync(recursive: true);
      final String path = '/downloads/crack-card-360-$lang.png';
      File(path).writeAsBytesSync(bytes!);
      // ignore: avoid_print
      print('SHOT $path ${bytes.length} bytes');

      // The words the card has to be showing, so a picture of an empty card
      // cannot pass for one: the two numbers, the ratio, and the refusal's
      // named fields.
      final List<String> texts = t
          .widgetList<Text>(find.byType(Text))
          .map((Text w) => w.data ?? '')
          .where((String s) => s.trim().isNotEmpty)
          .toList();
      final CrackCardData computed = _computed();
      expect(
        texts.any((String s) =>
            s.contains(computed.check.value!.toStringAsFixed(3))),
        isTrue,
        reason: 'the computed width is not on the card: $texts',
      );
      expect(
        texts.any((String s) => s.contains(computed.ratio!.toStringAsFixed(2))),
        isTrue,
        reason: 'the ratio is not on the card: $texts',
      );
      expect(
        texts.any((String s) => s.contains(tr('the cover'))),
        isTrue,
        reason: 'the refusal does not name the cover: $texts',
      );
    });
  }
}
