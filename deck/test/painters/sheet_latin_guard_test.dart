// No sheet in an Arabic session prints an English sentence.
//
// The dictionary translates word by word, and a sentence the dictionary does
// not hold came out half English: "S2 1576 · L/4 = 1261 EACH SIDE OF THE
// SUPPORT" printed as "EACH SIDE من SUPPORT", and a contractor reading the
// sheet takes a broken sentence for a translation. The sentences the stair
// engine writes are keys now - the numbers travel as numbers - and this is the
// guard that keeps the next one from going out in English.
//
// A mark is not a word: S1, S2, Ld, Ø, mm, DXF are printed as they are in both
// languages, and the guard leaves them alone.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/drawing_words.dart';

/// A word that is a mark, printed the same in both languages.
final RegExp _mark = RegExp(r'^(S\d+[A-Z]?|S\d+[A-Z]?\d*|Ld|DXF|As|phi|mm|m)$');

StairSheets? _sheets(StairSpaceInput space, LandingSupport support) {
  final Project p = Project(
    name: 'guard',
    modules: <String, Map<String, dynamic>>{
      'model': <String, dynamic>{'storeyHeightM': 3.0},
    },
  );
  final StairDetail d = StairDetailer.detail(
    spaceInput: space,
    base: StairInput(landingSupport: support, fy: 400, fcu: 25, coverMm: 20),
    space: StairSpaceSolver.solve(space, project: p),
  );
  // A bay the engine refuses draws nothing, and a refusal is not a sentence
  // on a sheet: the guard reads the sheets that exist.
  if (d.refused) return null;
  return StairDrawing.sheets(d);
}

void main() {
  test('every sentence on the stair sheet is Arabic in an Arabic session', () {
    useLanguageForSession('ar');
    final List<String> bad = <String>[];
    // A test that walks no sheet proves nothing: the count is asserted below.
    int read = 0;
    for (final StairSpaceInput space in <StairSpaceInput>[
      const StairSpaceInput(),
      const StairSpaceInput(openingLengthMm: 4200, openingWidthMm: 2400),
      const StairSpaceInput(openingLengthMm: 2800, openingWidthMm: 2200),
    ]) {
      for (final LandingSupport support in LandingSupport.values) {
        final StairSheets? sheets = _sheets(space, support);
        if (sheets == null) continue;
        for (final StairView v in sheets.all) {
          for (final String text in <String>[
            ...v.texts.map((SheetText t) => t.text),
            ...v.dims.map((SheetDim d) => d.text),
            v.title,
            v.note,
          ]) {
            read++;
            final String shown = drawingText(text);
            for (final RegExpMatch m in RegExp(r'[A-Za-z]{3,}').allMatches(shown)) {
              if (_mark.hasMatch(m.group(0)!)) continue;
              bad.add('${v.title}: "$text" -> "$shown"');
              break;
            }
          }
        }
      }
    }
    expect(read, greaterThan(100),
        reason: 'the guard read $read strings; a sheet it never read is a '
            'sentence it never checked');
    expect(
      bad,
      isEmpty,
      reason: 'a sentence on the sheet is still English in an Arabic session:\n'
          '${bad.take(20).join('\n')}',
    );
    clearLanguageOverride();
  });
}
