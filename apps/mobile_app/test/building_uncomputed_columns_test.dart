import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/building_screen.dart';

import 'app_frame.dart';

/// A building whose columns were not computed is not a building that passed.
///
/// The picture carried one state: a failure dot. A column with no utilisation -
/// because the engine refused it, or because it carries no load - drew no dot,
/// and no dot read as a column that passed. The footer now names them.
void main() {
  setUp(() {
    final p = AppState.instance.startProjectIfNone('building verdict');
    p.setValue('slab', 'fcu', 30.0);
    p.setValue('slab', 'fy', 400.0);
  });
  tearDown(() => AppState.instance.project = null);

  testWidgets('columns with no utilisation are named, not passed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      appFrame(const BuildingScreen(), brightness: Brightness.light),
    );
    await tester.pumpAndSettle();

    // A project with no loads has no column design, so every column is named.
    final line = find.textContaining('columns are not computed');
    expect(line, findsOneWidget);
    expect(
      tester.widget<Text>(line).data,
      contains('no load or no analysis'),
      reason: 'the sentence says why, not only that',
    );
  });
}
