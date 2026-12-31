// The project's identity: what it holds, without its name or its timestamps.
//
// Two files that differ only in the name he typed and in when they were written
// are one project, and the store marks them as duplicates rather than deleting
// one: the copy that looks older may be the one he went on editing.
//
// The designs are left out of the fingerprint. A design is computed from the
// engineer's inputs, so it is not part of what the project is: two files of one
// building computed by two engines are one project with a different number in
// it, and a fingerprint that moved when a design was recomputed would have
// every copy, every sync and every duplicate check report a difference that
// does not exist.
//
// It is a pure function of the project and lives in its own file for that
// reason: the store that uses it needs the file system, and an identity that
// can only be computed on a device is an identity no test can hold.
import 'dart:convert';

import 'project.dart';

/// The key each module stores its derived designs under.
///
/// A design is computed from the engineer's inputs, so it is not part of the
/// project's identity and is left out of the fingerprint below. The walls
/// family is the one exception in the app's own file layout: the walls screen
/// keeps the engineer's wall inputs at `walls/design/<id>`, so the engine's
/// answer is stored beside it at `designResult` rather than on top of it.
///
/// The rule used to be read from the design store in `engine/results`, which was
/// removed on 31 December 2026: nothing in the app built it, wrote a design
/// through it or read one back, so the only thing it still did was answer this
/// question. If a design cache is ever wanted, the pattern to copy is
/// `FrameJointsResult` in `engine/design/frame/frame_joints_result.dart` - a
/// fingerprint stamp, a read that returns null when the stamp has moved, and a
/// `hasStaleResult()` for the row that has to say so. A cache is not a thing to
/// add without a reader.
const Map<String, String> kDerivedDesignKey = <String, String>{
  'slab': 'design',
  'columns': 'design',
  'beams': 'design',
  'footings': 'design',
  'pileCap': 'design',
  'stair': 'design',
  'tieBeam': 'design',
  'walls': 'designResult',
};

/// The key a family's input snapshot was stored under, beside its designs.
///
/// Neither this key nor any entry of the map above is written by anything in
/// the app today. They are excluded here anyway, because the exclusion is what
/// keeps a design out of the project's identity the day something does write
/// one - and because a fingerprint that moved when a design was recomputed
/// would make every copy and every duplicate check see a difference that is not
/// there.
const String kDesignInputsKey = 'designInputs';

/// Whether [key] in [module] is a derived design rather than an input.
bool isDerivedKey(String module, String key) {
  final String? design = kDerivedDesignKey[module];
  if (design == null) return false;
  return key == design || key == kDesignInputsKey;
}

/// A stable string for what the project holds, its derived designs excluded.
String projectFingerprint(Project p) {
  final List<String> modules = p.modules.keys.toList()..sort();
  final StringBuffer buffer = StringBuffer();
  for (final String m in modules) {
    final List<String> keys = <String>[
      for (final String k in p.modules[m]!.keys)
        if (!isDerivedKey(m, k)) k,
    ]..sort();
    if (keys.isEmpty) continue;
    buffer.write(m);
    buffer.write('{');
    for (final String k in keys) {
      buffer.write(k);
      buffer.write('=');
      buffer.write(jsonEncode(p.modules[m]![k]));
      buffer.write(';');
    }
    buffer.write('}');
  }
  return buffer.toString();
}
