// A `TextStyle(fontFamily: ...)` built from scratch paints every Arabic glyph
// twice, a sub-pixel apart: a paragraph reads as two paragraphs on top of each
// other. The same family list carried by the theme's own style draws it once.
// Measured side by side at device pixel ratios 1, 2 and 3, at sizes 10.5, 14
// and 16, at weights w400 and w500, and with the fallback both present and
// absent - see docs/arabic-double-paint.md.
//
// The guard is a baseline, not a wall: the app has hundreds of these sites and
// they belong to the files that own them, not to whoever noticed first. A new
// one turns this red, which is the point - the way to write type in this app is
// `Theme.of(context).textTheme.bodyMedium!.copyWith(...)`, and the baseline
// only ever gets smaller.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The line numbers of every `TextStyle(` in [src] that sets `fontFamily`
/// itself instead of inheriting it from a theme style.
List<int> fromScratchSites(String src) {
  final sites = <int>[];
  final pattern = RegExp(r'TextStyle\(');
  for (final m in pattern.allMatches(src)) {
    var i = m.end;
    var depth = 1;
    while (i < src.length && depth > 0) {
      if (src[i] == '(') depth++;
      if (src[i] == ')') depth--;
      i++;
    }
    final block = src.substring(m.start, i);
    if (block.contains('fontFamily:') && !block.contains('copyWith')) {
      sites.add('\n'.allMatches(src.substring(0, m.start)).length + 1);
    }
  }
  return sites;
}

/// The `TextStyle(` at [start] in [src], as source text, balanced to its `)`.
String _blockAt(String src, int start) {
  var i = src.indexOf('(', start);
  var depth = 0;
  final from = i;
  while (i < src.length) {
    if (src[i] == '(') depth++;
    if (src[i] == ')') {
      depth--;
      if (depth == 0) return src.substring(from, i + 1);
    }
    i++;
  }
  return src.substring(from);
}

/// True when a `TextStyle(...)` block leaves the face to whoever reads it:
/// no family of its own, and no `copyWith` of a style that has one.
bool _faceless(String block) =>
    block.contains('TextStyle(') &&
    !block.contains('fontFamily:') &&
    !block.contains('copyWith');

/// Every style that *replaces* the inherited one and names no family.
///
/// A style handed to `Text(style:)` merges with the `DefaultTextStyle` above
/// it and inherits the theme's face, so the hundreds of those in this app are
/// fine. `DefaultTextStyle` and `AnimatedDefaultTextStyle` do not merge: they
/// replace. A style built from scratch there with no family takes the app's
/// face away from everything under it, which on a phone is Roboto instead of
/// Manrope and in a golden is one filled box per glyph - the tab strip of
/// every sheet screen was drawn that way until `SheetTabs._style` asked the
/// theme for its face. This is the shape the family baseline cannot see: it
/// counts styles with a family of their own, and this defect is a style with
/// none.
List<String> replacingStylesWithNoFace(String path, String src) {
  final out = <String>[];
  final site = RegExp(r'(Animated)?DefaultTextStyle\(');
  for (final m in site.allMatches(src)) {
    final block = _blockAt(src, m.start);
    final style = RegExp(r'style:\s*([^,]+(?:\([^)]*\))?[^,]*)').firstMatch(block);
    if (style == null) continue;
    final expr = style.group(1)!;
    var text = expr;
    if (!expr.contains('TextStyle(')) {
      // `style: _style(context, i)` - read the helper's own return.
      final name = RegExp(r'([A-Za-z_]\w*)\s*\(').firstMatch(expr)?.group(1);
      if (name == null) continue;
      final def = RegExp('TextStyle\\s+$name\\s*\\(').firstMatch(src);
      if (def == null) continue;
      final at = src.indexOf('TextStyle(', def.start);
      if (at < 0) continue;
      text = _blockAt(src, at);
    }
    if (_faceless(text)) {
      out.add('$path:${'\n'.allMatches(src.substring(0, m.start)).length + 1}');
    }
  }
  return out;
}


/// The widgets whose `style:` reaches text that inherits nothing.
///
/// `Text(style:)` merges with the DefaultTextStyle above it, so a style with no
/// family still draws in the theme's face. These do not merge: a TextPainter is
/// handed a style and has no ancestor, a RichText is drawn with the style it is
/// given, and a DropdownButton hands its `style` to its items as a
/// DefaultTextStyle, replacing theirs. A style with no family in any of them
/// draws in the platform default - Roboto on a phone, one filled box per glyph
/// in a golden. Found one at a time: the tab strip, then DrawingInk's level
/// painter, then the joint picker on the free-truss screen.
const _replacing = [
  ('TextPainter(', 'style:'),
  ('RichText(', 'style:'),
  ('DropdownButton<', 'style:'),
];

