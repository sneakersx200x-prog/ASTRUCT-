// The PDF writer's embedded face.
//
// The writer printed the standard-14 face and encoded Latin-1, so a plate whose
// title block carries the project's own Arabic name could not print at all: the
// export refused by name and the set came out as no plates. The face the app
// already ships is embedded now, and this test holds the writer to it: the font
// program is in the file, the page addresses glyphs rather than characters, and
// the map beside the font is what keeps the word extractable.

import 'dart:io';
import 'dart:typed_data';

import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

Prim _word(String text) => Prim.text(
  layer: LayerCatalog.text,
  text: text,
  at: const Pt(20, 20),
  heightMm: 2.5,
);

void main() {
  test('an Arabic word prints when a face is embedded', () {
    final Uint8List ttf = File(
      'assets/fonts/NotoSansArabic-Regular.ttf',
    ).readAsBytesSync();
    final Uint8List bytes = const PdfWriter().write(
      <Prim>[
        _word('\u0645\u0628\u0646\u0649 \u0633\u0643\u0646\u064a '
            '\u0646\u0645\u0648\u0630\u062c\u064a'),
      ],
      const Paper(size: PaperSize.a3),
      title: '\u0645\u0628\u0646\u0649 \u0633\u0643\u0646\u064a '
          '\u0646\u0645\u0648\u0630\u062c\u064a',
      fontTtf: ttf,
      fontName: 'NotoSansArabic',
    );
    final String text = String.fromCharCodes(bytes);
    expect(
      text.contains('/FontFile2'),
      isTrue,
      reason: 'the font program is not in the file',
    );
    expect(
      text.contains('/Identity-H'),
      isTrue,
      reason: 'the page does not address glyphs',
    );
    expect(
      text.contains('/ToUnicode'),
      isTrue,
      reason: 'the word would extract as nothing',
    );
    // The document title is the project's own name, and a Latin-1 string would
    // have dropped it: it goes out as a UTF-16BE string.
    expect(text.contains('/Title <FEFF'), isTrue);
  });
}
