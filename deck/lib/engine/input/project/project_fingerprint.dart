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

import '../../results/design_store.dart';
import 'project.dart';

/// A stable string for what the project holds, its derived designs excluded.
String projectFingerprint(Project p) {
  final List<String> modules = p.modules.keys.toList()..sort();
  final StringBuffer buffer = StringBuffer();
  for (final String m in modules) {
    final List<String> keys = <String>[
      for (final String k in p.modules[m]!.keys)
        if (!DesignFamily.isDerivedKey(m, k)) k,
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
