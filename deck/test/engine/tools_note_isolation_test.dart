import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// The tools tab's description lines are Arabic sentences with Latin runs in
/// them, and every Latin run is isolated.
///
/// This is the failure the guard is for: `مثبتة عند A` printed with the A
/// placed by the paragraph instead of by the sentence, and a span written
/// `6.000` landing on the wrong side of the word beside it. The app's own rule
/// is that a number, a unit or a letter inside an Arabic sentence is wrapped in
/// a left-to-right isolate - `ltrRefs` does it for every `tr()` value, and
/// `trf()` does it again after the slots are filled, because a number the
/// caller passes in is not covered by the lookup.
///
/// The test walks the three lines the card prints and asks what is left when
/// every isolate is taken out: if any Latin letter or digit is still there, that
/// character is bare, and the paragraph - not the sentence - decides where it
/// goes.
void main() {
  String outsideIsolates(String s) =>
      s.replaceAll(RegExp('\u2066[^\u2069]*\u2069'), '');

  final RegExp bare = RegExp('[A-Za-z0-9]');

  test('every Latin run of the description is inside an isolate', () {
    currentLanguage = 'ar';
    final List<String> lines = <String>[
      tr('fixed at A · support at B'),
      trf('span {0} m · load {1} kN/m · EI {2} kN·m²',
          <String>['6.000', '10.000', '30000']),
      trf('each span {0} m · load {1} kN/m · EI {2} kN·m²',
          <String>['6.000', '10.000', '30000']),
      tr('pinned at A · supports at B and C'),
      tr('every station measured from A'),
    ];
    for (final String line in lines) {
      expect(bare.hasMatch(outsideIsolates(line)), isFalse,
          reason: 'a bare Latin run in "$line": the paragraph will place it');
    }
    currentLanguage = 'en';
  });

  test('the numbers the caller passes in are isolated by trf', () {
    currentLanguage = 'ar';
    final String line = trf('span {0} m · load {1} kN/m · EI {2} kN·m²',
        <String>['6.000', '10.000', '30000']);
    for (final String n in <String>['6.000', '10.000', '30000']) {
      expect(RegExp('\u2066[^\u2069]*${RegExp.escape(n)}[^\u2069]*\u2069')
          .hasMatch(line), isTrue, reason: '$n is not inside an isolate');
    }
    currentLanguage = 'en';
  });

  test('an English page gets the sentence with no isolates in it', () {
    currentLanguage = 'en';
    final String line = trf('span {0} m · load {1} kN/m · EI {2} kN·m²',
        <String>['6.000', '10.000', '30000']);
    expect(line.contains('\u2066'), isFalse);
    expect(line.contains('6.000'), isTrue);
  });
}
