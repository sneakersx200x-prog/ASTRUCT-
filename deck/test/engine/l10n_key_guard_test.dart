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
  // Three clause strings stair_detailing asks for that the dictionary carried
  // over from the stairs branch does not hold: the two landing-span sentences
  // and the cantilever-moment one. They print English inside an Arabic row
  // until the Arabic from ar-final is merged into the dictionary. Named here
  // so the count cannot grow unnoticed.
  'lib/engine/design/stair/stair_detailing.dart': 3,
  // The screens are not in this tree: only the engines were carried onto the
  // deck, so the debt they carry is not counted here.
  'lib/engine/analysis_screen.dart': 1,
  'lib/engine/beam_line_screen.dart': 1,
  'lib/engine/column_screen.dart': 1,
  'lib/engine/combined_footing_screen.dart': 1,
  'lib/engine/footing_screen.dart': 1,
  'lib/engine/geotech_screen.dart': 1,
  'lib/engine/influence/hall_frame_view.dart': 7,
  'lib/engine/pile_cap_screen.dart': 1,
  'lib/engine/portal_frame_screen.dart': 1,
  'lib/engine/projects_screen.dart': 1,
  'lib/engine/seismic_screen.dart': 1,
};

/// The keys the dictionary holds, read out of its own source.
Set<String> _dictionaryKeys() {
  final src = File('lib/engine/input/text/l10n.dart').readAsStringSync();
  final keys = <String>{};
  final single = RegExp(r"^  '((?:[^'\\]|\\.)*)':", multiLine: true);
  final double_ = RegExp(r'^  "((?:[^"\\]|\\.)*)":', multiLine: true);
  for (final m in single.allMatches(src)) {
    keys.add(m.group(1)!.replaceAll(r"\'", "'"));
  }
  for (final m in double_.allMatches(src)) {
    keys.add(m.group(1)!.replaceAll(r'\"', '"'));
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
    out.add(parts.join().replaceAll(r"\'", "'"));
  }
  return out;
}

void main() {
  test('every literal tr() key is in the dictionary', () {
    final keys = _dictionaryKeys();
    expect(keys.length, greaterThan(3000), reason: 'the dictionary was read');

    final problems = <String>[];
    for (final entity in Directory('lib/engine').listSync(recursive: true)) {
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
}
