// The guide row is one clipped line, and that is on purpose: it is a door, not
// the guide. What has to hold is that the door opens - in every screen that
// carries one - and that the guide behind it carries the title the row clips.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/aggregate_screen.dart';
import 'package:astruct/combined_footing_screen.dart';
import 'package:astruct/design/usage_guide.dart';
import 'package:astruct/design/usage_guide_screen.dart';
import 'package:astruct/loads_screen.dart';
import 'package:astruct/portal_frame_screen.dart';

import 'app_frame.dart';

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
  final screens = <String, Widget>{
    'aggregate': const AggregateScreen(),
    'combined footing': const CombinedFootingScreen(),
    'loads': const LoadsScreen(),
    'portal frame': const PortalFrameScreen(),
  };
  for (final e in screens.entries) {
    testWidgets('${e.key}: the guide row opens its guide', (t) async {
      AppState.instance.project = null;
      AppState.instance.setLanguage('ar');
      t.view.physicalSize = const Size(360 * 2, 2400 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appFrame(e.value, language: 'ar'));
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();

      final rows = find.byType(UsageGuideRow);
      expect(rows, findsWidgets, reason: '${e.key} has no guide row');
      await t.ensureVisible(rows.first);
      await t.pumpAndSettle();
      await t.tap(rows.first);
      await t.pumpAndSettle();
      expect(find.byType(UsageGuideScreen), findsOneWidget);
      final titles = [
        for (final w in t.widgetList<Text>(find.byType(Text)))
          if ((w.data ?? '').isNotEmpty) w.data!,
      ];
      expect(titles.any((s) => s.contains('دليل')), isTrue,
          reason: 'the guide carries no title: $titles');
    });
  }
}
