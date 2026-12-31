// The bar at 360: every control he touches while drawing is a fingertip's
// target, and the counts are where they have room.
//
// The three most used controls on the page were 20x20 dp inside a shrink-wrap
// style - a target a thumb misses and reads as a dead button. The counts shared
// the same 360 px row and were shrunk to 0.71 of their size to fit, which is
// how a ٥ came out looking like a ٠.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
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
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

Widget _app(AppState state) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Scaffold(body: PlanEditorScreen()),
      ),
    );

Project _project() => Project(
      name: 'مبنى',
      modules: <String, Map<String, dynamic>>{
        'walls': <String, dynamic>{
          'rows': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'W1', 'x0': 1.0, 'y0': 1.0, 'x1': 6.0, 'y1': 1.0, 't': 250, 'h': 3000},
            <String, dynamic>{'id': 'W2', 'x0': 6.0, 'y0': 1.0, 'x1': 6.0, 'y1': 5.0, 't': 250, 'h': 3000},
            <String, dynamic>{'id': 'W3', 'x0': 6.0, 'y0': 5.0, 'x1': 1.0, 'y1': 5.0, 't': 250, 'h': 3000},
            <String, dynamic>{'id': 'W4', 'x0': 1.0, 'y0': 5.0, 'x1': 1.0, 'y1': 1.0, 't': 250, 'h': 3000},
            <String, dynamic>{'id': 'W5', 'x0': 1.0, 'y0': 1.0, 'x1': 6.0, 'y1': 5.0, 't': 250, 'h': 3000},
          ],
          'openings': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'O1', 'wallId': 'W1', 'kind': 'door',
              'from': 1.0, 'width': 0.9, 'height': 2.1, 'sill': 0.0,
            },
          ],
        },
      },
    );

Future<AppState> _pump(WidgetTester tester) async {
  useLanguageForSession('ar');
  addTearDown(tester.view.reset);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(360, 780);
  final AppState state = AppState(isAr: true, webFonts: false);
  addTearDown(state.dispose);
  state.openProject(_project());
  await tester.pumpWidget(_app(state));
  await tester.pumpAndSettle();
  return state;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('every control on the bar is a 48 dp target at 360', (
    WidgetTester tester,
  ) async {
    await _pump(tester);

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_bar_360.png'));

    final List<String> tooltips = <String>[
      tr('Pick the pen up: drag on the sheet to draw a wall'),
      tr('Hand: drag the sheet, do not draw on it'),
      tr('Pick the eraser up: tap a wall or a piece to delete it'),
      tr('Add'),
      tr('Undo'),
      tr('DONE'),
      tr('More tools'),
    ];
    for (final String tip in tooltips) {
      final Finder f = find.byTooltip(tip);
      expect(f, findsOneWidget, reason: '"$tip" must be on the bar');
      final Size s = tester.getSize(f);
      expect(s.width, greaterThanOrEqualTo(48.0),
          reason: '"$tip" is ${s.width} dp wide; a fingertip needs 48');
      expect(s.height, greaterThanOrEqualTo(48.0),
          reason: '"$tip" is ${s.height} dp tall; a fingertip needs 48');
    }

    // The counts are not on this bar: they moved to the rows bar under the
    // drawing, where they keep their own size.
    expect(find.textContaining('5'), findsNothing,
        reason: 'no count competes with the targets on the tool bar');
    expect(find.text(trf('rows ({0})', <String>['6'])), findsOneWidget,
        reason: 'five walls and one opening are six rows');
    expect(find.text('٥ حيطان'), findsOneWidget,
        reason: 'the wall count is in the rows bar, at its own size');
    expect(find.text('فتحة واحدة'), findsOneWidget);


  });
}
