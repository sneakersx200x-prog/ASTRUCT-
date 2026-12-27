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
import 'package:astruct/aggregate_screen.dart';
import 'package:astruct/analysis_screen.dart';
import 'package:astruct/bar_schedules_screen.dart';
import 'package:astruct/beams_screen.dart';
import 'package:astruct/building_screen.dart';
import 'package:astruct/cad_screen.dart';
import 'package:astruct/charts_screen.dart';
import 'package:astruct/climate_screen.dart';
import 'package:astruct/column_screen.dart';
import 'package:astruct/combined_footing_screen.dart';
import 'package:astruct/footing_screen.dart';
import 'package:astruct/frame_actions_screen.dart';
import 'package:astruct/frame_loads_screen.dart';
import 'package:astruct/geotech_screen.dart';
import 'package:astruct/inputs_screen.dart';
import 'package:astruct/layout_screen.dart';
import 'package:astruct/levels_screen.dart';
import 'package:astruct/load_chain_screen.dart';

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
    'aggregate': const AggregateScreen(),
    'analysis': const AnalysisScreen(),
    'bar schedules': const BarSchedulesScreen(),
    'beams': const BeamsScreen(),
    'building': const BuildingScreen(),
    'cad': const CadScreen(),
    'charts': const ChartsScreen(),
    'climate': const ClimateScreen(),
    'column': const ColumnScreen(),
    'combined footing': const CombinedFootingScreen(),
    'footing': const FootingScreen(),
    'frame actions': const FrameActionsScreen(),
    'frame loads': const FrameLoadsScreen(),
    'geotech': const GeotechScreen(),
    'inputs': const InputsScreen(),
    'layout': const LayoutScreen(),
    'levels': const LevelsScreen(),
    'load chain': const LoadChainScreen(),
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
      for (final s in texts) {
        // ignore: avoid_print
        print('ALL[${e.key}]: $s');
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
      final mixed = [
        for (final s in english)
          if (arabic.hasMatch(s)) s,
      ];
      for (final s in english.where((s) => !arabic.hasMatch(s))) {
        // ignore: avoid_print
        print('  ENG[${e.key}]: ${s.replaceAll('\n', ' ')}');
      }
      for (final s in mixed) {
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
