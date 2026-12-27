@Tags(['golden'])
library;

// The combined footing sheet in Arabic at 360, top and lower half: the check
// that no English label survives on the page the reader actually sees.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/combined_footing_engine.dart';
import 'package:astruct/combined_footing_project.dart';
import 'package:astruct/combined_footing_screen.dart';

import 'app_frame.dart';

Future<void> _loadFonts() async {
  for (final e in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'NotoSansMath': 'assets/fonts/NotoSansMath-Regular.ttf',
    'MaterialIcons': ['test/fixtures/fonts/MaterialIcons-Regular.otf']
        .firstWhere((p) => File(p).existsSync(), orElse: () => ''),
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key);
    l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

Future<void> _shoot(WidgetTester t, String name, {double scroll = 0}) async {
  t.view.physicalSize = const Size(360, 2400);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(appFrame(const CombinedFootingScreen(), language: 'ar'));
  await t.pumpAndSettle();
  if (scroll != 0) {
    await t.drag(find.byType(ListView).first, Offset(0, -scroll));
    await t.pumpAndSettle();
  }
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    CombinedFootingProject.resetShared();
    AppState.instance.project = null;
    AppState.instance.startProjectIfNone('combined ar');
    CombinedFootingProject.shared.update(
      const CombinedFootingInput(qAllKnm2: 150, fcu: 40, fy: 500),
    );
  });

  testWidgets('combined footing in Arabic: the sheet', (t) async {
    await _shoot(t, 'cf_ar_sheet');
  });

  testWidgets('combined footing in Arabic: the lower half', (t) async {
    await _shoot(t, 'cf_ar_sheet_2', scroll: 1500);
  });
}
