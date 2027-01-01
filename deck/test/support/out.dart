// Where a test writes a file it wants to look at.
//
// Not the user's downloads folder: that folder is this machine's, and on CI it
// does not exist - eleven tests failed there every run with PathNotFoundException,
// and a suite that is red for a reason nobody reads hides the failures that
// matter. The folder is the system temp directory, which exists wherever
// `flutter test` runs, whatever the working directory is.
//
// The first version of this helper wrote to `build/test-output`, which is a
// relative path: it works on the runner, where the suite runs from `deck/`, and
// it writes somewhere else the moment the working directory moves. A helper
// that exists to remove a machine assumption cannot carry a second one.
//
// The path is decided once per run and reused, so the line a test prints names
// the folder the file is really in.
import 'dart:io';

Directory? _dir;

/// The folder a test writes its output to: one temp directory per test run,
/// made on first use.
Directory outputDir() {
  final Directory? cached = _dir;
  if (cached != null && cached.existsSync()) return cached;
  final Directory d = Directory.systemTemp.createTempSync('astruct-out-');
  _dir = d;
  return d;
}

/// A file in [outputDir] under [name].
File outputFile(String name) => File('${outputDir().path}/$name');
