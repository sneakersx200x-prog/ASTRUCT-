// The real path: a design computed off the main isolate, and a result that
// arrives after the project changed.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/state/app_state.dart';

String _sig(ProjectReading? r) {
  if (r == null) return 'null';
  return 'cols=${r.columns?.locations.length} '
      'footings=${r.footings?.results.length} '
      'rows=${r.rows.length} '
      'bars=${r.schedule?.rows.length}';
}

ProjectReading _sync(Project p) {
  final AppState s = AppState(webFonts: false);
  s.openProject(p);
  final ProjectReading? r = s.reading();
  s.dispose();
  return r!;
}

void main() {
  test('the isolate path gives the same numbers as the same-frame path', () async {
    final Project p = referenceProject(name: 'reference');
    final String expected = _sig(_sync(referenceProject(name: 'reference')));

    final AppState s = AppState(webFonts: false, computeOffMain: true);
    s.openProject(p);
    final ProjectReading? first = s.reading();
    expect(first, isNull, reason: 'nothing is drawn before the design lands');
    expect(s.computing, isTrue);
    while (s.computing) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final String got = _sig(s.reading());
    // ignore: avoid_print
    print('ISOLATE expected=[$expected] got=[$got]');
    expect(got, expected);
    s.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('a result for a project that is no longer open is dropped', () async {
    final Project a = referenceProject(name: 'A');
    final Project b = referenceProject(name: 'B');
    b.setValue('model', 'floors', 7);
    final String sigB = _sig(_sync(referenceProject(name: 'B')..setValue('model', 'floors', 7)));

    final AppState s = AppState(webFonts: false, computeOffMain: true);
    s.openProject(a);
    s.reading(); // starts A
    s.openProject(b);
    s.reading(); // starts B; A is now stale
    while (s.computing) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final String got = _sig(s.reading());
    // ignore: avoid_print
    print('CANCEL expectedB=[$sigB] got=[$got]');
    expect(got, sigB);
    s.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
