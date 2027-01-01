// A weight is real only when a file carries it.
//
// The pubspec used to declare one face per family, and the text factory asks
// for w500/w600/w700 by name in 250 places. Nothing carried those weights:
// measured on this engine with these files, a family holding one 400 face draws
// w600 and w700 at exactly the width it draws w400. The request is dropped, not
// emboldened, so a heading and the line under it came out the same weight. The
// comment in lib/theme/text.dart said the weights were real files; no test could
// tell, so the sentence stayed true-sounding for as long as nobody measured it.
//
// The half that keeps it true is this file, and it checks two different things:
//
//   * the tree: every weight the code asks for is carried by a file of every
//     family the code names, and each file really is the weight it is declared
//     under (read out of its own OS/2 table, or its wght axis), so a Regular
//     renamed to w700 cannot pass;
//   * the engine: the weight that is asked for is the weight that is drawn,
//     measured with the app's own bytes, so an engine that stops applying a
//     variable axis turns this red instead of quietly thinning the page.
//
// What it cannot see: a family passed into a painter as a String parameter, and
// a weight built from a variable rather than written as FontWeight.something.
// Neither exists in lib/ today; if one appears, this comment is the place to
// say so.
//
//   flutter test test/guards/font_weights_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// One face as pubspec.yaml declares it.
class _Face {
  _Face(this.asset, this.weight, this.style);
  final String asset;
  int weight;
  String style;
}

/// One family as pubspec.yaml declares it.
class _Family {
  _Family(this.name);
  final String name;
  final List<_Face> faces = <_Face>[];

  List<int> get weights {
    final List<int> w = faces.map((_Face f) => f.weight).toList()..sort();
    return w;
  }
}

/// What the font file itself says about the weight it carries.
class _FontFile {
  _FontFile(this.usWeightClass, this.wghtMin, this.wghtMax);
  final int usWeightClass;
  final int? wghtMin;
  final int? wghtMax;

  bool get isVariable => wghtMin != null;

  /// True when this file can be asked for [weight] and draw it.
  bool covers(int weight) =>
      isVariable ? weight >= wghtMin! && weight <= wghtMax! : usWeightClass == weight;
}

/// The `flutter: fonts:` block, read line by line.
///
/// Not a YAML parser: the shape Flutter accepts here is two levels of lists and
/// two scalars, and a strict reading that fails loudly on anything else is worth
/// more than a general parser that would accept a block this test cannot follow.
List<_Family> _families(String pubspec) {
  final List<_Family> families = <_Family>[];
  _Family? family;
  _Face? face;
  bool inFonts = false;
  for (final String raw in const LineSplitter().convert(pubspec)) {
    final String line = raw.replaceAll(RegExp(r'\s+$'), '');
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    final int indent = line.length - line.trimLeft().length;
    if (!inFonts) {
      if (line.trim() == 'fonts:' && indent > 0) inFonts = true;
      continue;
    }
    if (indent <= 2) break;
    final String text = line.trim();
    if (text.startsWith('- family:')) {
      family = _Family(_scalar(text.substring('- family:'.length)));
      families.add(family);
      face = null;
    } else if (text.startsWith('- asset:') || text.startsWith('asset:')) {
      face = _Face(_scalar(text.substring(text.indexOf(':') + 1)), 400, 'normal');
      if (family == null) {
        throw StateError('an asset line before any family in pubspec.yaml: $line');
      }
      family.faces.add(face);
    } else if (text.startsWith('weight:') && face != null) {
      face.weight = int.parse(_scalar(text.substring('weight:'.length)));
    } else if (text.startsWith('style:') && face != null) {
      face.style = _scalar(text.substring('style:'.length));
    }
  }
  if (families.isEmpty) {
    throw StateError('pubspec.yaml has a flutter: block with no fonts: entry');
  }
  return families;
}

String _scalar(String s) {
  String v = s.trim();
  final int hash = v.indexOf(' #');
  if (hash >= 0) v = v.substring(0, hash).trim();
  if (v.length >= 2 &&
      ((v.startsWith("'") && v.endsWith("'")) ||
          (v.startsWith('"') && v.endsWith('"')))) {
    v = v.substring(1, v.length - 1);
  }
  return v;
}

