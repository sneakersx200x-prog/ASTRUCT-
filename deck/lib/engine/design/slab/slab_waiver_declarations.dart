// The two declarations cl 4-3-2's deflection waiver rests on, as the project
// answers them.
//
// The clause grants the exemption from the deflection calculation only where
// the finishes tolerate the deflection and the use is ordinary. Both used to
// default to true inside the waiver function, so a slab read EXEMPT on two
// assumptions nobody had made. They are project keys now, and absent is
// "nobody said" - not yes.

import '../../input/project/project.dart';

/// `slab.waiverOrdinaryUse` and `slab.waiverFinishesTolerate`, each true or
/// false, and null when the project has not answered.
({bool? ordinaryUse, bool? finishesTolerate}) slabWaiverDeclarationsOf(
  Project? project,
) {
  bool? read(String key) {
    final Object? v = project?.modules['slab']?[key];
    if (v is bool) return v;
    return null;
  }

  return (
    ordinaryUse: read('waiverOrdinaryUse'),
    finishesTolerate: read('waiverFinishesTolerate'),
  );
}
