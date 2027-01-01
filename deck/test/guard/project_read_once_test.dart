// A page that reads the project once, before there is one, is empty for ever.
//
// The shape is `bool _loaded = false;` closed at the top of
// `didChangeDependencies` before the project is looked at: a page opened before
// a project exists never loads, and opening one afterwards changes nothing.
// The fix in every screen is the same - the gate is the project's identity, and
// a null project does not close it.
//
// This guard reads the two places a page fills itself (`initState`,
// `didChangeDependencies`) and fails on any one-time bool gate that returns
// before the project is compared. What stays is named here with its reason.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One-time gates that are not about the open project.
const Map<String, String> _allowed = <String, String>{
  'lib/screens/projects_screen.dart':
      'the projects list loads once: it is the list, not the open project',
  'lib/screens/inputs_screen.dart':
      'a bool and the project identity together: the identity is the gate',
  'lib/screens/slab/slab_screen.dart':
      'a bool and the project identity together: the identity is the gate',
  'lib/screens/project_data/grid_editor.dart':
      'the grid editor fills from the project it is given, in its own widget',
  'lib/screens/wind/wind_screen.dart':
      'the flag means a caller handed the inputs in, not that a project was '
      'read; the project gate below it is the identity',
  'lib/screens/seismic/seismic_screen.dart':
      'the same: caller-given inputs, and the project gate is the identity',
};

String _withoutComments(String s) {
  final StringBuffer out = StringBuffer();
  String? inString;
  for (int i = 0; i < s.length; i++) {
    final String c = s[i];
    if (inString != null) {
      out.write(c);
      if (c == '\\' && i + 1 < s.length) {
        out.write(s[++i]);
      } else if (c == inString) {
        inString = null;
      }
      continue;
    }
    if (c == '"' || c == "'") {
      inString = c;
      out.write(c);
      continue;
    }
    if (c == '/' && i + 1 < s.length && s[i + 1] == '/') {
      while (i < s.length && s[i] != '\n') {
        i++;
      }
      out.write('\n');
      continue;
    }
    out.write(c);
  }
  return out.toString();
}

String _bodyOf(String text, int paren) {
  int depth = 0;
  int k = paren;
  while (k < text.length) {
    if (text[k] == '(') depth++;
    if (text[k] == ')') {
      depth--;
      if (depth == 0) break;
    }
    k++;
  }
  k++;
  while (k < text.length && text[k] != '{') {
    k++;
  }
  if (k >= text.length) return '';
  depth = 0;
  for (int j = k; j < text.length; j++) {
    if (text[j] == '{') depth++;
    if (text[j] == '}') {
      depth--;
      if (depth == 0) return text.substring(k, j + 1);
    }
  }
  return '';
}

void main() {
  test('no page closes a project gate before it has read a project', () {
    // `if (_flag) return;` inside initState or didChangeDependencies, with no
    // `identical` in the same condition.
    final RegExp oneTime = RegExp(r'if \((\s*_[A-Za-z]+\s*)\) return;');
    final RegExp lifecycle =
        RegExp(r'void (initState|didChangeDependencies)\(\)');
    final List<String> offenders = <String>[];
    int read = 0;
    for (final FileSystemEntity f
        in Directory('lib/screens').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final String src = _withoutComments(f.readAsStringSync());
      for (final RegExpMatch m in lifecycle.allMatches(src)) {
        final int paren = src.indexOf('(', m.start);
        final String body = _bodyOf(src, paren);
        read++;
        for (final RegExpMatch g in oneTime.allMatches(body)) {
          if (_allowed.containsKey(f.path)) continue;
          offenders.add('${f.path}: ${g.group(0)} in ${m.group(1)}');
        }
      }
    }
    expect(read, greaterThan(10), reason: 'the scan found no lifecycle methods');
    expect(
      offenders,
      isEmpty,
      reason: 'a page whose gate closes before it has a project stays empty: '
          '${offenders.join(' | ')}',
    );
  });
}
