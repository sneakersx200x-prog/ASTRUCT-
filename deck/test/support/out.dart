// Where a test writes a file it wants to look at.
//
// Not the user's downloads folder: that one is this machine's, and on CI it
// does not exist - eleven tests failed there every run with
// PathNotFoundException, and a suite that is red for a reason nobody reads
// hides the failures that matter. The folder is the build's own, which exists
// wherever `flutter test` runs.
import 'dart:io';

/// The folder a test writes its output to: `build/test-output`, made if it is
/// not there.
Directory outputDir() {
  // ASTRUCT_SHOTS_DIR collects the pictures where a person can look at them.
  // The gate never sets it, so a plain run writes inside the build folder and
  // never depends on a path somebody made by hand.
  final String asked = Platform.environment['ASTRUCT_SHOTS_DIR'] ?? '';
  final Directory d = asked.isEmpty ? Directory('build/test-output') : Directory(asked);
  if (!d.existsSync()) d.createSync(recursive: true);
  return d;
}

/// A file in [outputDir] under [name].
File outputFile(String name) => File('${outputDir().path}/$name');
