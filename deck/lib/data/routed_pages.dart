// The pages the shell opens, by nav id, in one place so the dashboard can count
// them instead of keeping a list of its own.
//
// A screen that is not in this map is a screen the shell does not open: the nav
// falls through to the placeholder. The dashboard's counter reads this map and
// [Nav], never a hand-written list beside them, because such a list can say a
// page is connected while the shell still shows the placeholder - which is what
// happened to the pile cap: the page existed, imported its engine, and its nav
// id was not in the nav at all.
//
// Adding a page is two lines here and one nav item, and the counter follows
// without being told.
import 'package:flutter/widgets.dart';

import '../screens/beam/beams_screen.dart';
import '../screens/column/columns_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/flat_slab_screen.dart';
import '../screens/foundation/footings_screen.dart';
import '../screens/inputs_screen.dart';
import '../screens/loads/loads_screen.dart';
import '../screens/pile_cap_screen.dart';
import '../screens/quantities/quantities_screen.dart';
import '../screens/plan_editor_screen.dart';
import '../screens/projects_screen.dart';
import '../screens/slab/slab_screen.dart';

const Map<String, Widget> kRoutedPages = <String, Widget>{
  'projects': ProjectsScreen(),
  'dashboard': DashboardScreen(),
  'inputs': InputsScreen(),
  'slabs': SlabScreen(),
  'flat_slab': FlatSlabScreen(),
  'footings': FootingsScreen(),
  'beams': BeamsScreen(),
  'columns': ColumnsScreen(),
  'pile_cap': PileCapScreen(),
  'plan': PlanEditorScreen(),
  'takeoff': QuantitiesScreen(),
  'loads': LoadsScreen(),
};
