// A picture of a screen is a picture of the app after it has started.
//
// Five times in one night a golden turned out to be a first launch: 45 white
// screens, 32 with the DEBUG ribbon, two start screens that never painted, two
// in the light theme, and the modules page counting 0 / 39 on a phone that
// shows 36 / 39. Each was fixed where it was found, and each came back in
// another file, because nothing said "a render boots the app first".
//
// So the rule is a file, not a habit: a test that records a picture calls
// `bootForRender()` before it pumps. The files below do not yet, and the list
// only shrinks - a new golden file that skips the boot fails by name. The
// paper exceptions are named apart, because a report is drawn light on purpose
// and its exception is a decision rather than a debt.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Golden files that still photograph a fresh install. One line each, deleted
/// as the file is fixed. Never added to.
const Set<String> _debt = {
  'aggregate_shots_test.dart',
  'arabic_digits_shot_test.dart',
  'bidi_compare_render_test.dart',
  'building_frame_golden_test.dart',
  'column_card_render_test.dart',
  'column_fire_golden_test.dart',
  'column_grade_render_test.dart',
  'combined_footing_wiring_render_test.dart',
  'cost_card_view_test.dart',
  'design_system_golden_test.dart',
  'eq_render_demo_test.dart',
  'exposure_review_line_test.dart',
  'footing_haunch_render_test.dart',
  'footing_sizing_table_test.dart',
  'footings_family_render_test.dart',
  'force_line_screen_test.dart',
  'geotech_sample_render_test.dart',
  'goldens_test.dart',
  'guide_render_test.dart',
  'hall_frame_golden_test.dart',
  'hall_frame_loaded_golden_test.dart',
  'inputs_screen_golden_test.dart',
  'layout_screen_golden_test.dart',
  'layout_transfer_test.dart',
  'levels_load_chain_render_test.dart',
  'materials_cards_shot_test.dart',
  'model_3d_camera_test.dart',
  'pi_extension_render_test.dart',
  'pile_cap_wiring_render_test.dart',
  'plan_column_in_project_proof_test.dart',
  'plan_drawn_3d_shot_test.dart',
  'plan_editor_golden_test.dart',
  'plan_editor_hand_plan_test.dart',
  'plan_editor_proof_test.dart',
  'project_data_screen_test.dart',
  'refusal_page_render_test.dart',
  'ribbed_screen_test.dart',
  'set_button_render_test.dart',
  'shot_combined_footing_test.dart',
  'shot_drawings_test.dart',
  'shot_painters_test.dart',
  'shot_pile_cap_section_test.dart',
  'shot_pile_cap_test.dart',
  'shot_single_footing_test.dart',
  'shot_slab_plan_test.dart',
  'shot_stair_test.dart',
  'shot_wall_test.dart',
  'shots_project_values_test.dart',
  'site_grid_on_buildable_test.dart',
  'site_plan_setback_test.dart',
  'site_plan_shot_test.dart',
  'stairs_screen_render_test.dart',
  'start_screen_render_test.dart',
  'tie_render_test.dart',
  'tools_shots_test.dart',
  'truss_free_golden_test.dart',
  'walls_detail_render_test.dart',
  'wind_ar_shots_test.dart',
  'zz_add_project_render_test.dart',
  'zz_all_screens_shot_test.dart',
  'zz_analysis_render_test.dart',
  'zz_arabic_render_test.dart',
  'zz_bar_schedule_render_test.dart',
  'zz_beam_ductility_shots_test.dart',
  'zz_beam_grade_shot_test.dart',
  'zz_beam_themes_test.dart',
  'zz_bidi_marks_shot_test.dart',
  'zz_brand_render_test.dart',
  'zz_c4_shot_test.dart',
  'zz_card_themes_test.dart',
  'zz_chain_screen_render_test.dart',
  'zz_clear_spacing_visual_test.dart',
  'zz_column_shape_test.dart',
  'zz_columns_ar_test.dart',
  'zz_combined_values_shots_test.dart',
  'zz_cycle_render_test.dart',
  'zz_dashboard_ar_shot_test.dart',
  'zz_deflection_render_test.dart',
  'zz_diag_home_test.dart',
  'zz_drawer_everywhere_test.dart',
  'zz_drawer_shot_test.dart',
  'zz_engine_loop_test.dart',
  'zz_fifth_column_test.dart',
  'zz_geo_fix_shot_test.dart',
  'zz_geo_founding_shot_test.dart',
  'zz_geotech_render_test.dart',
  'zz_golden_theme_guard_test.dart',
  'zz_guide_shot_test.dart',
  'zz_header_chip_height_probe_test.dart',
  'zz_home_shot_test.dart',
  'zz_home_themes_test.dart',
  'zz_ld_grade_shot_test.dart',
  'zz_levels_beam_shot_test.dart',
  'zz_levels_pilecap_shot_test.dart',
  'zz_levels_section_shot_test.dart',
  'zz_levels_shot_test.dart',
  'zz_levels_slab_shot_test.dart',
  'zz_levels_wall_shot_test.dart',
  'zz_mcard_theme_test.dart',
  'zz_panel_themes_test.dart',
  'zz_pick_row_shot_test.dart',
  'zz_pilecap_grade_shots_test.dart',
  'zz_plan_3d_camera_test.dart',
  'zz_plan_axes_test.dart',
  'zz_plan_edit_test.dart',
  'zz_plan_editor_interaction_test.dart',
  'zz_plan_editor_level_test.dart',
  'zz_plan_joints_test.dart',
  'zz_plan_multiselect_test.dart',
  'zz_plan_shot_test.dart',
  'zz_plan_themes_test.dart',
  'zz_portal_grade_shot_test.dart',
  'zz_punch_grade_shots_test.dart',
  'zz_punch_render_test.dart',
  'zz_refusal_shots_test.dart',
  'zz_release_render_test.dart',
  'zz_render_walls_guide_test.dart',
  'zz_saw_tooth_shot_test.dart',
  'zz_schedule_ld_render_test.dart',
  'zz_sheet_header_shot_test.dart',
  'zz_slab_render_test.dart',
  'zz_steel_golden_test.dart',
  'zz_theme_pairs_test.dart',
  'zz_tools_shot_test.dart',
  'zz_update_shots_test.dart',
  'zz_usage_guide_shot_test.dart',
  'zz_wall_editor_render_test.dart',
  'zz_wall_guide_shot_test.dart',
  'zzz_model3d_theme_test.dart',
  'zzz_theme_sweep_test.dart',
  'zzz_theme_toggle_test.dart'
};

