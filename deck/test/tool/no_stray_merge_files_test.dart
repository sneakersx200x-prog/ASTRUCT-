// A merge that leaves a `.orig` beside the file it was merging leaves a second
// copy of real code in `lib/`, and a second copy is built: `flutter` compiles
// every `.dart` under `lib/`, and every guard that walks the tree sees both the
// file and its ghost. The suffixes below are the ones a patch or a merge writes
// when it keeps the pre-image; none of them belongs in the tree.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const List<String> _suffixes = <String>['.orig', '.rej', '.BACKUP', '.orig.dart'];

void main() {
  test('no merge or patch left a pre-image in the tree', () {
    final List<String> stray = <String>[];
    for (final FileSystemEntity e
        in Directory('.').listSync(recursive: true)) {
      if (e is! File) continue;
      final String path = e.path;
      if (path.contains('/.git/') || path.startsWith('.git/')) continue;
      for (final String suffix in _suffixes) {
        if (path.endsWith(suffix)) stray.add(path);
      }
      // A patch tool writes `name.dart.orig.<n>` when it keeps several.
      if (path.contains('.orig.')) stray.add(path);
    }
    expect(stray, isEmpty,
        reason: 'these files are pre-images a merge or a patch kept behind, and '
            'a `.dart` among them is built with the file it shadows:\n'
            '${stray.join('\n')}');
  });
}