/// The weight and the variable axis out of a TrueType/OpenType file.
_FontFile _readFont(String path) {
  final Uint8List bytes = File(path).readAsBytesSync();
  final ByteData data = ByteData.sublistView(bytes);
  if (bytes.length < 12) {
    throw StateError('$path is too short to be a font');
  }
  final int tables = data.getUint16(4);
  int usWeightClass = 400;
  int? wghtMin;
  int? wghtMax;
  for (int i = 0; i < tables; i++) {
    final int record = 12 + i * 16;
    if (record + 16 > bytes.length) break;
    final String tag = String.fromCharCodes(bytes.sublist(record, record + 4));
    final int offset = data.getUint32(record + 8);
    if (tag == 'OS/2') {
      usWeightClass = data.getUint16(offset + 4);
    } else if (tag == 'fvar') {
      final int axesOffset = data.getUint16(offset + 4);
      final int axisCount = data.getUint16(offset + 8);
      final int axisSize = data.getUint16(offset + 10);
      for (int a = 0; a < axisCount; a++) {
        final int axis = offset + axesOffset + a * axisSize;
        final String axisTag = String.fromCharCodes(bytes.sublist(axis, axis + 4));
        if (axisTag != 'wght') continue;
        wghtMin = (data.getInt32(axis + 4) / 65536).round();
        wghtMax = (data.getInt32(axis + 12) / 65536).round();
      }
    }
  }
  return _FontFile(usWeightClass, wghtMin, wghtMax);
}

/// Every `.dart` file under lib/, with comments removed.
///
/// Comments are stripped first because the prose in this repository names
/// FontWeight.w700 and the families it is talking about; a guard that reads the
/// comments as code fails on a sentence, which is the one failure nobody fixes
/// by adding a font.
String _code() {
  final StringBuffer all = StringBuffer();
  for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    all.writeln(_withoutComments(e.readAsStringSync()));
  }
  return all.toString();
}

