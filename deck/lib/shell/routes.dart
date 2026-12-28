import 'package:flutter/material.dart';

import '../screens/columns_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/flat_slab_screen.dart';
import '../screens/inputs_screen.dart';
import '../screens/pile_cap_screen.dart';
import '../screens/projects_screen.dart';
import '../screens/foundation/tie_beams_screen.dart';
import '../screens/slab/slab_screen.dart';
import '../splash/splash_screen.dart';

/// Which nav id opens which screen, in one place.
///
/// It was an if-chain inside the shell, and the dashboard counted its own list
/// beside it: the two disagreed, so the counter printed a number the app did not
/// match. A screen that is written and not routed is a screen nobody can open,
/// and a list that says "connected" beside it is a number about a file, not
/// about the app. [screenFor] is the only answer to "what does this id open",
/// and the counter and the shell both ask it.
Widget? screenFor(String navId) => switch (navId) {
  'dashboard' => const DashboardScreen(),
  'projects' => const ProjectsScreen(),
  'inputs' => const InputsScreen(),
  'slab' => const SlabScreen(),
  'flat_slab' => const FlatSlabScreen(),
  'pile_cap' => const PileCapScreen(),
  'tie_beams' => const TieBeamsScreen(),
  // Two ids for one screen: the old tree's list calls it 'column' and the
  // sidebar calls it 'columns'. Both open it, because a reader arriving from
  // either one is asking the same question.
  'column' || 'columns' => const ColumnsScreen(),
  // The cold-start gate is a screen like any other, and the counter lists it as
  // one: an id that opens it keeps the counter's answer true instead of
  // teaching the test an exception.
  'splash' => SplashScreen(onDone: () {}),
  _ => null,
};
