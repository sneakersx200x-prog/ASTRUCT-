import 'package:flutter/material.dart';

import '../screens/beams/beams_screen.dart';
import '../screens/column/columns_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/modules_screen.dart';
import '../screens/flat_slab_screen.dart';
import '../screens/foundation/footings_screen.dart';
import '../screens/frame/portal_frame_screen.dart';
import '../screens/influence/influence_screen.dart';
import '../screens/inputs_screen.dart';
import '../screens/loads/loads_screen.dart';
import '../screens/mix/mix_screen.dart';
import '../screens/model_3d_screen.dart';
import '../screens/panelled/panelled_screen.dart';
import '../screens/pile_cap_screen.dart';
import '../screens/plan_editor_screen.dart';
import '../screens/plates/plate_sheets_screen.dart';
import '../screens/project_data/project_data_screen.dart';
import '../screens/results/quantities_screen.dart';
import '../screens/results/verification_screen.dart';
import '../screens/projects_screen.dart';
import '../assistant/assistant_screen.dart';
import '../screens/reports/reports_screen.dart';
import '../screens/seismic/seismic_screen.dart';
import '../screens/site/site_screen.dart';
import '../screens/stair/stair_screen.dart';
import '../screens/walls/walls_screen.dart';
import '../screens/foundation/tie_beams_screen.dart';
import '../screens/foundation/combined_footing_screen.dart';
import '../screens/geotech/geotech_screen.dart';
import '../screens/slab/slab_screen.dart';
import '../screens/tables/tables_screen.dart';
import '../screens/tools/tools_screen.dart';
import '../screens/tank_screen.dart';
import '../screens/walls_clause_guide_screen.dart';
import '../screens/wind/wind_screen.dart';
import '../splash/splash_screen.dart';

/// Which nav id opens which screen, in one place.
///
/// It was an if-chain inside the shell, and the dashboard counted its own list
/// beside it: the two disagreed, so the counter printed a number the app did not
/// match. A screen that is written and not routed is a screen nobody can open,
/// and a list that says "connected" beside it is a number about a file, not
/// about the app. [screenFor] is the only answer to "what does this id open",
/// and the counter and the shell both ask it.
///
/// Whether this id opens a screen. The one question the nav asks before it
/// offers a row, and the one the counter counts: a row that opens nothing is a
/// row the reader taps and finds an empty page behind, which reads as a broken
/// app and not as a build that is missing that screen.
bool navIdRouted(String navId) => screenFor(navId) != null;

