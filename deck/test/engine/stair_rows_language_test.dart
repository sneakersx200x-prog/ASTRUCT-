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
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

/// Rows whose sentence is still English on the Arabic screen.
/// Zero: every row on the Arabic screen is written in Arabic. The number may not
/// go up - a row added in English fails this, and that is the point.
const _englishRowsLeft = 0;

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

StairDetail _detail({StairInput? base}) => StairDetailer.detail(
  spaceInput: const StairSpaceInput(),
  base:
      base ??
      const StairInput(landingSupport: LandingSupport.beam, 
        fy: 400,
        fcu: 25,
        coverMm: 20,
        exposureSection: ExposureSection.first,
      ),
  space: StairSpaceSolver.solve(
        const StairSpaceInput(),
        project: stairProjectAtStoreyHeightMm(3000),
      ),
);

/// The stairs the guard reads. The first is the one the screen opens on; the
/// second states a drop, a support width and the sustained share, because the
/// rows those inputs add are rows no default stair ever shows - and a row that
/// is only half a language is a defect whether or not today's stair reaches it.
final _stairs = <String, StairInput?>{
  'the opening stair': null,
  'a stair with a drop and a support': const StairInput(landingSupport: LandingSupport.beam, 
    fy: 400,
    fcu: 30,
    coverMm: 20,
    exposureSection: ExposureSection.first,
    supportWidthMm: 250,
    dropMm: 450,
    liveSustainedShare: 0.3,
  ),
  'a stair whose drop is too short': const StairInput(landingSupport: LandingSupport.beam, 
    fy: 400,
    fcu: 25,
    coverMm: 25,
    exposureSection: ExposureSection.first,
    dropMm: 300,
  ),
  'a stair whose lap passes': const StairInput(landingSupport: LandingSupport.beam, 
    fy: 400,
    fcu: 25,
    coverMm: 20,
    exposureSection: ExposureSection.first,
    lapLengthMm: 600,
    lapCentresMm: 800,
  ),
  'a stair whose lap is too close': const StairInput(landingSupport: LandingSupport.beam, 
    fy: 400,
    fcu: 25,
    coverMm: 20,
    exposureSection: ExposureSection.first,
    lapLengthMm: 600,
    lapCentresMm: 700,
  ),
};

void main() {
  test('no row carries an Arabic letter on the English screen', () {
    useLanguageForSession('en');
    final leaks = <String>[];
    for (final entry in _stairs.entries) {
      for (final c in _detail(base: entry.value).checks) {
        for (final s in [c.name, c.detail, c.source]) {
          if (_arabic.hasMatch(s)) leaks.add('${entry.key} / ${c.name}: $s');
        }
      }
    }
    expect(leaks, isEmpty, reason: 'Arabic on the English screen:\n${leaks.join('\n')}');
  });

  test('no row mixes the two languages', () {
    useLanguageForSession('ar');
    final mixed = <String>[];
    var stillEnglish = 0;
    for (final entry in _stairs.entries)
    for (final c in _detail(base: entry.value).checks) {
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
