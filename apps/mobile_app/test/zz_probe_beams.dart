import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/beams_screen.dart';

import 'app_frame.dart';
import 'full_project_fixture.dart';

void main() {
  setUp(installFullProject);
  tearDown(clearFullProject);
  testWidgets('probe beams', (t) async {
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: BeamsScreen()));
    await t.pumpAndSettle();
    final tips = t
        .widgetList<Tooltip>(find.byType(Tooltip))
        .map((x) => x.message)
        .toList();
    print('TOOLTIPS: $tips');
    final texts = t
        .widgetList<Text>(find.byType(Text))
        .map((x) => x.data)
        .whereType<String>()
        .take(20)
        .toList();
    print('TEXTS: $texts');
  });
}
