// The printed sheet carries the drawing's symbols, not a box and not a refusal.
//
// The PDF writer prints the standard-14 face and encodes Latin-1. A phi - the
// diameter sign on every bar and pile callout - is outside it, and the writer
// used to refuse the whole sheet by name. One table at the encoding boundary
// answers it: the generators keep writing phi, and the paper prints the
// slashed o, which is the same symbol in this encoding.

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
  test('a phi on the drawing prints, and prints as the diameter sign', () {
    final Uint8List bytes = const PdfWriter().write(
      <Prim>[_word('1 \u00d7 \u03c6 600')],
      const Paper(size: PaperSize.a3),
    );
    expect(bytes, isNotEmpty);
    // The stream is Latin-1: the slashed o (0xF8) is there and the phi is not.
    final String text = String.fromCharCodes(bytes);
    expect(text.contains('\u00f8'), isTrue,
        reason: 'the printed sheet carries no diameter sign at all');
    expect(text.contains('\u03c6'), isFalse,
        reason: 'a phi reached a Latin-1 stream');
  });

  test('the table is one place, and it answers the dashes too', () {
    expect(printableText('5\u20136'), '5-6');
    expect(printableText('\u03c620'), '\u00f820');
    // A character the table does not answer is still refused, by name: a box
    // on a structural sheet is worse than a refusal, because it is measured.
    expect(
      () => const PdfWriter().write(
        <Prim>[_word('\u0627\u0644\u062e\u0627\u0632\u0648\u0642')],
        const Paper(size: PaperSize.a3),
      ),
      throwsA(isA<UnsupportedError>()),
    );
  });
}
