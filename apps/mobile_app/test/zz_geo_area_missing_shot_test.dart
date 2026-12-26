@Tags(['golden'])
library;

// The required-area row with no load entered.
//
// The row used to disappear when the load or the design pressure was missing,
// which reads as a check with nothing to say. A vanished row and a passing row
// look the same to a man reading the sheet: both are absent. It says what it is
// waiting for now, and the shot is the proof it is on the page at 360.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/geotech_screen.dart';

Future<void> _loadFonts() async {
  for (final e in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key);
    l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  Future<void> open(WidgetTester t, {required String state}) async {
    AppState.instance.project = null;
    final p = AppState.instance.startProjectIfNone('area shot');
    p.setValue('slab', 'fcu', 35.0);
    p.setValue('slab', 'fy', 460.0);
    AppState.instance.touch('geotech', 'state', state);
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: GeotechScreen(),
      ),
    );
    await t.pumpAndSettle();
  }

  const soil =
      '"holes":[{"id":"BH-1","x":0,"y":0,"gwt":4,"groundLevel":12,'
      '"layers":[{"from":0,"to":6,"kind":4,"cu":80,"gamma":18},'
      '{"from":6,"to":15,"kind":1,"spt":20,"phi":32,"gamma":19}]}]';

  testWidgets('no load: the required area says it is not computed', (t) async {
    await open(t, state: '{$soil,"founding":8,"qAll":150,"load":0}');
    final row = find.textContaining('Required area');
    await t.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(row, findsOneWidget);
    final text = (t.widget<Text>(row)).data!;
    expect(text.contains('not computed'), isTrue, reason: text);
    expect(text.contains('the service load is not entered'), isTrue,
        reason: text);
    // And it prints no area at all, because there is none to print.
    expect(RegExp(r'\d').hasMatch(text), isFalse, reason: text);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/geo_area_not_computed_360.png'),
    );
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('a saved project with no load key reads the same as a zero', (
    t,
  ) async {
    // The 28 retrieval sites on this screen read a missing key as 0
    // (`decoded?.load ?? 0`). This is the proof that the two states are one
    // state on the page: a project that never had the key and a project that
    // holds a zero both say the area is not computed, and neither prints a
    // number.
    await open(t, state: '{$soil,"founding":8,"qAll":150}');
    final row = find.textContaining('Required area');
    await t.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(row, findsOneWidget);
    final text = (t.widget<Text>(row)).data!;
    expect(text.contains('not computed'), isTrue, reason: text);
    expect(RegExp(r'\d').hasMatch(text), isFalse, reason: text);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('a load and a footprint: the row prints the area', (t) async {
    await open(
      t,
      state: '{$soil,"founding":8,"qAll":150,"load":900,"plan":400}',
    );
    final row = find.textContaining('Required area');
    await t.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(row, findsOneWidget);
    final text = (t.widget<Text>(row)).data!;
    expect(text.contains('not computed'), isFalse, reason: text);
    expect(text.contains('6'), isTrue, reason: text); // 900 / 150 = 6 m2
    await t.pump(const Duration(seconds: 1));
  });
}
