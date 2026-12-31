// A row that says where a number is set has to take the reader there.
//
// The five summary rows above the grid editor each said "set when the project
// is made, and on the grid editor" and none of them was a door: the card they
// named is further down the same page, and a reader told where to go with no
// way to get there reads the row as one that cannot be set at all.
//
//   flutter test test/screens/project_data_rows_open_the_grid_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/project_data/grid_editor.dart';
import 'package:astruct/screens/project_data/project_data_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _app(Project project) {
  final AppState s = AppState(webFonts: false);
  s.openProject(project);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: const Scaffold(body: ProjectDataScreen()),
    ),
  );
}

void main() {
  for (final String key in <String>[
    'project-data-x-length',
    'project-data-y-length',
    'project-data-x-bays',
    'project-data-y-bays',
    'project-data-storeys',
  ]) {
    testWidgets('$key takes the reader to the grid editor', (WidgetTester t) async {
      // A phone-sized window: the grid editor is below the fold, which is the
      // state the row exists in.
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(_app(Project(name: 'rows')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      t.takeException();

      final ScrollableState scroll = t.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      final double before = scroll.position.pixels;
      expect(find.byType(GridEditor), findsOneWidget,
          reason: 'the card the row names is on the page');

      // A row below the fold cannot be tapped: the hit test lands outside the
      // viewport. Scroll it in first, the way a thumb would.
      await t.ensureVisible(find.byKey(ValueKey<String>(key)));
      await t.pump();
      final double afterScroll = scroll.position.pixels;
      await t.tap(find.byKey(ValueKey<String>(key)));
      await t.pumpAndSettle();
      final double after = scroll.position.pixels;

      // A row whose card is already on screen does not scroll, and that is the
      // right answer: what the row owes the reader is the card on the screen,
      // not a scroll event.
      expect(after, greaterThanOrEqualTo(afterScroll),
          reason: 'the tap does not scroll away from the card it names');
      // The card is now inside the viewport, not merely scrolled towards.
      final Rect grid = t.getRect(find.byType(GridEditor));
      expect(grid.top, lessThan(780),
          reason: 'the grid editor is on the screen after the tap');
      expect(grid.bottom, greaterThan(0),
          reason: 'the grid editor is on the screen after the tap');
    });
  }
}
