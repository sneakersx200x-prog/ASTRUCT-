// The claim in `lib/theme/text.dart`, measured in bytes.
//
// `ts()` says, in its own header: "the four Arabic weights are four files in the
// pubspec, and Inter is one variable file whose wght axis the engine sets, so
// w500/w600/w700 are a heavier face and not the 400 face drawn again.
// test/guards/font_weights_test.dart measures both". Until this file existed
// that sentence named a test that was not in the tree, which is the same defect
// as a screen that is written and not routed: a claim with nothing behind it.
//
// The three things it claims, and how each one is measured here:
//
//   * Inter is ONE asset. Not four copies of one file under four weights: the
//     pubspec carries a single `- asset:` line for the family with no `weight:`
//     under it. A second copy is 400 KB in the APK and a family that answers to
//     a name nobody sets.
//   * That one file is the variable one, and it carries a `wght` axis. A static
//     face drawn at w400 for every weight is exactly the failure this is about,
//     and it looks identical from Dart: `fontWeight` is set either way. So the
//     measurement is in the file's bytes - a variable font has an `fvar` table
//     and an axis record tagged `wght`, and a static instance has neither.
//   * The Arabic family is four files, one per weight, and they are four
//     different files. IBM Plex Sans Arabic ships statics and no axes, so the
//     only thing that makes w700 heavier than w400 is that it is a different
//     file; a copy of the 400 face saved four times would satisfy the pubspec
//     and draw one weight.
//
// What this file does not do: it does not measure that a weight above the
// family's heaviest face draws the heaviest face. That is a property of the text
// engine, not of the tree, and the pubspec's own note says w800 is asked for in
// seven places against a family that stops at Bold. What it does hold is that
// every weight the app asks for is either declared, or above the heaviest
// declared one - a weight the family skips in the middle would be drawn at 400
// with nothing saying so.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One `- family:` block from the pubspec's `fonts:` section.
class _Family {
  _Family(this.name);

  final String name;

  /// The asset paths in the order the pubspec lists them.
  final List<String> assets = <String>[];

  /// The `weight:` under each asset, parallel to [assets]. Null when the asset
  /// carries no weight, which is how a variable file is declared.
  final List<int?> weights = <int?>[];

  @override
  String toString() => '$name: $assets $weights';
}

/// The `fonts:` section of the pubspec, read line by line.
///
/// The tree has no yaml package in its test dependencies and this is four lines
/// of structure: a family, its assets, and a weight under an asset. The parse
/// fails loudly rather than silently returning nothing, because a guard that
/// measures an empty list passes for the wrong reason.
List<_Family> _families(String pubspec) {
  final List<String> lines = pubspec.split('\n');
  final List<_Family> out = <_Family>[];
  _Family? current;
  bool inFonts = false;
  for (final String raw in lines) {
    final String line = raw.split('#').first;
    if (line.trim().isEmpty) continue;
    final int indent = line.length - line.trimLeft().length;
    final String t = line.trim();
    if (indent == 2 && t == 'fonts:') {
      inFonts = true;
      continue;
    }
    // Any other key at the section's own indent ends the fonts block.
    if (inFonts && indent <= 2 && t.endsWith(':') && t != 'fonts:') break;
    if (!inFonts) continue;
    final RegExpMatch? family = RegExp(r'^-\s+family:\s*(.+)$').firstMatch(t);
    if (family != null) {
      current = _Family(family.group(1)!.trim());
      out.add(current);
      continue;
    }
    final RegExpMatch? asset = RegExp(r'^-\s+asset:\s*(\S+)$').firstMatch(t);
    if (asset != null && current != null) {
      current.assets.add(asset.group(1)!);
      current.weights.add(null);
      continue;
    }
    final RegExpMatch? weight = RegExp(r'^weight:\s*(\d+)$').firstMatch(t);
    if (weight != null && current != null && current.assets.isNotEmpty) {
      current.weights[current.weights.length - 1] = int.parse(weight.group(1)!);
    }
  }
  return out;
}

_Family _only(List<_Family> families, String name) {
  final List<_Family> found =
      families.where((_Family f) => f.name == name).toList();
  expect(found, hasLength(1),
      reason: 'the pubspec declares ${found.length} font families called '
          '"$name"; the theme names one and this guard measures that one. '
          'Families found: ${families.map((_Family f) => f.name).join(', ')}');
  return found.single;
}

/// True when [needle]'s bytes appear in [haystack], in order and together.
bool _has(List<int> haystack, String needle) {
  final List<int> bytes = needle.codeUnits;
  for (int i = 0; i + bytes.length <= haystack.length; i++) {
    bool same = true;
    for (int j = 0; j < bytes.length; j++) {
      if (haystack[i + j] != bytes[j]) {
        same = false;
        break;
      }
    }
    if (same) return true;
  }
  return false;
}

