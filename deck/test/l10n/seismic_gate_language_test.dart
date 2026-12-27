import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:flutter_test/flutter_test.dart';

/// The gates are keys, so the same refusal reads in either language.
///
/// The engine used to hold the question and the refusal as Arabic sentences:
/// an English deck asked its questions in Arabic and the key table never saw a
/// word of them. Each gate now carries a key and the sentence is read in the
/// reader's language, at the point the gate is built.
void main() {
  _vertical();
  setUp(clearLanguageOverride);
  tearDown(clearLanguageOverride);

  List<String> messages() {
    final SeismicReport report = SeismicActions.run(const SeismicInput());
    return report.gates.map((SeismicGate g) => g.message).toList();
  }

  List<String> questions() {
    final SeismicReport report = SeismicActions.run(const SeismicInput());
    return report.gates.map((SeismicGate g) => g.printed).toList();
  }

  test('an empty input asks its questions in English', () {
    useLanguageForSession('en');
    final List<String> asked = questions();
    expect(asked, isNotEmpty);
    expect(asked, contains('Soil class'));
    for (final String q in asked) {
      expect(q, isNot(contains('فئة التربة')));
    }
  });

  test('the same input asks them in Arabic', () {
    useLanguageForSession('ar');
    final List<String> asked = questions();
    expect(asked, contains('فئة التربة'));
    expect(asked, contains('النظام الإنشائي'));
  });

  test('the refusal sentence follows the language too', () {
    useLanguageForSession('en');
    expect(messages().first, contains('missing input'));
    useLanguageForSession('ar');
    expect(messages().first, contains('مُدخل ناقص'));
  });
}

/// The vertical-component gate holds a case and its numbers, and reads its
/// sentence in the reader's language.
void _vertical() {
  test('the vertical gate reads its reason in both languages', () {
    useLanguageForSession('en');
    final VerticalGate en = SeismicActions.verticalGate(longestSpanM: 22.0);
    expect(en.reason, contains('20.0 m'));
    expect(en.reason, contains('the span is 22.0 m'));

    useLanguageForSession('ar');
    final VerticalGate ar = SeismicActions.verticalGate(longestSpanM: 22.0);
    expect(ar.reason, contains('البحر'));
    expect(ar.reason, contains('٢٢٫٠'), reason: 'the number is written in Arabic digits too');
  });
}
