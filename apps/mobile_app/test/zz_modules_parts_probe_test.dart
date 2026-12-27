// The modules page in two frames: the top, and the part a thumb reaches by
// scrolling. The 360 x 900 shot stops at the first group, so the three modules
// that are not built are never in a picture and a reader cannot check the
// counter against the cards.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_theme.dart';
import 'package:astruct/design/modules_page.dart';
import 'package:material_ui/material_ui.dart';

import 'app_frame.dart';
import 'boot_for_render.dart';

void main() {
  Future<void> pump(WidgetTester t) async {
    await bootForRender();
    t.view.physicalSize = const Size(360, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.dark),
        themeMode: ThemeMode.dark,
        builder: appSheetScope,
        home: const ModulesPage(),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
  }

  testWidgets('the modules page, top', (t) async {
    await pump(t);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/zz_modules_top.png'),
    );
  });

  testWidgets('the modules page, scrolled to the last groups', (t) async {
    await pump(t);
    // Two drags: the page is a list, and one drag of 600 does not always move
    // 600 - the last frame in the stitching moved 143 and the list stopped.
    for (var i = 0; i < 3; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await t.pump();
      await t.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/zz_modules_bottom.png'),
    );
  });
}
