// The page that says what the app does not design.
//
// The engine already says it to itself — `walls_engine.dart`: "each wall is
// designed on its own" — and the engineer reads the report. So the sentence has
// to be on the paper, and this holds it there: the page is built into a real
// document, the text layer is read back out of the file, and the clause and its
// printed page are looked for in it.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/report/scope_page.dart';
import 'package:astruct/report/set_report.dart';

Project slabProject() {
  final Project p = Project(name: 'Nile building');
  final Map<String, dynamic> slab = <String, dynamic>{
    'fcu': 30,
    'fy': 400,
    'cover': 25,
    'barDia': 12,
    'thickness': 180,
    'spanM': 4.0,
    'otherSpanM': 8.0,
    'wu': 12.5,
    'continuity': 1,
  };
  slab.forEach((k, v) => p.setValue('slab', k, v));
  return p;
}

/// The text of a PDF, or null where `pdftotext` is not installed: a missing
/// tool is not a wrong sheet.
String? textOf(List<int> bytes, String name) {
  final File tmp = File('${Directory.systemTemp.path}/$name.pdf')
    ..writeAsBytesSync(bytes);
  final ProcessResult r = Process.runSync(
    'pdftotext',
    <String>[tmp.path, '-'],
    stdoutEncoding: utf8,
  );
  if (r.exitCode != 0) return null;
  return r.stdout as String;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the list names the coupling beam, its clause and its page', () {
    // The numbers on the sheet are the ones a man looks up, so they are held
    // here as numbers and not as "a clause appears somewhere".
    final OutOfScopeItem item = ScopePage.items
        .firstWhere((OutOfScopeItem i) => i.element == 'Coupling beams between walls');
    expect(item.clause, '6-8-3-7');
    // The clause is printed on two pages: 6-93 with figure 6-44, its items
    // on 6-94. A sheet that names one page sends the reader to half of it.
    expect(item.page, contains('6-93'));
    expect(item.page, contains('6-94'));
    // One line in the value column: the row's own width is what the page
    // prints, and a citation that wraps reads as two.
    expect(item.page.length, lessThan(16));
    expect(item.why, isNotEmpty);
  });

  test('the page is in the set, with the clause printed on it', () async {
    final List<int> bytes = await ReportSet.build(project: slabProject(), lang: 'en');
    final String? said = textOf(bytes, 'scope-en');
    if (said == null) return;
    expect(said, contains('Coupling beams'));
    expect(said, contains('6-8-3-7'));
    expect(said, contains('6-94'));
    // The difference the page exists for: the app does not design the beam and
    // does check the clause's own numbers, and the sheet says both. "Outside
    // the scope" alone sent the reader elsewhere for something the app answers.
    //
    // The note column wraps, so a phrase is looked for on the page with its
    // line breaks taken out: a sentence that is on the sheet is not always on
    // one line of the text layer.
    final String flat = said.replaceAll(RegExp(r'\s+'), ' ');
    expect(flat, contains('does not design the coupling beam'));
    expect(flat, contains('It checks the clause'));
    expect(flat, contains('chooses no section and no steel'));
  });

  test('the Arabic set prints the same page in Arabic', () async {
    final List<int> bytes = await ReportSet.build(project: slabProject(), lang: 'ar');
    final String? said = textOf(bytes, 'scope-ar');
    if (said == null) return;
    // The text layer is shaped into presentation forms and set right to left,
    // so a phrase is not looked for as the code points that went in: the page
    // is held on the two things a reader can see are wrong - the element's own
    // name missing from the dictionary (an English line on an Arabic sheet),
    // and no Arabic glyph on the page at all.
    for (final OutOfScopeItem item in ScopePage.items) {
      expect(docArabicOf(item.element), isNotNull,
          reason: '${item.element} has no Arabic, so the sheet prints English');
      expect(docArabicOf(item.why), isNotNull,
          reason: 'the reason for ${item.element} has no Arabic');
    }
    expect(RegExp(r'[\uFE70-\uFEFF]').hasMatch(said), isTrue,
        reason: 'the page printed no Arabic glyphs');
    expect(said, contains('6-8-3-7'));
  });

  test('the scope page does not rescue an empty project', () async {
    // A cover over a scope page is still a cover over no sheets, and the
    // refusal is the whole point of the empty-set check.
    await expectLater(
      ReportSet.build(project: Project(name: 'Empty'), lang: 'en'),
      throwsA(isA<SetReportEmpty>()),
    );
  });
}
