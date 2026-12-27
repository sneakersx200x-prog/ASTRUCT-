@Tags(['golden'])
library;

// A stock-take of the app's look, not a fix: for every screen, whether it draws
// the app's own header, whether any text it draws is cut with an ellipsis, and
// whether any text it draws is empty.

import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/aggregate_screen.dart';
import 'package:astruct/analysis_screen.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/assistant/assistant_screen.dart';
import 'package:astruct/bar_schedules_screen.dart';
import 'package:astruct/beams_screen.dart';
import 'package:astruct/building_screen.dart';
import 'package:astruct/cad_screen.dart';
import 'package:astruct/charts_screen.dart';
import 'package:astruct/climate_screen.dart';
import 'package:astruct/column_screen.dart';
import 'package:astruct/combined_footing_screen.dart';
import 'package:astruct/error_log_screen.dart';
import 'package:astruct/footing_screen.dart';
import 'package:astruct/frame_actions_screen.dart';
import 'package:astruct/frame_loads_screen.dart';
import 'package:astruct/geotech_screen.dart';
import 'package:astruct/inputs_screen.dart';
import 'package:astruct/layout_screen.dart';
import 'package:astruct/levels_screen.dart';
import 'package:astruct/load_chain_screen.dart';
import 'package:astruct/loads_screen.dart';
import 'package:astruct/new_project_screen.dart';
import 'package:astruct/ownership.dart';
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
    testWidgets('look ${e.key}', (t) async {
      AppState.instance.project = null;
      AppState.instance.setLanguage('ar');
      t.view.physicalSize = const Size(360 * 2, 2600 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appFrame(e.value, language: 'ar'));
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();

      final texts = <String>[];
      var ellipsis = 0;
      var empties = 0;
      for (final w in t.widgetList<Text>(find.byType(Text))) {
        final s = w.data ?? w.textSpan?.toPlainText();
        if (s == null) continue;
        texts.add(s);
        if (w.overflow == TextOverflow.ellipsis) ellipsis++;
        if (s.trim().isEmpty) {
          empties++;
          final chain = <String>[];
          t.element(find.byWidget(w)).visitAncestorElements((e) {
            chain.add(e.widget.runtimeType.toString());
            return chain.length < 4;
          });
          // ignore: avoid_print
          print('  EMPTY[${e.key}]: ${chain.join(' < ')}');
        }
      }
      final cut = [
        for (final s in texts)
          if (s.trim().endsWith('\u2026')) s,
      ];
      final header = texts.any(
        (s) => s.contains('ECP 20') || s.contains('ASTRUCT'),
      );
      var clipped = 0;
      final clippedText = <String>[];
      for (final rp in t.renderObjectList<RenderParagraph>(
        find.byType(RichText),
      )) {
        if (!rp.didExceedMaxLines) continue;
        clipped++;
        clippedText.add(rp.text.toPlainText());
      }
      // ignore: avoid_print
      print('LOOK ${e.key}|header=${header ? 'yes' : 'NO'}|ellipsis=$ellipsis'
          '|clipped=$clipped|cut=${cut.length}|empty=$empties');
      for (final s in clippedText.take(6)) {
        // ignore: avoid_print
        print('  CLIPPED[${e.key}]: ${s.replaceAll('\n', ' ')}');
      }
      for (final s in cut.take(3)) {
        // ignore: avoid_print
        print('  CUT[${e.key}]: ${s.replaceAll('\n', ' ')}');
      }
    });
  }
}
