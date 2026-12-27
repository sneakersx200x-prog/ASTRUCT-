@Tags(['golden'])
library;

// Every screen in the app frame, in Arabic, counted: how many of the texts it
// draws carry Latin letters, how many carry an internal code, and how many
// carry a word of English. The count is the evidence; the judgement is a
// reader's.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/loads_screen.dart';
import 'package:astruct/new_project_screen.dart';
import 'package:astruct/panel_screen.dart';
import 'package:astruct/panelled_screen.dart';
import 'package:astruct/pile_cap_screen.dart';
import 'package:astruct/plan_screen.dart';
import 'package:astruct/portal_frame_screen.dart';
import 'package:astruct/projects_screen.dart';
import 'package:astruct/punching_screen.dart';
import 'package:astruct/reports_screen.dart';
import 'package:astruct/ribbed_screen.dart';
import 'package:astruct/schedule_screen.dart';
import 'package:astruct/seismic_screen.dart';
import 'package:astruct/settings_screen.dart';
import 'package:astruct/slab_screen.dart';
import 'package:astruct/stairs_screen.dart';
import 'package:astruct/wind_screen.dart';
import 'package:astruct/assistant/assistant_screen.dart';
import 'package:astruct/error_log_screen.dart';
import 'package:astruct/ownership.dart';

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

// A unit or a symbol is not English: kN, mm2, MPa, phi, fcu.
final _unit = RegExp(r'^(kN|kN/m2|kN/m²|mm|mm2|mm²|m|cm|MPa|kgf|N|Hz|phi|fcu|fy)$');

void main() {
  setUpAll(_loadFonts);

  final screens = <String, Widget>{
    'loads': const LoadsScreen(),
    'new project': const NewProjectScreen(),
    'panelled': const PanelledScreen(),
    'pile cap': const PileCapScreen(),
    'plan': const PlanScreen(),
    'portal frame': const PortalFrameScreen(),
    'projects': const ProjectsScreen(),
    'punching': const PunchingScreen(),
    'reports': const ReportsScreen(),
    'ribbed': const RibbedScreen(),
    'schedule': const ScheduleScreen(),
    'seismic': const SeismicScreen(),
    'settings': const SettingsScreen(),
    'slab': const SlabScreen(),
    'stairs': const StairsScreen(),
    'wind': const WindScreen(),
    'assistant': const AssistantScreen(),
    'error log': const ErrorLogScreen(),
    'about': const AboutScreen(),
  };

  for (final e in screens.entries) {
    testWidgets('scan ${e.key}', (t) async {
      AppState.instance.project = null;
      AppState.instance.setLanguage('ar');
      t.view.physicalSize = const Size(360 * 2, 3000 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appFrame(e.value, language: 'ar'));
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();

      final texts = <String>[];
      for (final w in t.widgetList<Text>(find.byType(Text))) {
        final s = w.data ?? w.textSpan?.toPlainText();
        if (s != null && s.trim().isNotEmpty) texts.add(s);
      }
      final latin = [
        for (final s in texts)
          if (RegExp(r'[A-Za-z]{2,}').hasMatch(s)) s,
      ];
      final codes = [
        for (final s in latin)
          if (RegExp(r'(?<![A-Za-z])[A-Z][A-Z0-9]*(_[A-Z0-9]+)+').hasMatch(s) ||
              RegExp(r'(?<![A-Za-z])[a-z]{2,}[A-Z][A-Za-z]{2,}').hasMatch(s))
            s,
      ];
      final english = [
        for (final s in latin)
          if (RegExp(r'(?<![A-Za-z])[A-Za-z]{3,}(?![A-Za-z])')
              .allMatches(s)
              .any((m) {
                final w = m.group(0)!;
                return !_unit.hasMatch(w) && w != w.toUpperCase();
              }))
            s,
      ];
      // ignore: avoid_print
      print('SCREEN ${e.key}|texts=${texts.length}|latin=${latin.length}'
          '|codes=${codes.length}|english=${english.length}');
      final arabic = RegExp(r'[\u0600-\u06FF]');
      for (final s in english) {
        if (arabic.hasMatch(s)) continue;
        // ignore: avoid_print
        print('  MIX[${e.key}]: ${s.replaceAll('\n', ' ')}');
      }
      for (final s in codes.take(3)) {
        // ignore: avoid_print
        print('  CODE[${e.key}]: $s');
      }
    });
  }
}
