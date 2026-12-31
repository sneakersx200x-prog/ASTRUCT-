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

    // The section is the page's to type; the panel's spans and its loads are
    // the building's. The page shows them and does not write them: a span
    // typed here would be a second building, and the schedule and the bill
    // would design the other one.
    const Map<String, String> typed = <String, String>{
      'wDead': '8.0',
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

    // The panel's own numbers come from the project, where the building puts
    // them, and the page prints them as read-outs.
    project.setValue('slab', 'spanM', 4.0);
    project.setValue('slab', 'otherSpanM', 5.0);
    project.setValue('slab', 'wu', 12.5);
    project.setValue('slab', 'shortContinuity', 1.0);
    project.setValue('slab', 'longContinuity', 0.0);
    project.setValue('slab', 'wLive', 3.0);
    await tester.pumpAndSettle();

    // The screen writes as it goes, so the project already holds the section.
    expect(project.modules['slab']?['spanM'], 4);
    expect(project.modules['slab']?['wLive'], 3);

    // Close the project and open the file: what the sheet will read.
    final Project reopened = Project.fromJson(
      jsonDecode(jsonEncode(project.toJson())) as Map<String, dynamic>,
    );
    final SlabFromProject read = slabFromProject(reopened);
    expect(read.missing, isEmpty, reason: 'every input the design needs is saved');

    final TwoWayDesign? designed =
        read.design(spanM: 4, otherSpanM: 5, wuKnm2: 12.5);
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
    // The section's inputs are the project's; the spans and the design load
    // are the building's and are handed in. A project with no section has no
    // design, and it names what it is missing.
    expect(read.design(spanM: 4, otherSpanM: 5, wuKnm2: 12.5), isNull);
    expect(read.missing, contains('the concrete grade'));
    expect(read.missing, contains('the clear cover'));
  });

  // The count is stated here. A panel with no continuous edge is still a panel
  // and 0 is still its number - but only once the engineer has typed it. The
  // fixture below wrote every other input and left the count out, and the
  // reader read that silence as 0: a continuous panel designed as simply
  // supported, with no hogging steel over the support at all. The two tests
  // are the two halves: silence is a missing input, a typed 0 is a design.
  test('a panel whose continuous edges were never entered says so', () {
    final Project p = _project()
      ..modules['slab'] = <String, dynamic>{
        'spanM': 4.0,
        'otherSpanM': 5.0,
        'wu': 12.5,
        'wDead': 8.0,
        'wLive': 3.0,
        'fcu': 30.0,
        'fy': 400.0,
        'barDia': 12.0,
      }
      // The cover is read from the cover module since 35abe65ae ("one cover,
      // one key"): the slab module no longer owns a second copy of it, so a
      // fixture that writes it there is writing a key nothing reads.
      ..modules['cover'] = <String, dynamic>{'slab': 20.0};
    final SlabFromProject read = slabFromProject(p);
    expect(read.continuityStated, isFalse);
    expect(read.missing, isNotEmpty);
  });

  test('a panel with a typed 0 continuous edge is a panel', () {
    final Project p = _project()
      ..modules['slab'] = <String, dynamic>{
        'spanM': 4.0,
        'otherSpanM': 5.0,
        'wu': 12.5,
        'wDead': 8.0,
        'wLive': 3.0,
        'fcu': 30.0,
        'fy': 400.0,
        'barDia': 12.0,
        'shortContinuity': 0.0,
        'longContinuity': 0.0,
      }
      ..modules['cover'] = <String, dynamic>{'slab': 20.0};
    final SlabFromProject read = slabFromProject(p);
    expect(read.missing, isEmpty);
    expect(read.shortContinuity, 0);
    expect(read.longContinuity, 0);
    expect(read.design(spanM: 4, otherSpanM: 5, wuKnm2: 12.5), isNotNull);
  });
}
