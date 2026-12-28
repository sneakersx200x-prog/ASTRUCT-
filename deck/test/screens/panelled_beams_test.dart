// Panelled beams, held to the engine: the shares are Grashoff's alpha and beta
// for the panel's span ratio, and the card prints them as the engine computes
// them, in both directions.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/panelled_beams.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/beam_extras.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the shares the panel splits into are the engine\'s',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const PanelledBeamsCard(fcu: 30, fy: 400)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey<String>('pb_w')),
      '20',
    );
    await tester.pump();

    final PanelledShares shares = panelledShares(
      longSpanM: 5,
      shortSpanM: 4,
    )!;
    expect(
      find.text(shares.spanRatio.toStringAsFixed(3)),
      findsOneWidget,
      reason: 'the span ratio the engine computed is not on the card',
    );
    expect(
      find.text(shares.alpha.toStringAsFixed(4)),
      findsOneWidget,
      reason: 'the short direction\'s share is not the engine\'s',
    );
    expect(
      find.text(shares.beta.toStringAsFixed(4)),
      findsOneWidget,
      reason: 'the long direction\'s share is not the engine\'s',
    );
    expect(
      find.text('The beams spanning the short direction'),
      findsOneWidget,
    );
    expect(find.text('The beams spanning the long direction'), findsOneWidget);

    // And each direction is designed on its own share, not on the other's.
    final PanelledBeamDesign? shortWay = panelledBeamFor(
      wAverageKnm2: 20,
      share: shares.alpha,
      spacingM: 5,
      spanM: 4,
      otherSpacingM: 4,
      slabThicknessMm: 140,
      beamWidthMm: 250,
      beamDepthMm: 600,
      coverMm: 25,
      barMm: 16,
      fcu: 30,
      fy: 400,
    );
    expect(shortWay, isNotNull);
    expect(
      find.text('${shortWay!.share.toStringAsFixed(4)}'),
      findsWidgets,
      reason: 'the share the short direction was designed on is not printed',
    );
  });
}
