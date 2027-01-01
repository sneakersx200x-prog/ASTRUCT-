// Every label an engine hands a screen to print has a dictionary entry.
//
// A refusal card prints `missing: {0}` with the label the engine named, and
// the screen passes it through `tr()`. When the label is not in the dictionary
// `tr` returns it as written, so an Arabic card carries one English line
// between two Arabic ones: «ناقص: the allowable bearing pressure from the soil
// report». Mixed is worse than English - the reader cannot tell what he read.
//
// The literal guard cannot see this: the string is not written at the `tr()`
// call, it arrives from a map in the engine at run time. So this reads the maps
// themselves.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Arabic the dictionaries hold, from the maps themselves.
Set<String> _translated() {
  final Set<String> out = <String>{};
  for (final String path in <String>[
    'lib/l10n/l10n.dart',
    'lib/report/doc_l10n.dart',
  ]) {
    final String src = File(path).readAsStringSync();
    for (final RegExpMatch m
        in RegExp(r"^\s*'((?:[^'\\]|\\.)+)':", multiLine: true).allMatches(src)) {
      out.add(m.group(1)!.replaceAll(r"\'", "'"));
    }
  }
  return out;
}

/// Every value of a `keyLabels` map in the engines: the labels a card prints.
List<String> _labels() {
  final List<String> out = <String>[];
  for (final FileSystemEntity e
      in Directory('lib/engine').listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    final String src = e.readAsStringSync();
    final int at = src.indexOf('keyLabels');
    if (at < 0) continue;
    // The map literal that follows the name, up to its closing brace.
    final int open = src.indexOf('{', at);
    if (open < 0) continue;
    int depth = 0;
    int end = open;
    for (int i = open; i < src.length; i++) {
      if (src[i] == '{') depth++;
      if (src[i] == '}') {
        depth--;
        if (depth == 0) {
          end = i;
          break;
        }
      }
    }
    final String body = src.substring(open, end);
    for (final RegExpMatch m
        in RegExp(r"'[^']+'\s*:\s*'((?:[^'\\]|\\.)+)'", multiLine: true)
            .allMatches(body)) {
      out.add(m.group(1)!.replaceAll(r"\'", "'"));
    }
  }
  return out;
}

void main() {
  test('every label a refusal card prints has an entry', () {
    final Set<String> translated = _translated();
    final List<String> labels = _labels();
    expect(labels, isNotEmpty,
        reason: 'the maps were not read: a guard that finds no label proves '
            'nothing');
    final List<String> missing = <String>[
      for (final String l in labels)
        if (!translated.contains(l)) l,
    ]..sort();
    expect(
      missing,
      isEmpty,
      reason: 'these labels print as English on an Arabic card:\n'
          '${missing.join('\n')}',
    );
  });
}
