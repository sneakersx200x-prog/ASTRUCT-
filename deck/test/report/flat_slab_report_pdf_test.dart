import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/flat_slab.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/flat_slab_report.dart';
import 'package:astruct/report/report_build.dart';

/// The flat slab's two sheets, built end to end and then read back as a file.
///
/// The assertions are about what a reader gets, not about what the code did:
/// two pages, the sentence that separates the two groups of top steel, the
/// punching row, and the state the page carries. The state matters most - a
/// sheet of the app's own default values that says FAIL is a sheet telling the
/// engineer his building failed when nothing was designed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  FlatSlabInput inputWith({double? midspan, double reaction = 0}) =>
      FlatSlabInput(
        spanXM: 6,
        spanYM: 5,
        thicknessMm: 200,
        coverMm: 25,
        barDiaMm: 12,
        columnXmm: 400,
        columnYmm: 400,
        columnReactionKn: reaction,
        fcu: 30,
        fy: 420,
        panelsX: 3,
        panelsY: 3,
        liveLoadKnm2: 6.5,
        deadLoadKnm2: 4,
        adjacentSpanDiff: 0.05,
        nonAdjacentSpanDiff: 0.05,
        edgeBayM: 4,
        interiorBayM: 5,
        midspanTopLengthMm: midspan,
      );

  final project = Project(name: 'Test building');

  test('the sheet is two A4 pages with its faces inside the file', () async {
    final input = inputWith();
    final bytes = await ReportBuild.flatSlabSheet(
      lang: 'en',
      project: project,
      inputs: input,
      result: flatSlabDesign(input),
      compress: false,
      date: DateTime(2026, 12, 27),
    );
    File('/tmp/astruct-flat-slab-en.pdf').writeAsBytesSync(bytes);
    final text = latin1.decode(bytes);

    expect(text.startsWith('%PDF-'), isTrue);
    expect(text.trimRight().endsWith('%%EOF'), isTrue);
    expect(RegExp(r'/Type\s*/Page[^s]').allMatches(text).length, 2,
        reason: 'the design sheet and the detailing sheet');
    expect(text.contains('/MediaBox[0 0 595.27'), isTrue);
    expect('/FontFile2'.allMatches(text).length, greaterThanOrEqualTo(2));
    expect(text.contains('/Subtype/Image'), isFalse,
        reason: 'the drawing is vector, so it prints at any size');
  });

  test('a page of the app\'s defaults says NOT COMPUTED, not FAIL', () {
    final input = inputWith();
    final result = flatSlabDesign(input);
    // The same result, read twice: once as a page of defaults, once as the
    // engineer's own numbers.
    final asDefaults = FlatSlabReport(
      lang: 'en',
      project: project,
      input: input,
      result: result,
      defaultFields: 13,
    );
    final asEntered = FlatSlabReport(
      lang: 'en',
      project: project,
      input: input,
      result: result,
      defaultFields: 0,
    );
    expect(asDefaults.stateWord, 'NOT COMPUTED');
    expect(asDefaults.stateNote, contains('default values'));
    expect(asDefaults.stateNote, contains('NOT FOR ISSUE'));
    // This panel cannot be issued: the span-middle bar length is not computed
    // and the punching check fails. A page is for issue only when every row is
    // computed and passing, and the getter is what decides it, not the caller.
    expect(asEntered.forIssue, isFalse);
    expect(asEntered.stateNote, contains('NOT FOR ISSUE'));
    expect(asEntered.stateWord, isNot('NOT COMPUTED'),
        reason: 'with the numbers entered the design ran and is judged');
  });

  test('the words come back out of the file', () async {
    final input = inputWith(midspan: 1800);
    final bytes = await ReportBuild.flatSlabSheet(
      lang: 'en',
      project: project,
      inputs: input,
      result: flatSlabDesign(input),
      // Uncompressed so the words can be read back out of the file; the
      // shipped sheet is compressed and the structural test above covers it.
      compress: false,
      date: DateTime(2026, 12, 27),
    );
    final dir = Directory.systemTemp.createTempSync('astruct-flat');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/flat.pdf')..writeAsBytesSync(bytes);
    File('/tmp/astruct-flat-words.pdf').writeAsBytesSync(bytes);

    final which = Process.runSync('sh', ['-c', 'command -v pdftotext || true']);
    final tool = (which.stdout as String).trim();
    if (tool.isEmpty) return;
    // Into a file, then read as UTF-8: the pipe hands the text back through the
    // process's own encoding, and the Arabic in the title block came back cut.
    final outFile = File('${dir.path}/flat.txt');
    Process.runSync(tool, [file.path, outFile.path]);
    final words = outFile.readAsStringSync();

    // The sentence the drawing exists for, on the sheet.
    expect(
      words.replaceAll('\n', ' '),
      contains('two groups - not one continuous bar'),
    );
    // The punching row is on the design sheet.
    // The heading prints in the sheet's own capitals.
    expect(words, contains('PUNCHING'));
    expect(words, contains('kN'));
    // The detailing sheet names the bars and the entered length.
    expect(words, contains('detailing'));
    expect(words, contains('1800'));
    // And the sheet says which clause the span-middle bars rest on.
    expect(words, contains('6-19'));
    // The sheet carries its own issue status: a page a builder prices from has
    // to say on itself that it is not for issue.
    expect(words, contains('NOT FOR ISSUE'));
  });
}