Widget? screenFor(String navId) => switch (navId) {
  'dashboard' => const DashboardScreen(),
  'settings' => const SettingsScreen(),
  // The assistant: one question over the app's own check rows.
  'assistant' => const AssistantScreen(),
  // The modules page: the phone's way to every row the sidebar carries. A tab
  // that opens it needs this line, and without it the tab opened the
  // placeholder - a page that lists every screen, unreachable itself.
  'modules' => const ModulesScreen(),
  // The project's shared numbers: the page the branch added, opened by the
  // 'project' row the nav now carries.
  'project' => const ProjectDataScreen(),
  // The beams page: written and routed, so the 'beams' row opens a page
  // instead of the placeholder it used to open.
  'beams' => const BeamsScreen(),
  // The internal forces and the influence lines: two engines and a painter that
  // were written and reachable from their own tests only. The row that opens
  // them is in the nav beside the beams.
  'influence' => const InfluenceScreen(),
  'projects' => const ProjectsScreen(),
  // Creating a project is the Projects page's own action, and the dashboard's
  // old-tree row for it said "not in this build" while the page two rows above
  // it was connected. A row that contradicts its neighbour is worse than no row:
  // the feature is here, and the id that names it opens it.
  'new_project' => const ProjectsScreen(),
  'inputs' => const InputsScreen(),
  // The results board: the six quantity cards, the families, the concrete
  // member by member and the plan. The row used to open the placeholder, which
  // is the defect this map exists to stop: a nav row that opens nothing.
  'boq' => const QuantitiesScreen(),
  // The verification tab: every check the designs made, failures first. The
  // rows were collected and printed nowhere - a slab over its clause said so to
  // no one - and this is the page that shows them.
  'checks' => const VerificationScreen(),
  // The plate sheets: the open project's beams drawn as a plate set, with
  // its own row beside the results board. It was written and left in the
  // tree with nothing importing it; the guard on this branch is what said
  // so, and a row is the fix.
  'plates' => const PlateSheetsScreen(),
  // The areal load chain: the numbers every element below it designs on.
  'loads' => const LoadsScreen(),
  // The site layout opens the plan canvas: the page that already draws the
  // plot, the grid and the walls. The row used to open a page of its own that
  // printed numbers and drew nothing, while the canvas sat one id away - two
  // pages for one subject, and the one the sidebar named was the empty one.
  'layout' => const PlanEditorScreen(),
  // The concrete mix: the fifteen numbers the project holds and the cubic metre
  // they make. Nothing in this build wrote that block, so the row opened a page
  // with no mix and no way to enter one.
  'mix' => const MixScreen(),
  // Two ids for the panel table: the sidebar says 'slab' and the routed map
  // says 'slabs'. One screen, both ids, because a reader arriving from either
  // is asking the same question.
  // The project's document: the members the set carries, the ones it does
  // not and why, and the button that makes the file. The 'reports' row opened
  // the placeholder until now - a row that presses and finds an empty page.
  'reports' => const ReportsScreen(),
  // The code's own tables and clauses, read from the registers the readings
  // were written into. Nothing is computed here: the page prints which page
  // was opened, at what resolution, and what the register recorded.
  'tables' => const TablesScreen(),
  'slab' || 'slabs' => const SlabScreen(),
  // The soil report: the boreholes, their layers, the water and the test piles
  // the engine has always been able to read and no screen could write. A page
  // written without a row here is a page nobody opens, and this is the map the
  // nav and the counter both ask.
  'geotech' => const GeotechScreen(),
  'footings' => const FootingsScreen(),
  'plan' => const PlanEditorScreen(),
  'model3d' => const Model3DScreen(),
  'flat_slab' => const FlatSlabScreen(),
  'pile_cap' => const PileCapScreen(),
  // The water section's card: the engine worked it and nothing showed it.
  'tank' => const TankScreen(),
  // The stair's page: the bay it stands in and what that bay holds.
  'stair' => const StairScreen(),
  'tie_beams' => const TieBeamsScreen(),
  // One pad under two columns: the engine was complete and no page opened it.
  'combined_footing' => const CombinedFootingScreen(),
  // Two ids for one screen: the old tree's list calls it 'column' and the
  // sidebar calls it 'columns'. Both open it, because a reader arriving from
  // either one is asking the same question.
  'column' || 'columns' => const ColumnsScreen(),
  // The guide the wall design stands on: the page nobody could open.
  'walls_guide' => const WallsClauseGuideScreen(),
  // The wall's page: the model's walls, designed, checked and detailed.
  'walls' => const WallsScreen(),
  // The seismic module and the portal frame: an engine nobody could open was
  // the defect this map exists to prevent, and a screen written without a row
  // here is the same defect one step later.
  'seismic' => const SeismicScreen(),
  // The wind chapter: the engine has computed it since it was written and no
  // page asked it. A screen written and not routed is a screen nobody opens,
  // and this is the map that answers "what does this id open".
  // The site: the one place the wind and the seismic chapters both read.
  'site' => const SiteScreen(),
  'panelled' => const PanelledScreen(),
  'wind' => const WindScreen(),
  'portal_frame' => const PortalFrameScreen(),
  // The cold-start gate is a screen like any other, and the counter lists it as
  // one: an id that opens it keeps the counter's answer true instead of
  // teaching the test an exception.
  // The tools tab: the stiffness kernel on a page. Written and routed in the
  // same change, because a screen with no id is a screen nobody opens and a
  // counter that lists it would be counting a page the shell cannot reach.
  'tools' => const ToolsScreen(),
  'splash' => SplashScreen(onDone: () {}),
  _ => null,
};
