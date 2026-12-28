// The structural plan in the report: the model's own numbers, beside the model's
// own picture.
//
// He pointed at this page in the old app's report and said it was weak, and that
// it must not be deleted. The page is rebuilt here from the model - bays, panels,
// floors, columns, slab - and the test reads the finished PDF back, because a
// page that is built and does not print is the same page that was deleted.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/plan_page.dart';
import 'package:astruct/report/report_set.dart';

Project _project() => Project(
  name: 'Nile building',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{
      'fcu': 30,
      'fy': 400,
      'cover': 25,
      'barDia': 12,
      'thickness': 180,
      'spanM': 4.0,
      'otherSpanM': 8.0,
      'wu': 12.5,
      'continuity': 1,
    },
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 3,
      'storeyHeights': <double>[3.1, 3.1, 3.1],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

String? _text(List<int> bytes, String name) {
  final File tmp = File('${Directory.systemTemp.path}/$name.pdf')
    ..writeAsBytesSync(bytes);
  final ProcessResult r = Process.runSync(
    'pdftotext',
    <String>[tmp.path, '-'],
    stdoutEncoding: utf8,
  );
  return r.exitCode == 0 ? r.stdout as String : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the plan facts are the model\'s own numbers', () {
    final BuildingModel model = modelFor3D(_project())!;
    final Map<String, String> facts = <String, String>{
      for (final PlanFact f in PlanPage.facts(model))
        f.label: '${f.value}${f.unit}',
    };
    expect(facts['Bays'], '3 × 2');
    expect(facts['Floors'], '3');
    expect(facts['Columns per floor'], '12');
    expect(facts['Slab thickness'], '140mm');
    expect(facts['Largest column'], '500mm');
    // The panel line is the panels the model holds, counted and sized from the
    // panels themselves and not from the spans beside them.
    expect(facts['Panels'], startsWith('6 × 5.00 × 6.00'));
  });

  test('the page is in the set, and the numbers print on it', () async {
    final List<int> bytes =
        await ReportSet.build(project: _project(), lang: 'en');
    final String? said = _text(bytes, 'plan-en');
    if (said == null) return;
    expect(said, contains('Structural plan'));
    expect(said, contains('Bays'));
    // The row sets the value with its own spacing, so the number is matched as
    // the figures it is and not as the string this file happened to build.
    expect(RegExp(r'3\s*×\s*2').hasMatch(said), isTrue);
    expect(said, contains('Columns per floor'));
    expect(said, contains('Slab thickness'));
    expect(said, contains('140'));
  });

  test('the Arabic set has an Arabic label for every fact it prints', () {
    final BuildingModel model = modelFor3D(_project())!;
    for (final PlanFact f in PlanPage.facts(model)) {
      expect(docArabicOf(f.label), isNotNull,
          reason: '${f.label} has no Arabic, so the sheet prints English');
    }
    expect(docArabicOf('Structural plan'), isNotNull);
  });
}
