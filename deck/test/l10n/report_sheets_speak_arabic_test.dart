// The report a project makes, in Arabic, read the way the sheet reads it.
//
// `doc_l10n.dart` already records every sentence a sheet asks for and the
// dictionary does not hold - `docMissingTemplates`. The report printed four of
// them in English on the reference project, and eight more wait on sheets that
// project does not build (a stair, a ribbed panel, a circular column), so a
// render of one project cannot see the whole list. This test reads the record
// the report itself keeps, which is the only place that sees every request.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the Arabic report asks for no sentence the dictionary lacks', () async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);

    final AppState state = AppState(webFonts: false, isAr: true);
    addTearDown(state.dispose);
    state.openProject(referenceProject(name: 'reference'));
    final ProjectReading reading = ProjectReading.read(
      project: state.project!,
      model: state.model!,
    );
    docMissingTemplates.clear();
    final Uint8List bytes = await ReportSet.build(
      project: state.project!,
      model: state.model,
      reading: reading,
      lang: 'ar',
    );

    expect(bytes.length, greaterThan(1000),
        reason: 'a set that built no bytes asked for no sentences');
    expect(docMissingTemplates, isEmpty,
        reason: '${docMissingTemplates.length} sentences print English on an '
            'Arabic sheet: ${docMissingTemplates.take(4)}');
  });
}
