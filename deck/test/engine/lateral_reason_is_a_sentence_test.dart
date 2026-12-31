// The reason the dashboard prints when there is no lateral case to read.
//
// `lateralCasesOf` built the sentence and the screen printed it as it stood, so
// an Arabic dashboard carried "the seismic page has no input for this project"
// in English under an Arabic row title. The dictionary held the sentence the
// whole time - the reason was never asked for it.
//
// The check is the language of the string, not its wording: a reason with no
// Arabic letter in it is a sentence the page cannot print for this reader.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

void main() {
  final RegExp arabic = RegExp('[\u0621-\u064A]');

  setUp(() => useLanguageForSession('ar'));
  tearDown(clearLanguageOverride);

  test('a project with no seismic input gives its reason in the page language',
      () {
    final LateralCases cases =
        lateralCasesOf(Project(name: 'P', modules: <String, Map<String, dynamic>>{}));
    expect(cases.reason, isNotNull);
    expect(arabic.hasMatch(cases.reason!), isTrue,
        reason: 'the dashboard prints this sentence under an Arabic row title: '
            '"${cases.reason}"');
  });

  test('no project open gives its reason in the page language', () {
    final LateralCases cases = lateralCasesOf(null);
    expect(cases.reason, isNotNull);
    expect(arabic.hasMatch(cases.reason!), isTrue,
        reason: 'the dashboard prints this sentence: "${cases.reason}"');
  });
}
