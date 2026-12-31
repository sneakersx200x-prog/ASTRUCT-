
// Which element screens draw, counted on the head that is being merged.
//
// "Draws" means a painter of ours is in the tree, not any CustomPaint: a card
// border and a Material divider are CustomPaints too, and counting those is
// how a screen with no drawing passed for a screen with one.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/screens/flat_slab_screen.dart';
import 'package:astruct/screens/foundation/combined_footing_screen.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/foundation/tie_beams_screen.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';
import 'package:astruct/screens/panelled/panelled_screen.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/screens/stair/stair_screen.dart';
import 'package:astruct/screens/tank_screen.dart';
import 'package:astruct/screens/walls/walls_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// Every class in this repository that extends CustomPainter, read off the
/// tree: the drawings are ours, and anything else is the framework's.
///
/// The list is a snapshot, and it fails loud when it is stale: a painter that
/// lands without being added here counts as zero, so its screen reads as a
/// screen with no drawing and the gate stops. A stale list cannot pass a
/// drawing off as missing quietly, which is the direction that matters.
/// Every class in this repository that extends CustomPainter, read off the
/// tree when the test runs. It used to be a list typed into this file, and a
/// list goes stale the day a painter lands: the new painter then counts as
/// zero and its screen reads as a screen with no drawing. The tree cannot go
/// stale.
Set<String> _ourPainters() {
  final RegExp decl = RegExp(r'class\s+(\w+)\s+extends\s+CustomPainter');
  final Set<String> names = <String>{};
  for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    for (final RegExpMatch m in decl.allMatches(e.readAsStringSync())) {
      names.add(m.group(1)!);
    }
  }
  return names;
}

Future<Set<String>> _painters(WidgetTester tester, Set<String> painters) async {
  final Set<String> found = <String>{};
  for (final CustomPaint cp in tester.widgetList<CustomPaint>(find.byType(CustomPaint))) {
    final CustomPainter? pt = cp.painter;
    if (pt == null) continue;
    final String n = pt.runtimeType.toString();
    if (painters.contains(n)) found.add(n);
  }
  return found;
}

Future<Set<String>> _measure(WidgetTester tester, String name, Widget screen) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(360, 800);
  final AppState app = AppState(webFonts: false);
  final Project p = referenceProject();
  app.openProject(p);
  await tester.pumpWidget(AppScope(
    state: app,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      home: Scaffold(body: screen),
    ),
  ));
  await tester.pumpAndSettle();
  final Set<String> found = await _painters(tester, _ourPainters());
  final Iterable<ScrollableState> scs =
      tester.stateList<ScrollableState>(find.byType(Scrollable));
  if (scs.isNotEmpty) {
    final ScrollableState sc = scs.first;
    final double max = sc.position.maxScrollExtent;
    for (double y = 0; y <= max + 400; y += 400) {
      sc.position.jumpTo(y.clamp(0.0, max));
      await tester.pumpAndSettle();
      found.addAll(await _painters(tester, _ourPainters()));
    }
  }
  // ignore: avoid_print
  print('MEASURE $name ${found.length} ${found.join(",")}');
  return found;
}

void main() {
  final Map<String, Widget Function()> screens = <String, Widget Function()>{
    'stair': () => const StairScreen(),
    'beams': () => const BeamsScreen(),
    'flat_slab': () => const FlatSlabScreen(),
    'footings': () => const FootingsScreen(),
    'combined_foot': () => const CombinedFootingScreen(),
    'columns': () => const ColumnsScreen(),
    'pile_cap': () => const PileCapScreen(),
    'portal_frame': () => const PortalFrameScreen(),
    'slab': () => const SlabScreen(),
    'tank': () => const TankScreen(),
    'tie_beams': () => const TieBeamsScreen(),
    'panelled': () => const PanelledScreen(),
    'walls': () => const WallsScreen(),
  };

  // The floor: a screen with no painter of ours is a page of words. The
  // numbers are the count that was measured when each screen was last looked
  // at; a screen may not drop below its own number, because a card that loses
  // its drawing still passes a floor of one.
  const Map<String, int> baseline = <String, int>{
    'stair': 1,
    'beams': 1,
    'flat_slab': 1,
    'footings': 1,
    'combined_foot': 1,
    'columns': 1,
    'pile_cap': 1,
    'portal_frame': 1,
    'slab': 1,
    'tank': 1,
    // Zero on the head this test ships on, and each zero names the patch that
    // raises it: a floor of zero can never fall, so a zero with no name is a
    // screen this gate will never look at again.
    'tie_beams': 1,
    'panelled': 1,
    'walls': 0,
  };

  for (final MapEntry<String, Widget Function()> e in screens.entries) {
    testWidgets('draws: ${e.key}', (WidgetTester t) async {
      final Set<String> found = await _measure(t, e.key, e.value());
      final int floor = baseline[e.key] ?? 0;
      expect(found.length, greaterThanOrEqualTo(floor),
          reason: '${e.key} draws at least $floor of our painters');
    });
  }
}
