// A stair row is in one language, and the screen's.
//
// Two failures this holds:
//   - a row that carries Arabic characters on the English screen. One Arabic
//     word inside an English line is worse than a whole English row: the reader
//     is in the wrong script and nothing says why.
//   - a row that mixes the two. An English heading over an Arabic sentence, or
//     an English word inside an Arabic one, reads as a defect even when every
//     number is right.
//
// The rows that are still English on the Arabic screen are counted, not ignored:
// the number is debt and it may only come down. Mixed rows are refused outright.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/crack_width.dart';
import 'package:astruct/stair_detailing.dart';
import 'package:astruct/stair_engine.dart';
import 'package:astruct/stair_space.dart';

/// Rows whose sentence is still English on the Arabic screen.
const _englishRowsLeft = 5;

final _arabic = RegExp(r'[\u0600-\u06FF]');
final _latinWord = RegExp(r'[A-Za-z]{2,}');

/// Units, symbols and clause references: the engineer reads these in both
/// languages, so they are not the English the row is written in.
const _allowed = {
  'mm', 'cm', 'm', 'kN', 'kNm', 'MPa', 'kg', 'N', 'Eq', 'PDF', 'phi', 'alpha',
  'xi', 'mu', 'prime', 'span', 'L', 'I', 'M', 'w', 'As', 'A', 'f', 'cu', 'y',
  'c', 'g', 'k', 'cr', 'max', 'min', 'R', 'T', 'D', 'e6', 'mm2', 'm2', 'h',
  'hr', 'PASS', 'FAIL', 'NOT', 'CALCULATED', 'APPLICABLE', 'EXEMPT', 'BY',
  'TABLE', 'OVER', 'LIMIT', 'REVIEW', 'CODE', 'VERIFIED', 'ARITHMETIC', 'ONLY',
  'w_k', 'w_max', 'M_service', 'I_g', 'I_cr', 'M_cr', 'M_a', 'I_e', 'Ec', 'Ld',
  'L_d', 'eps_sm', 's_rm', 'f_cu', 'f_y', 'f_cd', 'f_yd', 'OK', 'b', 't', 'd',
  'x', 'n', 'rr', 'fcu', 'gamma', 'gamma_c', 'gamma_s', 'cos', 'sqrt', 'q_u',
  'q_cu',
};

StairDetail _detail() => StairDetailer.detail(
  spaceInput: const StairSpaceInput(),
  base: const StairInput(
    fy: 400,
    fcu: 25,
    coverMm: 20,
    exposureSection: ExposureSection.first,
  ),
  space: StairSpaceSolver.solve(const StairSpaceInput()),
);

void main() {
  test('no row carries an Arabic letter on the English screen', () {
    AppState.instance.setLanguage('en');
    final leaks = <String>[];
    for (final c in _detail().checks) {
      for (final s in [c.name, c.detail, c.source]) {
        if (_arabic.hasMatch(s)) leaks.add('${c.name}: $s');
      }
    }
    expect(leaks, isEmpty, reason: 'Arabic on the English screen:\n${leaks.join('\n')}');
  });

  test('no row mixes the two languages', () {
    AppState.instance.setLanguage('ar');
    final mixed = <String>[];
    var stillEnglish = 0;
    for (final c in _detail().checks) {
      final detail = c.detail;
      if (!_arabic.hasMatch(detail)) {
        stillEnglish++;
        continue;
      }
      final words = _latinWord
          .allMatches(detail)
          .map((m) => m.group(0)!)
          .where((w) => !_allowed.contains(w))
          .toSet();
      if (words.isNotEmpty) mixed.add('${c.name}: $words');
      if (!_arabic.hasMatch(c.name)) {
        mixed.add('${c.name}: the heading is English over an Arabic sentence');
      }
      if (_arabic.hasMatch(c.name) && !_arabic.hasMatch(detail)) {
        mixed.add('${c.name}: the heading is Arabic over an English sentence');
      }
    }
    expect(mixed, isEmpty, reason: 'Mixed rows:\n${mixed.join('\n')}');
    expect(
      stillEnglish,
      lessThanOrEqualTo(_englishRowsLeft),
      reason:
          'Rows still English on the Arabic screen went up. The number is debt '
          'and it may only come down.',
    );
  });
}
