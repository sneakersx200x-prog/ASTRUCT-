// Where a test writes a file it wants to look at.
//
// Not /downloads: that folder is this machine's, and on CI it does not exist -
// eleven tests failed there every run with PathNotFoundException, and a suite
// that is red for a reason nobody reads hides the failures that matter. The
// folder is the build's own, which exists wherever `flutter test` runs.
import 'dart:io';

/// The folder a test writes its output to: `build/test-output`, made if it is
/// not there.
Directory outputDir() {
  final Directory d = Directory('build/test-output');
  if (!d.existsSync()) d.createSync(recursive: true);
  return d;
}

/// A file in [outputDir] under [name].
File outputFile(String name) => File('${outputDir().path}/$name');
