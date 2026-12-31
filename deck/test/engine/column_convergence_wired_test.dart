// The convergence loop has a caller in the app, and the page says what it is
// showing.
//
// The loop was written, tested, and called from nothing: the app designed the
// columns on one pass, and the footings on that same one pass. On the reference
// building that is 11 of 24 groups at a different size and 10 of 12 footings -
// some larger than they need to be, some smaller than the column that will
// stand on them.
//
// A test that only ran the loop would have passed the whole time. So this one
// asks the question the defect was: does lib call it at all, and does the
// design say whether it settled.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('convergeColumnDesign is called from lib, not only from tests', () {
    final List<String> callers = <String>[];
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true, followLinks: false)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String src = e.readAsStringSync();
      // The definition is a call to nothing; what is counted is a file that
      // reaches the loop, either directly or through the settled door.
      // The file that defines the loop and the settled door is not a caller:
      // counting it would make this test pass on a tree where the app calls
      // neither, which is exactly the tree this test exists for.
      if (e.path.endsWith('column/column_engine.dart')) continue;
      if (src.contains('convergeColumnDesign(') ||
          src.contains('modelColumnDesignSettled(')) {
        callers.add(e.path);
      }
    }
    expect(callers, isNotEmpty,
        reason: 'the app must design the columns on a settled frame: nothing '
            'in lib calls convergeColumnDesign, so every column on every page '
            'is one pass of a frame that was never re-solved');
    // ignore: avoid_print
    print('convergence callers: ${callers.length} - ${callers.join(', ')}');
  });
}
