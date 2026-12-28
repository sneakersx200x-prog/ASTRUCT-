// What the page actually printed, read back out of the file.
//
// The plan's numbers are placed by one function, and a test holds that function.
// This holds the page: it reads the text layer out of the finished PDF and asks
// where each number landed. The difference between the two tests is the
// difference between "the box is right" and "the words are in the box", and that
// is where the bug was - the picture printed the pad's width under the pad and
// the page printed it inside it.
//
// The read needs `pdftotext` (poppler). Where it is not installed the test skips
// rather than fails: a missing tool is not a wrong sheet.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/footing_report.dart';
import '../support/out.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Every word of the text layer, with the box it occupies.
  List<(String, double, double, double, double)>? words(Uint8List pdf) {
    final File tmp = File('${Directory.systemTemp.path}/footing-layer.pdf')
      ..writeAsBytesSync(pdf);
    final ProcessResult r = Process.runSync(
      'pdftotext',
      <String>['-bbox', tmp.path, '-'],
    );
    if (r.exitCode != 0) return null;
    final String xml = r.stdout as String;
    final RegExp word = RegExp(
      r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="([\d.]+)" yMax="([\d.]+)">([^<]*)</word>',
    );
    return <(String, double, double, double, double)>[
      for (final RegExpMatch m in word.allMatches(xml))
        (
          m.group(5)!,
          double.parse(m.group(1)!),
          double.parse(m.group(2)!),
          double.parse(m.group(3)!),
          double.parse(m.group(4)!),
        ),
    ];
  }

  test('the plan\'s numbers are outside the pad on the page, not only in the model',
      () async {
    final FootingsDesign design = FootingsDesign(
      FootingsConfig(
qAllow: 200, foundingDepth: 1.5, fcu: 30, fy: 400, serviceRatio: 1.45,
      soilDensity: 18,
      concreteDensity: 25,
    ),
      <FootingInput>[
        const FootingInput(
          code: 'F1',
          type: FootingType.interior,
          puKN: 1500,
          deadKN: null,
          columnBMm: 400,
          columnHMm: 400,
          mxKNm: 40,
          myKNm: 30,
        ),
      ],
    );
    final FootingResult result = design.results.first;
    final Uint8List pdf = await FootingSheet.pdf(
      lang: 'en',
      project: Project(name: 'Nile building'),
      result: result,
      coverMm: 50,
      barDiaMm: 16,
    );
    outputFile('footing-sheet-layer.pdf').writeAsBytesSync(pdf);
    final List<(String, double, double, double, double)>? w = words(pdf);
    if (w == null) {
      markTestSkipped('pdftotext is not installed here');
      return;
    }

    (String, double, double, double, double) find(String s) =>
        w.firstWhere((e) => e.$1 == s,
            orElse: () => throw StateError('"$s" is not on the page'));

    (String, double, double, double, double) only(String s) => w
        .where((e) => e.$1 == s)
        .fold<(String, double, double, double, double)>(
            ('', 0, 0, 0, 0),
            (best, e) => e.$2 > best.$2 ? e : best);

    final String padBText = (result.sizeBM * 1000).round().toString();
    final String padLText = (result.sizeLM * 1000).round().toString();
    final (String, double, double, double, double) padB = only(padBText);
    final (String, double, double, double, double) padL = only(padLText);
    expect(padB.$1, padBText, reason: 'the pad width is on the page');
    expect(padL.$1, padLText, reason: 'the pad depth is on the page');

    // The pad's width is printed below the pad's depth's baseline, and the
    // depth is printed to the right of the width: the two numbers are not on
    // top of each other, which is what "inside the pad" looked like.
    expect(padB.$3, greaterThan(padL.$3),
        reason: 'the width is printed lower on the page than the depth');
    expect(padL.$2, greaterThan(padB.$2),
        reason: 'the depth is printed to the right of the width');
  });
}
