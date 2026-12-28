// Every screen, at 360x780 and at 1080x2400, in both languages, in one test.
//
// A row whose content is wider than the phone is a class of defect that hit the
// old frame screen at 411 against 360. Nineteen copies of this test would rot;
// one loop over the list does not. A new screen is added to the nav, and this
// loop picks it up without a new test file.
//
// The tall viewport is the other half: a screen whose content is taller than the
// viewport and that does not scroll throws a RenderFlex overflow here, named by
// its nav id and size, instead of being discovered on a phone with the rows
// below the edge unreachable.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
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
  return ids.toList()..sort();
}

void main() {
  for (final Size size in <Size>[const Size(360, 780), const Size(1080, 2400)]) {
  for (final bool arabic in <bool>[false, true]) {
    for (final String id in _ids()) {
      testWidgets('$id at ${size.width.toInt()}x${size.height.toInt()} (${arabic ? 'ar' : 'en'})',
          (WidgetTester tester) async {
        tester.view.physicalSize = size;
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
        expect(tester.takeException(), isNull, reason: '$id at ${size.width.toInt()}x${size.height.toInt()}');
      });
    }
  }
  }
}