/// Every site of a widget in [_replacing] handed a style with no face.
List<String> sitesThatInheritNothing(String path, String src) {
  final out = <String>[];
  for (final (open, styleKey) in _replacing) {
    for (final m in open.allMatches(src)) {
      final block = _blockAt(src, m.start);
      final style = RegExp('$styleKey\\s*([^,]+(?:\\([^)]*\\))?)')
          .firstMatch(block);
      if (style == null) continue;
      var text = style.group(1)!;
      if (!text.contains('TextStyle(')) {
        final name = RegExp(r'([A-Za-z_]\w*)\s*\(').firstMatch(text)?.group(1);
        if (name == null) continue;
        final def = RegExp('TextStyle\\s+$name\\s*\\(').firstMatch(src);
        if (def == null) continue;
        final at = src.indexOf('TextStyle(', def.start);
        if (at < 0) continue;
        text = _blockAt(src, at);
      }
      if (_faceless(text)) {
        out.add('$path:${'\n'.allMatches(src.substring(0, m.start)).length + 1}'
            ' ($open)');
      }
    }
  }
  return out;
}

void main() {
  test('no new TextStyle is built from scratch with its own fontFamily', () {
    final baseline = <String, int>{};
    for (final line in File('tool/textstyle-from-scratch-baseline.txt')
        .readAsLinesSync()) {
      if (line.trim().isEmpty || line.trim().startsWith('#')) continue;
      final parts = line.trim().split(RegExp(r'\s+'));
      baseline[parts.first] = int.parse(parts.last);
    }
    expect(baseline, isNotEmpty, reason: 'the baseline file is missing');

    final found = <String, int>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final n = fromScratchSites(f.readAsStringSync()).length;
      if (n > 0) found[f.path] = n;
    }

    final grew = <String>[];
    for (final entry in found.entries) {
      final was = baseline[entry.key] ?? 0;
      if (entry.value > was) {
        grew.add('${entry.key}: ${entry.value} now, $was in the baseline');
      }
    }
    expect(
      grew,
      isEmpty,
      reason: 'These files build a TextStyle from scratch with its own '
          'fontFamily, which draws Arabic twice. Use the theme\'s style and '
          'copyWith instead of constructing one:\n${grew.join('\n')}',
    );

    // And the other direction: a site fixed stays fixed. A baseline that keeps
    // its old numbers after the code shrank is a baseline nobody maintains.
    final stale = <String>[];
    for (final entry in baseline.entries) {
      final now = found[entry.key] ?? 0;
      if (now < entry.value) {
        stale.add('${entry.key}: ${entry.value} in the baseline, $now now');
      }
    }
    expect(
      stale,
      isEmpty,
      reason: 'The baseline is behind the code. Lower these counts:\n'
          '${stale.join('\n')}',
    );
  });

  test('no DefaultTextStyle replaces the inherited face with a faceless one', () {
    final found = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      found.addAll(replacingStylesWithNoFace(f.path, f.readAsStringSync()));
    }
    expect(
      found,
      isEmpty,
      reason: 'These build a TextStyle with no fontFamily and hand it to a '
          'DefaultTextStyle, which replaces the face instead of inheriting '
          'it: Roboto on a phone, filled boxes in a golden. Ask the theme: '
          'Theme.of(context).textTheme.labelSmall, or copyWith a style that '
          'has one.\n${found.join('\n')}',
    );
  });

  test('no new widget that inherits nothing is handed a style with no face', () {
    final baseline = <String, int>{};
    for (final line in File('tool/textstyle-inherits-nothing-baseline.txt')
        .readAsLinesSync()) {
      if (line.trim().isEmpty || line.trim().startsWith('#')) continue;
      final parts = line.trim().split(RegExp(r'\s+'));
      baseline[parts.first] = int.parse(parts.last);
    }
    final found = <String, int>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final n = sitesThatInheritNothing(f.path, f.readAsStringSync()).length;
      if (n > 0) found[f.path] = n;
    }
    final grew = <String>[];
    for (final e in found.entries) {
      if (e.value > (baseline[e.key] ?? 0)) {
        grew.add('${e.key}: ${e.value} now, ${baseline[e.key] ?? 0} in the baseline');
      }
    }
    expect(
      grew,
      isEmpty,
      reason: 'These hand a TextStyle with no fontFamily to something that '
          'cannot inherit one - a TextPainter, a RichText, a DropdownButton. It '
          'draws in the platform default: Roboto on a phone, filled boxes in a '
          'golden.\n${grew.join('\n')}',
    );
    final stale = <String>[];
    for (final e in baseline.entries) {
      final now = found[e.key] ?? 0;
      if (now < e.value) stale.add('${e.key}: ${e.value} in the baseline, $now now');
    }
    expect(stale, isEmpty,
        reason: 'The baseline is behind the code. Lower these counts:\n'
            '${stale.join('\n')}');
  });
}
