import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/l10n.dart';

void main() {
  setUp(() => AppState.instance.setLanguage('ar'));
  tearDown(() => AppState.instance.setLanguage('en'));

  test('a hyphenated number and a signed number are marked, prose is not', () {
    final clause = ltrRefs('بند 4-82 و6-8');
    expect(clause, contains('\u200E4-82\u200E'));
    expect(clause, contains('\u200E6-8\u200E'));
    expect(ltrRefs('-89.0 kN.m بعد'), contains('\u200E-89.0\u200E'));
    expect(ltrRefs('98.9- kN.m قبل'), contains('\u200E98.9-\u200E'));
    expect(ltrRefs('العمق 407 mm'), isNot(contains('\u200E')));
    expect(ltrRefs('بند ٤-٢-٥'), isNot(contains('\u200E')));
  });
}
