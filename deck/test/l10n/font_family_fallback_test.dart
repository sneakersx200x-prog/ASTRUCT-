// A style that names a font and no fallback draws whatever that font has.
//
// The app's own theme names `IBM Plex Sans Arabic` and falls back to `Inter`,
// which is why alpha, beta, gamma, phi and lambda draw on every screen. A
// painter that names a family and no fallback is one font away from a box
// where the engineer expected a safety factor: `γ` in a formula, `β` in a load
// factor. A box is worse than nothing, because nothing says which symbol is
// missing.
//
// Two things are checked, and the second is the one that matters:
//   - how many styles in lib/ name a family and no fallback (a ceiling that
//     only goes down), and
//   - that each family named there actually draws the five letters.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/theme/app_theme.dart';

/// The styles that name a family and no fallback, when this guard was written.
const int _ceiling = 20;

const String _greek = 'αβγφλ';

/// Whether [family], loaded on its own, draws alpha, beta, gamma, phi and
/// lambda as five different glyphs. A missing glyph draws the same notdef box
/// for every letter it is missing, so fewer than four distinct widths is the
/// signature of a box.
bool _drawsGreek(String family) {
  final List<double> widths = <double>[];
  for (final String ch in _greek.split('')) {
    final TextPainter p = TextPainter(
      text: TextSpan(
          text: ch, style: TextStyle(fontSize: 20, fontFamily: family)),
      textDirection: TextDirection.ltr,
    )..layout();
    widths.add(double.parse(p.width.toStringAsFixed(3)));
    p.dispose();
  }
  return widths.toSet().length >= 4;
}

/// Every family a `fontFamily:` line names, as a literal.
Set<String> _familiesNamed() {
  final RegExp line = RegExp(r"fontFamily:\s*'([^']+)'");
  final Set<String> out = <String>{};
  for (final FileSystemEntity e
      in Directory('lib').listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    for (final String l in e.readAsLinesSync()) {
      for (final RegExpMatch m in line.allMatches(l)) {
        out.add(m.group(1)!);
      }
    }
  }
  return out;
}

/// The styles that name a family with no fallback beside it.
/// Whether the line at [i] is a painter constructor passing a family down,
/// rather than a style that draws text.
///
/// `fontFamily: fontFamily,` appears both in a `TextStyle(` and in a
/// `SomePainter(...)` call that hands the family on. The second is not a style:
/// whether that painter carries a fallback is asked where the painter is
/// declared, and answering it here both over-counts and - worse - makes a
/// painter that takes a family and no fallback look handled. `BeamSectionPainter`
/// and `FootingPlanPainter` are exactly that, and this guard was counting their
/// call sites as if they were styles.
///
/// Both conditions are required: the enclosing call ends in `Painter` AND the
/// value is the bare `fontFamily` identifier. A screen that resolves its family
/// from the theme inside a `TextPainter(` is a style and stays counted - a rule
/// keyed on the name alone dropped three of those, and a guard that quietly
/// stops seeing sites is worse than one that over-reports.
bool _insideAPainterCall(List<String> lines, int i) {
  if (!RegExp(r'^\s*fontFamily:\s*fontFamily\s*,\s*$').hasMatch(lines[i])) {
    return false;
  }
  for (var j = i - 1; j >= 0 && j > i - 14; j--) {
    final RegExpMatch? m =
        RegExp(r'([A-Za-z_][A-Za-z0-9_.]*)\s*\(\s*$').firstMatch(lines[j]);
    if (m != null) return m.group(1)!.endsWith('Painter');
  }
  return false;
}

List<String> _withoutFallback() {
  final List<String> out = <String>[];
  for (final FileSystemEntity e
      in Directory('lib').listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    final List<String> lines = e.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      if (!lines[i].contains('fontFamily:')) continue;
      if (lines[i].contains('fontFamilyFallback')) continue;
      if (_insideAPainterCall(lines, i)) continue;
      final String window =
          lines.sublist(i > 6 ? i - 6 : 0, i + 7 > lines.length ? lines.length : i + 7).join('\n');
      if (window.contains('fontFamilyFallback')) continue;
      out.add('${e.path}:${i + 1}');
    }
  }
  return out;
}

Future<void> _loadFonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Noto Sans Arabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
  };
  for (final MapEntry<String, String> f in faces.entries) {
    final File file = File(f.value);
    if (!file.existsSync()) continue;
    final FontLoader loader = FontLoader(f.key);
    loader.addFont(
        Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('no style names a font without a fallback beyond the ceiling',
      (WidgetTester tester) async {
    final List<String> styles = _withoutFallback();
    expect(styles.length, lessThanOrEqualTo(_ceiling),
        reason: 'styles that name a font and no fallback:\n${styles.join('\n')}');
  });

  test('the checker itself flags a font that has no Greek', () async {
    await _loadFonts();
    // Noto Sans Arabic is on disk and has no Greek: if the check below cannot
    // see that, it cannot see anything, and a guard that cannot fail is not a
    // guard. Measured: every one of the five letters comes back 12.000 wide.
    expect(_drawsGreek('Noto Sans Arabic'), isFalse,
        reason: 'the width check cannot tell a font without Greek from one '
            'with it, so the test after this one proves nothing');
  });

  test('the theme fallback holds a font that draws the five letters', () async {
    await _loadFonts();
    // One point of failure under every formula in the app: the theme names
    // IBM Plex Sans Arabic, which has no Greek at all (9.440 for all five
    // letters), and the letters draw because Inter is in the fallback. Take
    // Inter out and every equation on every screen becomes boxes the same day.
    final ThemeData theme = AppTheme.build(Brightness.dark, isAr: true);
    final List<String>? fallback = theme.textTheme.bodyMedium?.fontFamilyFallback;
    expect(fallback, isNotNull,
        reason: 'the theme carries no fontFamilyFallback at all');
    final String? primary = theme.textTheme.bodyMedium?.fontFamily;
    final List<String> stack = <String>[
      if (primary != null) primary,
      ...fallback!,
    ];
    final List<String> draws = <String>[
      for (final String f in stack)
        if (_drawsGreek(f)) f,
    ];
    expect(draws, isNotEmpty,
        reason: 'no font in the theme stack draws αβγφλ: $stack');
  });

  test('every family a no-fallback style names draws the five letters',
      () async {
    await _loadFonts();
    final List<String> tofu = <String>[];
    for (final String family in _familiesNamed()) {
      final List<double> widths = <double>[];
      for (final String ch in _greek.split('')) {
        final TextPainter p = TextPainter(
          text: TextSpan(
            text: ch,
            style: TextStyle(fontSize: 20, fontFamily: family),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        widths.add(p.width);
        p.dispose();
      }
      // A missing glyph draws the same notdef box for every letter it is
      // missing, so five letters with fewer than four distinct widths means
      // boxes - the case this guard exists for.
      final int distinct = widths.toSet().length;
      if (distinct < 4) tofu.add('$family -> widths $widths');
    }
    expect(tofu, isEmpty,
        reason: 'a family named in lib/ does not draw αβγφλ:\n${tofu.join('\n')}');
  });
}
