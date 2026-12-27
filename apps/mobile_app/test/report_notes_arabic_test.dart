// The two long notes the sheets print, in Arabic.
//
// A dictionary entry that nothing draws is a translation nobody reads: the
// coverage test proves the sentence is in the dictionary, and this proves the
// writer asks for it. The notes are printed straight onto the canvas by
// drawString, so the language has to be asked for at the call.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/report_shell.dart';

const _loadsNote =
    'Each line prints its own arithmetic and the parts add up to the total: '
    'the slab figure is already factored, and the wall and the beam self '
    'weight are each multiplied by the dead factor on the row itself. The '
    'shear side is a different slab load, his Q, which reproduces the panel '
    'shear and sizes the stirrups; printing it beside the moment load '
    'without saying so is what made the two look like they should agree.';

const _geometryNote =
    'Geometry limits: Egyptian Building Code 119/2008, art. 100 (the building '
    'code, not ECP 203). Top steel over a support: the moment there is '
    'negative. Ld = 660 mm.';

void main() {
  test('the loads note is Arabic on an Arabic sheet', () {
    final ar = ReportShell.say(DocLang.arabic, _loadsNote);
    // The sheet shapes its own Arabic, so the letters come back in presentation
    // forms and a search for the plain word would fail on a correct page. What
    // the test can say is that the English is gone and Arabic is there.
    expect(ar, isNot(contains('shear side')));
    expect(ar, isNot(_loadsNote));
    expect(RegExp(r'[\u0600-\u06FF\uFB50-\uFEFF]').hasMatch(ar), isTrue);
  });

  test('the geometry note is Arabic, with its numbers in place', () {
    final ar = ReportShell.say(DocLang.arabic, _geometryNote);
    expect(RegExp(r'[\u0600-\u06FF\uFB50-\uFEFF]').hasMatch(ar), isTrue);
    expect(ar, contains('660 mm'));
    expect(ar, isNot(contains('Geometry limits')));
  });

  test('and English on an English sheet', () {
    expect(ReportShell.say(DocLang.english, _loadsNote), _loadsNote);
  });
}
