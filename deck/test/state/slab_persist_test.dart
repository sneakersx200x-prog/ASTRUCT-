// The slab's panel survives the project, and the sheet's design comes off it.
//
// The screen has always written its five fields, and the table under them has
// always printed. What the sheet needs is the panel: two spans, the load and
// its two parts, and how many edges are continuous. Those were typed nowhere,
// so the sheet had no slab to print even on a project with a full table.
//
// The path held here is the whole one: the field, the saved module, the closed
// and reopened file, the reader, the engine. The number at the end is compared
// with the engine's own call on the same inputs - a screen that prints its own
// arithmetic would pass a weaker test and fail a reader.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/design/slab/slab_project_design.dart';
import 'package:astruct/engine/input/project/slab_from_project.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() =>
    Project(name: 'b501q', modules: <String, Map<String, dynamic>>{});

Future<SaveResult> _keep(Project p) async => SaveResult.saved(DateTime.now());

Widget _page(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('the panel typed on the screen is in the file after a reopen, '
      'and the design off it is the engine\'s own', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState state = AppState(isAr: false, webFonts: false);
    final Project project = _project();
    state.openProject(project);
    addTearDown(state.dispose);

    await tester.pumpWidget(_page(state, SlabScreen(project: project, save: _keep)));
    await tester.pumpAndSettle();

    const Map<String, String> typed = <String, String>{
      'spanM': '4',
      'otherSpanM': '5',
      'wu': '12.5',
      'shortContinuity': '1',
      'longContinuity': '0',
      'wDead': '8.0',
      'wLive': '3.0',
      'fcu': '30',
      'fy': '400',
      'cover': '20',
      'barDia': '12',
      'thickness': '140',
    };
    for (final MapEntry<String, String> e in typed.entries) {
      final Finder f = find.byKey(ValueKey<String>(e.key));
      expect(f, findsOneWidget, reason: 'the screen has no field for ${e.key}');
      await tester.enterText(f, e.value);
      await tester.pump();
    }

    // The screen writes as it goes, so the project already holds the panel.
    expect(project.modules['slab']?['spanM'], 4);
    expect(project.modules['slab']?['wLive'], 3);

    // Close the project and open the file: what the sheet will read.
    final Project reopened = Project.fromJson(
      jsonDecode(jsonEncode(project.toJson())) as Map<String, dynamic>,
    );
    final SlabFromProject read = slabFromProject(reopened);
    expect(read.missing, isEmpty, reason: 'every input the design needs is saved');

    final TwoWayDesign? designed = read.design();
    expect(designed, isNotNull);

    final TwoWayDesign? direct = designTwoWaySolid(
      shortSpan: 4,
      longSpan: 5,
      wuKnm2: 12.5,
      wDeadKnm2: 8,
      wLiveKnm2: 3,
      fcu: 30,
      fy: 400,
      coverMm: 20,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 0,
      thicknessOverrideMm: 140,
    );
    expect(direct, isNotNull);
    expect(designed?.thickness, 140, reason: 'the sheet prints the thickness he entered');
    expect(designed?.thickness, direct?.thickness);
    expect(designed?.shortSpan, direct?.shortSpan);
    expect(designed?.longSpan, direct?.longSpan);
    expect(designed?.ratio, direct?.ratio);
    expect(designed?.asPosShort, direct?.asPosShort);
  });

  test('a project with no slab names the input it is missing, and designs '
      'nothing', () {
    final SlabFromProject read = slabFromProject(_project());
    expect(read.design(), isNull);
    expect(read.missing, contains('the short span'));
    expect(read.missing, contains('the design load'));
    expect(read.missing, contains('the concrete grade'));
  });

  test('a panel with no continuous edge is a panel, not a missing input', () {
    final Project p = _project()
      ..modules['slab'] = <String, dynamic>{
        'spanM': 4.0,
        'otherSpanM': 5.0,
        'wu': 12.5,
        'wDead': 8.0,
        'wLive': 3.0,
        'fcu': 30.0,
        'fy': 400.0,
        'cover': 20.0,
        'barDia': 12.0,
      };
    final SlabFromProject read = slabFromProject(p);
    expect(read.missing, isEmpty);
    expect(read.shortContinuity, 0);
    expect(read.longContinuity, 0);
    expect(read.design(), isNotNull);
  });
}
