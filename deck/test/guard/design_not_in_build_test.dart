// No design runs inside a frame.
//
// A design function solves a building: `beamDesignsFor` solves the frame and
// designs every line (287-301 ms on the reference building), `ProjectReading`
// solves all of it (4,487 ms), `footingsForModel` solves the pad chain
// (3,832 ms), `modelColumnDesignSettled` the columns (470 ms). Any of them
// called from `build()` runs again on every rebuild - a scroll that changes
// state, a tap, a notification - and the reader sees a frozen screen.
//
// This guard scans every `build()` body in `lib` for those calls. What stays
// is named here with its number and the reason it cannot move; anything else
// fails, and the failure names the file and the function.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/design/loads/beam_loads.dart'
    show designBeamLineWithLoads;
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/lateral_cases.dart' show lateralCasesOf;
import 'package:astruct/engine/results/project_reading.dart' show ProjectReading;
import 'package:astruct/plate_kernel/bridge/reference_building.dart'
    show referenceBuilding;
import 'package:astruct/report/report_inputs.dart' show ReportInputs;
import 'package:astruct/engine/design/misc/frame_beam_pass.dart'
    show beamDesignsRuns;
import 'package:astruct/plate_kernel/bridge/model_rows.dart'
    show beamRowsRuns;
import 'package:astruct/state/app_state.dart';

/// The functions that solve a building, and what each one costs.
const List<String> _designs = <String>[
  'ProjectReading.read',
  'beamDesignsFor',
  'footingsForModel',
  'footingsFor3D',
  'modelColumnDesign',
  'modelColumnDesignSettled',
  'convergeColumnDesign',
  'designBeamLineWithLoads',
  'checksForModel',
  'ribbedPanelsForModel',
  'ReportInputs.of',
  'lateralCasesOf',
  'barRowsForModel',
  'beamRowsForModel',
];

/// What may stay inside a `build()`, with the number it costs and why.
const Map<String, Map<String, String>> _allowed = <String, Map<String, String>>{
  'lib/screens/column/columns_screen.dart': <String, String>{
    'lateralCasesOf': '0 ms: reads the project, designs nothing',
    'modelColumnDesignSettled':
        'a closure made in build and run from a callback, not in the frame',
  },
  'lib/screens/reports/reports_screen.dart': <String, String>{
    'ReportInputs.of': '0 ms: reads stored keys, designs nothing',
  },
  'lib/screens/beams/beams_screen.dart': <String, String>{
    'designBeamLineWithLoads':
        '11 ms for every line of the reference building, and the page needs '
        'each line\'s refusal to name it',
  },
};

/// What each approved call cost when it was approved, in ms, on the reference
/// project. The guard measures again and fails at twice the number: a list
/// without a number is a permission, and a permission outlives the reason it
/// was given for.
const Map<String, int> _recordedMs = <String, int>{
  'lateralCasesOf': 0,
  'ReportInputs.of': 0,
  'designBeamLineWithLoads': 11,
};

int _median3(int Function() f) {
  final List<int> v = <int>[f(), f(), f()]..sort();
  return v[1];
}

String _withoutComments(String s) {
  final StringBuffer out = StringBuffer();
  String? inString;
  for (int i = 0; i < s.length; i++) {
    final String c = s[i];
    if (inString != null) {
      out.write(c);
      if (c == '\\' && i + 1 < s.length) {
        out.write(s[++i]);
      } else if (c == inString) {
        inString = null;
      }
      continue;
    }
    if (c == '"' || c == "'") {
      inString = c;
      out.write(c);
      continue;
    }
    if (c == '/' && i + 1 < s.length && s[i + 1] == '/') {
      while (i < s.length && s[i] != '\n') {
        i++;
      }
      out.write('\n');
      continue;
    }
    out.write(c);
  }
  return out.toString();
}

/// The body of the block whose `(` is at [paren], by counting braces.
String _bodyOf(String text, int paren) {
  int depth = 0;
  int k = paren;
  while (k < text.length) {
    if (text[k] == '(') depth++;
    if (text[k] == ')') {
      depth--;
      if (depth == 0) break;
    }
    k++;
  }
  k++;
  while (k < text.length && text[k] != '{') {
    k++;
  }
  if (k >= text.length) return '';
  depth = 0;
  for (int j = k; j < text.length; j++) {
    if (text[j] == '{') depth++;
    if (text[j] == '}') {
      depth--;
      if (depth == 0) return text.substring(k, j + 1);
    }
  }
  return '';
}

