// A page that remembers it has loaded with a bool forgets that the project can
// change under it: the flag closes before the project is checked, so a page
// opened before the project stays empty for the rest of its life. The shape
// that holds is the project's identity (`Project? _loadedFor` + identical),
// which is what footings_screen.dart already does.
//
//   flutter test test/guards/no_bool_loaded_gate_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no screen remembers its load with a bool', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity f in Directory('lib/screens').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final String src = f.readAsStringSync();
      if (src.contains('if (_loaded) return')) offenders.add(f.path);
    }
    expect(offenders, isEmpty,
        reason: 'a page that gates its load on a bool never reloads: gate on '
            'the project identity instead, as footings_screen.dart does');
  });
}
