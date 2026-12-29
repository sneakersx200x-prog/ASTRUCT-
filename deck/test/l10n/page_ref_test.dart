// The page number, and the two things a golden taught about it.
//
// The clause row read «…البند ٩ من 6-2-1-2-3» over «ECP 203-2025 6-2-1-2-3 item
// 9, ص. 6-7», and the page printed 7-6. Two facts came out of a probe on the
// real fonts, and both are locked here:
//
//   1. An isolate round the whole citation does not help: «ص. 6-7» inside one
//      isolate still prints 7-6, because the Arabic «ص.» carries its own
//      direction and reorders the digits beside it. The isolate goes round the
//      digits.
//   2. The auto-isolator only matches Latin runs, so a page written in
//      Arabic-Indic digits was never isolated at all - and a page number is an
//      address in a book printed in Latin digits, so it must not be written in
//      Arabic-Indic ones in the first place.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

Future<void> _loadFonts() async {
  for (final MapEntry<String, String> f in <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
  }.entries) {
    final FontLoader loader = FontLoader(f.key);
    final Uint8List bytes = File(f.value).readAsBytesSync();
    loader.addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

void main() {
  test('the page keeps the book digits, and the isolate goes round them', () {
    useLanguageForSession('ar');
    expect(pageRef('6-7'), 'ص.\u20666-7\u2069');
    expect(pageRef('٦-٧'), 'ص.\u20666-7\u2069',
        reason: 'a page addressed in Arabic-Indic digits is addressed wrong');
    expect(pageRef('ص.٦-٧'), 'ص.\u20666-7\u2069',
        reason: 'the prefix the guides carry is stripped, not doubled');
    expect(pageRef('p.4-72'), 'ص.\u20664-72\u2069');
    // The page is a number, never a number with a dash in front of it. A
    // citation that came through with a stray separator printed a sheet as
    // «ص.-6-73», and the golden caught it before any test did.
    expect(pageRef('6-73'), 'ص.\u20666-73\u2069');
    expect(pageRef('-6-73'), 'ص.\u20666-73\u2069',
        reason: 'a leading separator is not part of the address');
    expect(pageRef(' -6-73 '), 'ص.\u20666-73\u2069');
    useLanguageForSession('en');
    expect(pageRef('6-7'), 'p.6-7');
    expect(pageRef('ص.٦-٧'), 'p.6-7',
        reason: 'the English page is the same page');
  });

  testWidgets('how a page reads in an Arabic paragraph: the cases, drawn',
      (WidgetTester tester) async {
    await _loadFonts();
    useLanguageForSession('ar');
    await tester.binding.setSurfaceSize(const Size(390, 300));
    const TextStyle style = TextStyle(
      color: Colors.white,
      fontSize: 18,
      fontFamily: 'IBM Plex Sans Arabic',
    );
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: const Color(0xFF101010),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('ص. 6-7', style: style),
            const SizedBox(height: 8),
            const Text('\u2066ص. 6-7\u2069', style: style),
            const SizedBox(height: 8),
            const Text('ص. ٦-٧', style: style),
            const SizedBox(height: 8),
            Text(pageRef('6-7'), style: style),
            const SizedBox(height: 8),
            Text(pageRef('٦-٧'), style: style),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(Column).first,
        matchesGoldenFile('goldens/page_ref_bidi.png'));
  }, tags: 'golden');
}
