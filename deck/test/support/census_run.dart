// One census run, and the name every image from it carries.
//
// The rule is written in work-rules.md: an image used as evidence names its own
// run - the time, the commit, the size - and `test/failures/` is emptied before
// every run so a master/test pair left by an older run cannot be read as this
// one's failure. This file is that rule in code, once, for both census passes.
//
// Why a comparator and not a folder the test chooses: the census compares
// against a golden in `test/census/`, a file the tree carries with no run in
// its name - that is what a diff is against, and a baseline renamed after a run
// would be a new baseline every time. So the picture this run drew has to be
// written by whatever draws it, passing or failing, and the comparator is the
// only code that sees every frame. The golden keeps its stable path; the
// evidence gets a name that cannot be mistaken for another run's.
//
// The size in the name is checked against the size in the file: a name that
// says 360x780 over a picture that is 720x1560 is worse than no name at all, so
// the tool refuses its own output rather than hand it on.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// The run a census pass is drawing: its id, its folder, and the images it has
/// written so far.
class CensusRun {
  CensusRun._(this.id, this.dir, this.widthPx, this.heightPx);

  /// `<time>_<head>_<width>x<height>`: the three things a reader needs to know
  /// that a picture is this run's and not an older one's.
  final String id;
  final String dir;
  final int widthPx, heightPx;

  final List<String> images = <String>[];

  /// Starts the run: empties `test/failures/`, names the run, and puts the
  /// comparator in place that writes every frame under that name.
  static CensusRun start({required int widthPx, required int heightPx}) {
    emptyFailures();
    final String id = '${_clock()}_${_head()}_${widthPx}x$heightPx';
    final Directory folder = Directory('test/census/runs/$id');
    folder.createSync(recursive: true);
    final CensusRun run =
        CensusRun._(id, 'test/census/runs/$id', widthPx, heightPx);
    goldenFileComparator = CensusComparator(run);
    stdout.writeln('CENSUS run=${run.id} evidence=${run.dir}');
    return run;
  }

  /// Writes the frame this run drew under the run's own name.
  void record(Uri golden, Uint8List bytes) {
    final String name = _name(golden);
    File('$dir/$name.png').writeAsBytesSync(bytes, flush: true);
    final ByteData header = ByteData.sublistView(bytes, 16, 24);
    final int w = header.getUint32(0);
    final int h = header.getUint32(4);
    if (w != widthPx || h != heightPx) {
      throw StateError(
        'the census drew "$name" at ${w}x$h and the run is named '
        '${widthPx}x$heightPx: a picture whose name does not carry its own '
        'size is a picture nobody can place',
      );
    }
    if (!images.contains('$name.png')) images.add('$name.png');
  }

  /// The run's own record, written when the pass ends: what was drawn, from
  /// which commit, at which size, when.
  void finish() {
    File('$dir/run.txt').writeAsStringSync(<String>[
      'run: $id',
      'time: ${DateTime.now().toIso8601String()}',
      'head: ${_head()}',
      'size: ${widthPx}x$heightPx',
      'images: ${images.length}',
      for (final String name in images) '  $name',
      '',
    ].join('\n'));
    stdout.writeln(
        'CENSUS run=$id wrote ${images.length} images to $dir');
  }

  /// The golden's path with the slashes taken out, so `census/wall/walls.png`
  /// becomes `census_wall_walls` inside the run's folder.
  static String _name(Uri golden) =>
      golden.path.replaceAll('.png', '').replaceAll('/', '_');
}

/// The cheap half of the rule: `test/failures/` is emptied before every run, so
/// a failure pair an hour old cannot be read as the failure of the run in front
/// of the reader.
void emptyFailures() {
  final Directory failures = Directory('test/failures');
  if (failures.existsSync()) failures.deleteSync(recursive: true);
}

/// `yyyyMMdd-HHmmss`, the local clock of the machine that drew the pictures.
String _clock() {
  final DateTime now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${now.year}${two(now.month)}${two(now.day)}'
      '-${two(now.hour)}${two(now.minute)}${two(now.second)}';
}

/// The commit the pictures were drawn from, seven characters.
///
/// CI hands the sha in the environment; a hand run asks git. A tree with no git
/// still gets a run - the time and the size are the parts that cannot be
/// missing - and says `nohead` rather than inventing a commit.
String _head() {
  final String? env = Platform.environment['GITHUB_SHA'];
  if (env != null && env.length >= 7) return env.substring(0, 7);
  try {
    final ProcessResult r =
        Process.runSync('git', <String>['rev-parse', '--short=7', 'HEAD']);
    if (r.exitCode == 0) {
      final String out = (r.stdout as String).trim();
      if (out.isNotEmpty) return out;
    }
  } on ProcessException {
    // No git where the pictures were drawn: said, not guessed.
  }
  return 'nohead';
}

/// The comparator that gives every frame the run's name.
///
/// The baseline is `test/<key>` from the package root, written out here rather
/// than taken from whatever base the runner hands a comparator: the census ran
/// once with a base of the package root and wrote a second `census/` tree beside
/// the real one, and a baseline nobody committed is a baseline the next run
/// cannot compare against. One rule, written down: the key names the file under
/// `test/`.
///
/// A failure writes both pictures - the one this run drew and the one it was
/// compared with - into `test/failures/` with the run in their names, so a red
/// run leaves a pair a reader can look at and the next run empties it.
class CensusComparator extends GoldenFileComparator {
  CensusComparator(this.run);

  final CensusRun run;

  File _baseline(Uri golden) => File('test/${golden.path}');

  @override
  Uri getTestUri(Uri key, int? version) => key;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    run.record(golden, imageBytes);
    final File baseline = _baseline(golden);
    if (!baseline.existsSync()) {
      throw FlutterError(
        'the census has no baseline at "${baseline.path}": draw it with '
        '--update-goldens and commit it, or the screen is not covered',
      );
    }
    final ComparisonResult result = await GoldenFileComparator.compareLists(
      imageBytes,
      baseline.readAsBytesSync(),
    );
    if (result.passed) {
      result.dispose();
      return true;
    }
    final String name = CensusRun._name(golden);
    File('test/failures/${name}__${run.id}__testImage.png')
        .writeAsBytesSync(imageBytes, flush: true);
    File('test/failures/${name}__${run.id}__masterImage.png')
        .writeAsBytesSync(baseline.readAsBytesSync(), flush: true);
    final String error = 'Golden "$golden": '
        '${result.diffPercent.toStringAsFixed(2)}% of the pixels differ. '
        'This run\'s picture and the baseline are in test/failures/ under '
        '${run.id}.';
    result.dispose();
    throw FlutterError(error);
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    run.record(golden, imageBytes);
    final File baseline = _baseline(golden);
    baseline.parent.createSync(recursive: true);
    baseline.writeAsBytesSync(imageBytes, flush: true);
  }
}
