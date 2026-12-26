// One writer for the footings' config.
//
// The chain, the seed and the footings screen all design on the project's own
// numbers: its two grades and the dead/live split its loads produce. The screen
// wrote them itself - setServiceRatio + setMaterials, a second copy of the same
// rule - and a copy is how the footings came to design on a ratio this project's
// loads did not produce. They all call `syncFootingsConfig` now.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/footings_project.dart';
import 'package:astruct/loads_engine.dart';

import 'app_frame.dart';

void main() {
  setUp(() {
    FootingsProject.resetShared();
    AppState.instance.project = null;
  });

  test('the config carries the project\'s grades and its own ratio', () {
    final p = AppState.instance.startProjectIfNone('config one writer');
    enterLoads();
    enterCover();
    p
      ..setValue('slab', 'fcu', 30.0)
      ..setValue('slab', 'fy', 400.0);

    // Reading the chain is the one place the config is written.
    AppState.instance.loadChain;
    final config = FootingsProject.shared.config;
    expect(config.fcu, 30.0);
    expect(config.fy, 400.0);

    // The ratio is this project's own loads, not a constant from a sheet.
    final loads = AppState.instance.loadsResult;
    expect(loads, isNotNull);
    final expected = serviceRatioOf(loads!)!;
    expect(config.serviceRatio, isNotNull);
    expect(config.serviceRatio!.ratio, closeTo(expected.ratio, 1e-9));
  });

  test('the haunch copy changes the thickness and nothing else', () {
    AppState.instance.startProjectIfNone('config one writer');
    FootingsProject.shared
      ..setAllowableBearing(250)
      ..setFoundingDepth(1.5);
    final base = FootingsProject.shared.config;
    final withHaunch = base.withMinThickness(300);
    expect(withHaunch.minThicknessMm, 300);
    expect(withHaunch.qAllow, base.qAllow);
    expect(withHaunch.foundingDepth, base.foundingDepth);
    expect(withHaunch.fcu, base.fcu);
    expect(withHaunch.fy, base.fy);
    expect(withHaunch.serviceRatio?.ratio, base.serviceRatio?.ratio);
  });
}