/// Golden files that draw paper. The report is printed, not looked at, and a
/// light ground is the correct picture of it.
const Set<String> _paper = {
  'report_page_test.dart',
  'zz_reports_render_test.dart'
};

void main() {
  test('every golden file boots the app before it photographs it', () {
    final files = Directory('test')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => n.endsWith('_test.dart'))
        .toList()
      ..sort();

    final offenders = <String>[];
    for (final name in files) {
      final source = File('test/$name').readAsStringSync();
      if (!source.contains('matchesGoldenFile')) continue;
      if (source.contains('bootForRender')) continue;
      if (_debt.contains(name) || _paper.contains(name)) continue;
      offenders.add(name);
    }

    expect(
      offenders,
      isEmpty,
      reason: 'these files record a picture without booting the app first, so '
          'the picture is of a fresh install: ${offenders.join(', ')}. Call '
          'bootForRender() before the first pump, or add the file to _paper if '
          'it draws paper.',
    );
  });

  test('the debt list only shrinks, and its members still owe the call', () {
    final stale = <String>[];
    for (final name in _debt) {
      final file = File('test/$name');
      if (!file.existsSync()) {
        stale.add('$name (deleted - take it off the list)');
        continue;
      }
      if (file.readAsStringSync().contains('bootForRender')) {
        stale.add('$name (calls it now - take it off the list)');
      }
    }
    expect(stale, isEmpty, reason: stale.join(', '));
  });

  test('paper and debt do not overlap, and neither is empty by accident', () {
    final both = _debt.intersection(_paper);
    expect(both, isEmpty, reason: 'a file cannot be both: $both');
    expect(
      _paper.length,
      lessThan(10),
      reason: 'the paper list is for the report, not for every screen that '
          'happens to be light',
    );
  });
}
