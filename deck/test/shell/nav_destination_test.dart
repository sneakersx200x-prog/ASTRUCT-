// Every item in the nav opens a page, not the placeholder.
//
// The nav listed 35 ids and the routed map answered for all of them, but a
// list and a map can disagree by one character - 'slab' against 'slabs' - and
// the disagreement is silent: `AppShell` falls back to `PlaceholderScreen`, so
// the row presses and finds an empty page. A button that presses and does
// nothing is worse than one that is not there, because it promises.
//
// So this walks the nav and asks each row where it lands, the way the row does:
// `setNav(id)`, the same call the tile's `onTap` makes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/screens/placeholder_screen.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('every nav item opens a page, none lands on the placeholder',
      (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final AppState app = AppState(isAr: true, webFonts: false);
    addTearDown(app.dispose);
    app.openProject(referenceProject(name: 'reference'));
    await tester.pumpWidget(
      AppScope(
        state: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const AppShell(),
        ),
      ),
    );
    // A page here can animate without settling (a progress ring), so the frame
    // is pumped by hand instead of waiting for quiet.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final List<String> blank = <String>[];
    final List<String> noBack = <String>[];
    for (final NavItem it in Nav.all) {
      app.setNav(it.id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      if (find.byType(PlaceholderScreen).evaluate().isNotEmpty) {
        blank.add(it.id);
      }
      // A page reached from the nav has a page behind it, so the top bar draws
      // its back arrow. Project data was the one page without: the app jumped
      // to it on open by setting `navId` and leaving the trail empty, and a
      // page with no way out reads as a hang.
      if (!app.canGoBack) noBack.add(it.id);
    }

    expect(
      noBack,
      isEmpty,
      reason: 'these nav items open a page with no page behind it, so the top '
          'bar draws no back arrow:\n${noBack.join('\n')}',
    );

    expect(
      blank,
      isEmpty,
      reason: 'these nav items open the placeholder: the row presses and finds '
          'an empty page. The id in nav_items.dart and the case in routes.dart '
          'do not agree:\n${blank.join('\n')}',
    );
  });

  test('the page the app opens on has a page behind it', () {
    // Opening a project whose materials are not read jumps to Project data.
    // The jump used to set `navId` and leave the trail empty, so the reader
    // arrived on the one page in the app with no back arrow. The jump follows
    // the page now, and this is the path the app actually takes on open:
    // `openProject`, not `setNav` - a guard that only walks `setNav` pushes the
    // trail itself and cannot see this.
    final AppState app = AppState(webFonts: false);
    addTearDown(app.dispose);
    app.openProject(Project(name: 'فاضي'));
    expect(app.navId, 'project',
        reason: 'a project with no materials opens on Project data');
    expect(app.canGoBack, isTrue,
        reason: 'and the page it opened from is behind it');
    expect(app.previousNav, isNotNull);
  });
}
