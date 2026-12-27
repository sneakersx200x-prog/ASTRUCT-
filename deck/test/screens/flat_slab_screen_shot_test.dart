// The flat slab photographed from inside the app: the app's own theme and
// fonts, on a phone and on a desktop, on the two tabs that carry numbers.
//
// Two states are recorded because they are the two a reader acts on: the
// numbers, and the checks with their keys and clauses.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/flat_slab.dart';
import 'package:astruct/screens/flat_slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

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
    l.addFont(
      Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())),
    );
    await l.load();
  }
}

void main() {
  final input = FlatSlabInput(
    spanXM: 6,
    spanYM: 5,
    thicknessMm: 200,
    coverMm: 25,
    barDiaMm: 12,
    columnXmm: 400,
    columnYmm: 800,
    columnReactionKn: 300,
    fcu: 30,
    fy: 420,
    panelsX: 3,
    panelsY: 3,
    liveLoadKnm2: 6.5,
    deadLoadKnm2: 4,
    adjacentSpanDiff: 0.05,
    // Condition 2 is three limits, and a project supplies all three: the bays
    // that are not adjacent, and the edge bay against its interior neighbour.
    nonAdjacentSpanDiff: 0.05,
    edgeBayM: 4,
    interiorBayM: 5,
  );

  for (final (name, size, tab) in const [
    ('flat_slab_opening', Size(430, 1400), 0),
    ('flat_slab_section', Size(430, 1200), 0),
    ('flat_slab_results', Size(430, 1200), 3),
    ('flat_slab_checks', Size(430, 1400), 4),
    ('flat_slab_desktop_checks', Size(1280, 1400), 4),
  ]) {
    testWidgets('flat slab screen: $name', (tester) async {
      await _loadFonts();
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;

      await tester.pumpWidget(
        AppScope(
          state: AppState(webFonts: false),
          child: MaterialApp(
            theme: AppTheme.build(Brightness.light, isAr: false),
            // The opening shot is the screen as it opens: its own fields, its
            // own defaults, and its own state line.
            home: name == 'flat_slab_opening'
                ? const FlatSlabScreen()
                : FlatSlabScreen(initial: input),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('tab-$tab')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
