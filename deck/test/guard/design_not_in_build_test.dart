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

import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/design/misc/frame_beam_pass.dart'
    show beamDesignsRuns;
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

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
    final RegExp build = RegExp(r'Widget build\(BuildContext [A-Za-z_]+\)');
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

  testWidgets('opening the beams page solves no frame on the main isolate',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final AppState s = AppState(
      webFonts: false,
      isAr: true,
      computeOffMain: true,
    )
      ..openProject(referenceProject(name: 'reference'))
      ..navId = 'beams';
    await tester.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const AppShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      beamDesignsRuns,
      0,
      reason: 'the beams page solved the frame itself: '
          'beamDesignsRuns=$beamDesignsRuns',
    );
    s.dispose();
  });
}
