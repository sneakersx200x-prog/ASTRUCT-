// The panelled beams card: the share each direction takes, from the engine that
// computes it, and the method the live load picks.
//
// panelled_beams.dart carried the whole panelled method - the shares, the beam
// of each direction, the perimeter beams, the slab steel - and no screen called
// any of it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/panelled_beams.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

BuildingModel _model() => BuildingModel(
  xSpans: <double>[5, 5],
  ySpans: <double>[6],
  floors: 2,
  storeyHeightM: 3.5,
  storeyHeights: <double>[3.5, 3.0],
  columnSideM: 0.5,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
);

Project _project({double? live = 3.0}) => Project(
  name: 'P',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
    if (live != null) 'loads': <String, dynamic>{'live': live},
  },
);

Future<void> _pump(WidgetTester tester, Project p) async {
  await tester.binding.setSurfaceSize(const Size(390, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final AppState state = AppState(webFonts: false);
  addTearDown(state.dispose);
  state.openProject(p);
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: Scaffold(body: BeamsScreen(model: _model())),
      ),
    ),
  );
  await tester.pump();
  await tester.scrollUntilVisible(find.text(tr('Panelled beams')), 400,
      scrollable: find.byType(Scrollable).first);
}

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('each bay carries the shares the engine computed',
      (WidgetTester tester) async {
    await _pump(tester, _project());

    final PanelledShares? shares =
        panelledShares(longSpanM: 6, shortSpanM: 5);
    expect(shares, isNotNull, reason: 'the fixture has no shares');
    if (shares == null) return;

    expect(find.textContaining('alpha ${shares.alpha.toStringAsFixed(3)}'),
        findsWidgets,
        reason: 'the share the short direction takes is not on the page');
    expect(find.textContaining('beta ${shares.beta.toStringAsFixed(3)}'),
        findsWidgets);
  });

  testWidgets('no live load means no method, and the page says so',
      (WidgetTester tester) async {
    await _pump(tester, _project(live: null));

    expect(find.text(tr('no live load is entered, so no method is chosen')),
        findsOneWidget);
  });
}