void main() {
  final List<_Family> families = _families(File('pubspec.yaml').readAsStringSync());

  test('the pubspec parse finds the two families the theme names', () {
    // A parse that found nothing would make every test below pass over an empty
    // list, which is the one way a guard of this shape fails silently.
    expect(families, isNotEmpty, reason: 'no font family read from pubspec.yaml');
    expect(families.map((_Family f) => f.name),
        containsAll(<String>['Inter', 'IBM Plex Sans Arabic']));
  });

  test('Inter is one asset, declared without a weight', () {
    final _Family inter = _only(families, 'Inter');
    expect(inter.assets, hasLength(1),
        reason: 'Inter is ${inter.assets.length} assets. The family is one '
            'variable file: a second asset is a copy of it in the APK, and '
            'the weights it already carries are not copies.');
    expect(inter.weights.single, isNull,
        reason: 'the single Inter asset carries a weight, so it is a static '
            'instance of one weight. The theme asks for w400 through w800 and '
            'gets all of them from the axis of the variable file.');
  });

  test('the Inter file is the variable one: it has an fvar table and a wght axis',
      () {
    final _Family inter = _only(families, 'Inter');
    final File file = File(inter.assets.single);
    expect(file.existsSync(), isTrue,
        reason: '${inter.assets.single} is declared in the pubspec and is not '
            'in the tree: the app draws its English in a fallback face and '
            'nothing says so.');
    final List<int> bytes = file.readAsBytesSync();
    expect(bytes.length, greaterThan(100 * 1024),
        reason: '${inter.assets.single} is ${bytes.length} bytes, which is too '
            'small to be the bundled variable face.');
    // `fvar` is the variation table and `wght` is the axis record's tag. Both
    // live in the file's directory and table data; a static instance has no
    // `fvar` at all, which is the whole difference this test is about.
    expect(_has(bytes, 'fvar'), isTrue,
        reason: '${inter.assets.single} carries no fvar table, so it is a '
            'static face and not the variable one: every weight the theme asks '
            'for is this one file drawn again, which is the defect the header '
            'of lib/theme/text.dart says is measured.');
    expect(_has(bytes, 'wght'), isTrue,
        reason: '${inter.assets.single} has no wght axis record, so the weight '
            'the style asks for is not a value the engine can set.');
  });

  test('the Arabic family is four files, one per weight, and four different files',
      () {
    final _Family arabic = _only(families, 'IBM Plex Sans Arabic');
    expect(arabic.assets, hasLength(4),
        reason: 'IBM Plex Sans Arabic is ${arabic.assets.length} assets. The '
            'family has no variable file, so one asset per weight is the only '
            'thing that makes w700 heavier than w400.');
    expect(arabic.weights, <int?>[400, 500, 600, 700],
        reason: 'the declared weights are ${arabic.weights.join(', ')} and the '
            'theme asks for 400, 500, 600 and 700. A weight declared here that '
            'nothing asks for is a file in the APK; a weight asked for and not '
            'declared is drawn at the nearest one, silently.');

    final Map<String, List<int>> bytes = <String, List<int>>{};
    for (int i = 0; i < arabic.assets.length; i++) {
      final File file = File(arabic.assets[i]);
      expect(file.existsSync(), isTrue,
          reason: '${arabic.assets[i]} is declared and is not in the tree.');
      final List<int> b = file.readAsBytesSync();
      expect(b.length, greaterThan(100 * 1024),
          reason: '${arabic.assets[i]} is ${b.length} bytes, too small to be a '
              'bundled face.');
      bytes[arabic.assets[i]] = b;
    }

    // Four paths, four contents. The defect this catches is the cheap one: the
    // 400 face saved under the three other names, which satisfies every line of
    // the pubspec and draws one weight.
    for (int i = 0; i < arabic.assets.length; i++) {
      for (int j = i + 1; j < arabic.assets.length; j++) {
        final List<int> a = bytes[arabic.assets[i]]!;
        final List<int> b = bytes[arabic.assets[j]]!;
        bool same = a.length == b.length;
        if (same) {
          for (int k = 0; k < a.length; k++) {
            if (a[k] != b[k]) {
              same = false;
              break;
            }
          }
        }
        expect(same, isFalse,
            reason: '${arabic.assets[i]} and ${arabic.assets[j]} are the same '
                'bytes: one face saved twice. The two weights would draw '
                'identically and the pubspec would still read as four.');
      }
    }

    // A static family, which is what the pubspec says this one is: no axis.
    for (final String asset in arabic.assets) {
      expect(_has(bytes[asset]!, 'fvar'), isFalse,
          reason: '$asset carries an fvar table, so this family has a variable '
              'file now. That is good news and a stale pubspec: the four '
              'statics are no longer the reason w700 is heavier than w400, and '
              'the note above them should say so.');
    }
  });

  test('every weight the app asks for is declared, or above the heaviest declared',
      () {
    final _Family arabic = _only(families, 'IBM Plex Sans Arabic');
    final Set<int> declared =
        arabic.weights.whereType<int>().toSet();
    final int heaviest = declared.reduce((int a, int b) => a > b ? a : b);

    final Set<int> asked = <int>{};
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      for (final RegExpMatch m
          in RegExp(r'FontWeight\.w(\d{3})').allMatches(e.readAsStringSync())) {
        asked.add(int.parse(m.group(1)!));
      }
    }
    expect(asked, isNotEmpty,
        reason: 'no FontWeight was found in lib/, so this test measured '
            'nothing: the scan is broken, not the tree.');

    final List<int> sortedAsked = asked.toList()..sort();
    final List<int> gaps = <int>[
      for (final int w in sortedAsked)
        if (w <= heaviest && !declared.contains(w)) w,
    ];
    expect(gaps, isEmpty,
        reason: 'the app asks for ${gaps.join(', ')}, which this family does '
            'not declare and which is below its heaviest face ($heaviest). '
            'The engine draws the nearest declared weight and nothing says so: '
            'declare the file, or stop asking for the weight.');

    // Above the heaviest declared weight is allowed and is a decision, not an
    // accident: the pubspec's note says w800 is asked for in seven places
    // against a family that stops at Bold, and the engine draws Bold. The gap
    // check above is what would catch a weight skipped in the middle; a weight
    // above the top is left to the engine, which draws the heaviest face it
    // has.
  });
}
