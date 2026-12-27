// Every sentence a screen asks the dictionary for must be in the dictionary.
//
// tr() returns the English it was given when the key is missing. That is a
// silent failure: nothing throws, nothing logs, and an Arabic screen simply
// shows an English sentence - or an English sentence inside an Arabic one,
// which is what happened to the stair's space verdict («مش بيدخل: 19 risers of
// 163 mm»). The language guard counts Arabic sentences per file and cannot see
// it, because the leak is a key that was never written.
//
// This test reads the source: every literal passed to tr() or trf() has to be a
// key of the dictionary in lib/l10n.dart. Sentences the code builds at run time
// are not literals and are out of its reach, and tpl() carries its own Arabic
// beside the English, so neither is counted.
//
// The map below is debt, not a target. A file that is not listed has to hold
// none, and the stair files hold none today: this is the guard that would have
// caught the space verdict before an engineer saw it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// English sentences each file asks for and the dictionary does not hold.
const _debt = <String, int>{
  'lib/analysis_screen.dart': 1,
  'lib/beam_line_screen.dart': 1,
  'lib/column_screen.dart': 1,
  'lib/combined_footing_screen.dart': 1,
  'lib/footing_screen.dart': 1,
  'lib/geotech_screen.dart': 1,
  'lib/influence/hall_frame_view.dart': 7,
  'lib/pile_cap_screen.dart': 1,
  'lib/portal_frame_screen.dart': 1,
  'lib/projects_screen.dart': 1,
  'lib/seismic_screen.dart': 1,
};


/// Source text and compiled text are not the same string: a literal written
/// `\u2212` in a screen compiles to `−`, and the dictionary may hold either
/// spelling. Direction marks are invisible in a diff too. Both sides go through
/// this before they are compared, so the guard measures the key the app builds
/// and not the way the file happens to spell it.
String _decode(String s) {
  var out = s.replaceAllMapped(
    RegExp(r'\\u([0-9a-fA-F]{4})'),
    (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)),
  );
  return out.replaceAll(RegExp('[\u200e\u200f\u202a-\u202e\u2066-\u2069]'), '');
}

/// The keys the dictionary holds, read out of its own source.
Set<String> _dictionaryKeys() {
  final src = File('lib/l10n.dart').readAsStringSync();
  final keys = <String>{};
  final single = RegExp(r"^  '((?:[^'\\]|\\.)*)':", multiLine: true);
  final double_ = RegExp(r'^  "((?:[^"\\]|\\.)*)":', multiLine: true);
  for (final m in single.allMatches(src)) {
    keys.add(_decode(m.group(1)!.replaceAll(r"\'", "'")));
  }
  for (final m in double_.allMatches(src)) {
    keys.add(_decode(m.group(1)!.replaceAll(r'\"', '"')));
  }
  return keys;
}

/// The literal sentences one file passes to tr() or trf(), with the parts of a
/// sentence that is written on several lines joined into one.
List<String> _askedFor(String src) {
  final literal = RegExp(r"'((?:[^'\\\n]|\\.)*)'");
  final call = RegExp(
    r"\b(tr|trf)\(\s*(" + literal.pattern + r"(?:\s*" + literal.pattern + r")*)",
    dotAll: true,
  );
  final out = <String>[];
  for (final m in call.allMatches(src)) {
    final parts = literal.allMatches(m.group(2)!).map((p) => p.group(1)!);
    out.add(_decode(parts.join().replaceAll(r"\'", "'")));
  }
  return out;
}

void main() {
  test('every literal tr() key is in the dictionary', () {
    final keys = _dictionaryKeys();
    expect(keys.length, greaterThan(3000), reason: 'the dictionary was read');

    final problems = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path.endsWith('l10n.dart')) continue;
      final missing = _askedFor(entity.readAsStringSync())
          .where((k) => !keys.contains(k))
          .toList();
      final allowed = _debt[path] ?? 0;
      if (missing.length > allowed) {
        problems.add(
          '$path asks for ${missing.length}, the ceiling is $allowed:\n'
          '${missing.map((m) => '    $m').join('\n')}',
        );
      }
    }
    expect(
      problems,
      isEmpty,
      reason:
          'A key that is not in the dictionary is an English sentence on an '
          'Arabic screen, and nothing says so.\n${problems.join('\n')}',
    );
  });

  test('an escape in the screen and the real character in the dictionary are '
      'the same key', () {
    const fromScreen = r'instrument height \u2212 reading';
    const fromDictionary = 'instrument height \u2212 reading';
    expect(fromScreen, isNot(equals(fromDictionary)),
        reason: 'the two spellings differ as source text');
    expect(_decode(fromScreen), equals(_decode(fromDictionary)),
        reason: 'and they are one key once both sides are decoded');
  });
}
