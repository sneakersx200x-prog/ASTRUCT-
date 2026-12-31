// Every picture a shot test takes is compared, and every difference is
// reported - not only the first one.
//
// The rule this replaces threw on the first unexplained difference, so the
// pictures after it were never compared at all: `ui_tap_path_test` reported one
// red where twenty-one of its pictures had changed, and `journey_shot_test`
// reported one where eleven had. A count that stops at the first red is a count
// that understates the damage, and a reader of the log cannot tell by how much.
//
// A picture named in the test's own `kKnownReds` is compared and logged, and
// does not fail the file while its line is there. Anything else that differs is
// collected and reported together at the end of the test, where every picture
// has been looked at.
import 'package:flutter_test/flutter_test.dart';

class ShotLedger {
  ShotLedger({
    required WidgetTester tester,
    required this.known,
    required this.prefix,
    required this.log,
  }) : _t = tester;

  final WidgetTester _t;

  /// The pictures this file knows to differ, by path, with the measurement that
  /// put them there. The set may only shrink.
  final Map<String, String> known;

  /// The golden directory the pictures are compared under, e.g. `uitap`.
  final String prefix;

  final void Function(String) log;

  final List<String> _unexplained = <String>[];
  final Set<String> _matchedAgain = <String>{};

  Future<void> shoot(Finder finder, String name) async {
    final String file = '$prefix/$name.png';
    final String? was = known[file];
    await expectLater(finder, matchesGoldenFile(file));
    // The comparison leaves its failure in the binding's pending exceptions
    // rather than throwing out of expectLater, so it is read here, where the
    // picture's name is known.
    final Object? differs = _t.takeException();
    if (differs == null) {
      if (was != null) {
        _matchedAgain.add(file);
        log('KNOWN RED $file now matches (was $was)');
      }
      return;
    }
    if (was != null) {
      log('KNOWN RED $file: $was');
      return;
    }
    final String line = _pixelLine(differs);
    _unexplained.add('$file: $line');
    log('DIFFERS $file: $line');
  }

  /// Fails once, with every difference in it. Called at the end of the test
  /// body, after the last picture, so that no difference is hidden behind the
  /// one before it.
  void report() {
    final List<String> problems = <String>[];
    if (_unexplained.isNotEmpty) {
      problems.add('${_unexplained.length} picture(s) differ and are not named '
          'in kKnownReds:\n  ${_unexplained.join('\n  ')}');
    }
    if (_matchedAgain.isNotEmpty) {
      problems.add('a picture in kKnownReds matches again: take its line out, '
          'the set only shrinks: ${_matchedAgain.join(', ')}');
    }
    if (problems.isNotEmpty) fail(problems.join('\n\n'));
  }

  static String _pixelLine(Object e) {
    final String s = e.toString();
    final int i = s.indexOf('Pixel test failed');
    if (i < 0) return s.split('\n').first;
    final int end = s.indexOf('detected', i);
    return s.substring(i, end < 0 ? s.length : end + 'detected'.length);
  }
}