String _withoutComments(String src) {
  final StringBuffer out = StringBuffer();
  int i = 0;
  while (i < src.length) {
    final String c = src[i];
    final String two = i + 1 < src.length ? src.substring(i, i + 2) : '';
    if (two == '//') {
      while (i < src.length && src[i] != '\n') {
        i++;
      }
    } else if (two == '/*') {
      i += 2;
      while (i + 1 < src.length && src.substring(i, i + 2) != '*/') {
        i++;
      }
      i += 2;
    } else if (c == "'" || c == '"') {
      final String quote = c;
      out.write(c);
      i++;
      while (i < src.length) {
        if (src[i] == r'\' && i + 1 < src.length) {
          out.write(src.substring(i, i + 2));
          i += 2;
          continue;
        }
        out.write(src[i]);
        if (src[i] == quote) {
          i++;
          break;
        }
        i++;
      }
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString();
}

/// The named constants, because FontWeight.bold is w700 and reads as nothing.
const Map<String, int> _namedWeights = <String, int>{
  'thin': 100,
  'extraLight': 200,
  'light': 300,
  'normal': 400,
  'medium': 500,
  'semiBold': 600,
  'bold': 700,
  'extraBold': 800,
  'black': 900,
  'heavy': 900,
};

Set<int> _requestedWeights(String code) {
  final Set<int> weights = <int>{};
  for (final RegExpMatch m in RegExp(r'FontWeight\.w([1-9]00)\b').allMatches(code)) {
    weights.add(int.parse(m.group(1)!));
  }
  for (final RegExpMatch m in RegExp(r'FontWeight\.([a-zA-Z]+)\b').allMatches(code)) {
    final int? w = _namedWeights[m.group(1)];
    if (w != null) weights.add(w);
  }
  return weights;
}

void main() {
  final String pubspec = File('pubspec.yaml').readAsStringSync();
  final List<_Family> families = _families(pubspec);
  final String code = _code();
  final Set<int> asked = _requestedWeights(code);

  test('the pubspec declares a family with a face, and the code asks for a weight', () {
    expect(families, isNotEmpty);
    expect(asked, isNotEmpty,
        reason: 'the scan found no FontWeight in lib/ at all, so it measured '
            'nothing; a guard that passes because it read no code is not a pass');
  });

  test('every declared face exists and carries the weight it is declared under', () {
    final List<String> wrong = <String>[];
    for (final _Family family in families) {
      for (final _Face face in family.faces) {
        if (!File(face.asset).existsSync()) {
          wrong.add('${family.name}: ${face.asset} is declared and not in the tree');
          continue;
        }
        final _FontFile file = _readFont(face.asset);
        if (file.isVariable) {
          if (!file.covers(face.weight)) {
            wrong.add('${family.name}: ${face.asset} declares w${face.weight} and '
                'its wght axis is ${file.wghtMin}-${file.wghtMax}');
          }
        } else if (file.usWeightClass != face.weight) {
          wrong.add('${family.name}: ${face.asset} declares w${face.weight} and the '
              'file says ${file.usWeightClass}; a file renamed to a weight it does '
              'not carry draws the weight it has');
        }
      }
    }
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });

  test('no family declares one weight twice', () {
    final List<String> doubled = <String>[];
    for (final _Family family in families) {
      final Set<int> seen = <int>{};
      for (final _Face face in family.faces) {
        if (!seen.add(face.weight)) {
          doubled.add('${family.name} declares w${face.weight} twice; the engine '
              'takes one of them and nothing says which');
        }
      }
    }
    expect(doubled, isEmpty, reason: doubled.join('\n'));
  });

  test('every weight the code asks for is carried by every family the code names', () {
    final List<String> gaps = <String>[];
    for (final _Family family in families) {
      final bool named = code.contains("'${family.name}'") ||
          code.contains('"${family.name}"');
      if (!named) continue;
      final List<_FontFile> files = <_FontFile>[
        for (final _Face face in family.faces)
          if (File(face.asset).existsSync()) _readFont(face.asset),
      ];
      final int heaviest = family.weights.isEmpty ? 0 : family.weights.last;
      for (final int weight in asked) {
        // A bold weight above the heaviest face is drawn at the heaviest face:
        // the engine clamps, measured in 'the weight asked for is the weight
        // drawn' below. That is only a bold if the heaviest face is one - a
        // family that stops at 400 draws w700 at 400, which is the failure this
        // file exists for - so the clamp is allowed only from w600 up, and only
        // over a face that is w600 or heavier. Everything else needs a file.
        if (weight >= 600 && weight > heaviest && heaviest >= 600) continue;
        if (!files.any((_FontFile f) => f.covers(weight))) {
          gaps.add('${family.name} is asked for w$weight and no face of it carries '
              'that weight; it will be drawn at the nearest face instead');
        }
      }
    }
    expect(gaps, isEmpty,
        reason: '${gaps.join('\n')}\n'
            'Declare the missing static instances in pubspec.yaml, or give the '
            'family a variable file whose wght axis covers the weight.');
  });

  test('every family named as a fontFamily in the code is declared', () {
    final Set<String> declared = families.map((_Family f) => f.name).toSet();
    final Set<String> missing = <String>{};
    for (final RegExpMatch m
        in RegExp(r"fontFamily:\s*'([^']+)'").allMatches(code)) {
      if (!declared.contains(m.group(1))) missing.add(m.group(1)!);
    }
    expect(missing, isEmpty,
        reason: '${missing.join(', ')} is named in lib/ and declared in no fonts: '
            'entry, so the engine has no such family and the request falls through '
            'to the platform face');
  });

  test('the weight asked for is the weight drawn', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    double width(String family, String text, int weight, TextDirection direction) {
      final TextPainter painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: family,
            fontSize: 24,
            fontWeight: FontWeight.values[(weight ~/ 100) - 1],
          ),
        ),
        textDirection: direction,
      )..layout();
      return painter.width;
    }

    final List<String> flat = <String>[];
    for (final _Family family in families) {
      final bool named = code.contains("'${family.name}'") ||
          code.contains('"${family.name}"');
      if (!named) continue;
      final List<int> weights = family.weights;
      final bool variable = _isVariable(family);
      if (weights.length < 2 && !variable) continue;
      // A variable family declares one file, so the two widths to compare are
      // the axis's own regular and the heaviest weight the code asks for; a
      // family of statics compares its lightest and heaviest faces.
      final List<int> wanted = asked.toList()..sort();
      final int light = variable ? 400 : weights.first;
      final int heavy = variable ? wanted.last : weights.last;
      if (heavy == light) continue;
      final bool arabic = family.name.toLowerCase().contains('arabic');
      final String sample = arabic ? 'تصميم الكمرات' : 'Site layout 8.00 m';
      final TextDirection direction = arabic ? TextDirection.rtl : TextDirection.ltr;
      final FontLoader loader = FontLoader(family.name);
      for (final _Face face in family.faces) {
        loader.addFont(Future<ByteData>.value(
            ByteData.sublistView(File(face.asset).readAsBytesSync())));
      }
      await loader.load();
      final double wLight = width(family.name, sample, light, direction);
      final double wHeavy = width(family.name, sample, heavy, direction);
      if ((wHeavy - wLight).abs() < 0.5) {
        flat.add('${family.name}: w$light and w$heavy drew the same width '
            '(${wLight.toStringAsFixed(3)}); the weight is not applied');
      }
    }
    expect(flat, isEmpty, reason: flat.join('\n'));
  });
}

bool _isVariable(_Family family) {
  for (final _Face face in family.faces) {
    if (File(face.asset).existsSync() && _readFont(face.asset).isVariable) {
      return true;
    }
  }
  return false;
}
