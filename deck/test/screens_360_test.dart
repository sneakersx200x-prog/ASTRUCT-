// Every screen, at 360x780, in both languages, in one test.
//
// A row whose content is wider than the phone is a class of defect that hit the
// old frame screen at 411 against 360. Nineteen copies of this test would rot;
// one loop over the list does not. A new screen is added to kScreens, not to a
// new test file.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/screens/dashboard_screen.dart' show kScreens, ScreenEntry;
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

List<String> _ids() {
  final Set<String> ids = <String>{};
  for (final NavGroup g in Nav.groups) {
    for (final NavItem i in g.items) {
      ids.add(i.id);
    }
  }
  ids.addAll(kScreens.map((ScreenEntry e) => e.id));
  return ids.toList()..sort();
}

void main() {
  for (final bool arabic in <bool>[false, true]) {
    for (final String id in _ids()) {
      testWidgets('$id at 360x780 (${arabic ? 'ar' : 'en'})', (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final AppState state = AppState(webFonts: false, isAr: arabic)..navId = id;
        addTearDown(state.dispose);
        await tester.pumpWidget(AppScope(
          state: state,
          child: MaterialApp(
            theme: AppTheme.build(Brightness.dark, isAr: arabic, webFonts: false),
            debugShowCheckedModeBanner: false,
            home: const AppShell(),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: id);
      });
    }
  }
}
