// The frame card, on a page he can photograph.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/diagnostics/frame_log.dart';
import 'package:astruct/diagnostics/frame_summary_card.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import '../support/screen_png.dart';

Future<void> _fonts() async {
  for (final MapEntry<String, String> e in <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
  }.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_fonts);

  testWidgets('the card prints the first frame of every screen it timed',
      (WidgetTester tester) async {
    resetFrameLog();
    recordFirstFrame('plates', 186);
    recordFirstFrame('inputs', 240);
    recordFirstFrame('beams', 74);
    final GlobalKey shot = GlobalKey();
    await tester.pumpWidget(AppScope(
      state: AppState(webFonts: false),
      child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: shot,
        child: const Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: FrameSummaryCard()),
        ),
      ),
      ),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('FIRST screen=plates 186ms'), findsOneWidget);
    expect(find.textContaining('FIRST screen=inputs 240ms'), findsOneWidget);
    final File png = await savePng(tester, shot, 'frame_card');
    print('SHOT ${png.path}');
  });
}