void main() {
  test('every design called from build() is named with its number', () {
    // `build` is not the only place a frame runs: `didChangeDependencies` runs
    // inside the frame too, and the plates page built the building's whole bar
    // schedule there - a guard that read `build` alone called that tree clean.
    final RegExp build = RegExp(
      r'(Widget build\(BuildContext [A-Za-z_]+\)|void didChangeDependencies\(\))',
    );
    final List<String> offenders = <String>[];
    final List<String> seen = <String>[];
    for (final FileSystemEntity f
        in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final String src = _withoutComments(f.readAsStringSync());
      for (final RegExpMatch m in build.allMatches(src)) {
        final int paren = src.indexOf('(', m.start);
        final String body = _bodyOf(src, paren);
        for (final String name in _designs) {
          if (!body.contains('$name(')) continue;
          seen.add('${f.path} $name');
          final String? reason = _allowed[f.path]?[name];
          if (reason == null) {
            offenders.add('${f.path}: $name is called inside build()');
          }
          // ignore: unnecessary_statements
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'a design inside build() runs on every rebuild: '
          '${offenders.join(' | ')}',
    );
    // The scan has to keep finding the ones that are there, or it passes by
    // looking at nothing.
    expect(seen, isNotEmpty);
  });

  test('an approved call that got slower fails the guard', () {
    final Project p = referenceProject(name: 'reference');
    final BuildingModel m = referenceBuilding(p);
    final ProjectReading r = ProjectReading.read(project: p, model: m);

    final Map<String, int> measured = <String, int>{
      'lateralCasesOf': _median3(() {
        final Stopwatch s = Stopwatch()..start();
        lateralCasesOf(p, model: m);
        return s.elapsedMilliseconds;
      }),
      'ReportInputs.of': _median3(() {
        final Stopwatch s = Stopwatch()..start();
        ReportInputs.of(p, model: m, lang: 'ar');
        return s.elapsedMilliseconds;
      }),
      'designBeamLineWithLoads': _median3(() {
        final Stopwatch s = Stopwatch()..start();
        for (final BeamLine line in m.beamLines) {
          designBeamLineWithLoads(m, line);
        }
        return s.elapsedMilliseconds;
      }),
    };
    // The reading is not on the approved list at all: nothing in a frame may
    // solve it, so it is not measured here.
    expect(r.grades, isNotNull);

    for (final MapEntry<String, int> e in _recordedMs.entries) {
      final int now = measured[e.key]!;
      // Twice the recorded number, plus ten ms for a slower machine: the
      // number is what the list was approved for, and the list is not a
      // permission to grow.
      final int ceiling = e.value * 2 + 10;
      expect(
        now,
        lessThanOrEqualTo(ceiling),
        reason: '${e.key}: approved at ${e.value} ms inside build(), now '
            '$now ms. Take it out of the frame or re-approve it with its '
            'reason.',
      );
    }
  });

  testWidgets('opening the plates page builds the beam rows off the main '
      'isolate', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // The schedule is the building's and it is not cheap: 857 ms cold on the
    // reference project, and the page used to build it in `didChangeDependencies`
    // for the plan and again in the first `build` for the header - twice per
    // state, 2,050 ms of first frame on `70f3056`. A static scan cannot see the
    // second call, because it goes through a method: this counts the build.
    // The count is now zero on the main isolate because the rows are built off
    // it, in `AppState`, and a page that solves them itself would show here.
    final int before = beamRowsRuns;
    final AppState s = AppState(
      webFonts: false,
      isAr: true,
      computeOffMain: true,
    )..openProject(referenceProject(name: 'reference'));
    await pumpAppShell(tester, s, navId: 'plates');
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      beamRowsRuns - before,
      0,
      reason: 'the plates page built the beam rows on the main isolate '
          '${beamRowsRuns - before} times for one open',
    );
    s.dispose();
  });

  testWidgets('opening the beams page solves no frame on the main isolate',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // The counter is the process's, and the tests above solve designs of
    // their own: what this test measures is the growth the page causes.
    final int before = beamDesignsRuns;
    final AppState s = AppState(
      webFonts: false,
      isAr: true,
      computeOffMain: true,
    )..openProject(referenceProject(name: 'reference'));
    await pumpAppShell(tester, s, navId: 'beams');
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      beamDesignsRuns - before,
      0,
      reason: 'the beams page solved the frame itself: '
          'beamDesignsRuns grew by ${beamDesignsRuns - before}',
    );
    s.dispose();
  });
}
