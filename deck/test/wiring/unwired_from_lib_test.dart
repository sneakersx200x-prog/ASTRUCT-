// Every file under lib is imported from lib, or it is on the unwired register.
//
// The register is `test/wiring/unwired.txt`: one line per file that no live path
// reaches, with the decision and the reason. This test is what keeps that list
// honest. It fails in four ways, and each one is a defect somebody paid for:
//
//   * a file under lib that nothing reaches and the register does not name -
//     the bleed this guard exists to stop. A screen written and not routed, an
//     engine written and not called: the code compiles, its tests are green,
//     and the engineer never sees the number.
//   * a line on the register whose file is now reached - a list that never
//     shrinks is a list people stop reading. When the file is wired, the line
//     comes out in the same commit.
//   * a line whose file is gone - the same rule, read the other way.
//   * a line with no decision, or a decision outside wire/superseded/remove,
//     or a reason too thin to be one. "unused" is not a reason: it says what the
//     compiler sees and nothing about what the file decides or what would call
//     it.
//
// Why reachability from `lib/main.dart` and not "imported by some other lib
// file": on 30 December 47 of the 105 dead files WERE imported by another lib
// file - by another dead one. `lib/dxf/sheet_compose.dart` had fifteen
// importers and not one of them was reachable, so an import-by-import count
// called the whole drawing line wired. The island is the defect, and only a
// walk from the entry point sees it.
//
// What this test does not do: it does not judge whether the entry point is the
// right one. `lib/main.dart` is the app's, and a file reachable from it is in
// the app whether or not a screen shows it. A file reached only through an
// `export` counts as reached: an exported symbol is part of the live library.
//
// The scan is textual, so a directive built out of a string constant is
// invisible to it. That is the price of not running the analyzer here; the
// import guard in `test/l10n/` and the compiler carry the rest.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The entry point everything is measured from.
const String _entry = 'lib/main.dart';

/// The register: path|decision|reason, one line per dead file.
const String _register = 'test/wiring/unwired.txt';

const Set<String> _decisions = <String>{'wire', 'superseded', 'remove'};

/// Eight words. A reason shorter than this is a label, not a reason.
const int _leastReasonWords = 8;

/// A quoted uri inside a directive: 'a.dart' or "a.dart", including the
/// second one in a conditional import.
final RegExp _quoted = RegExp(r'''['"]([^'"]*)['"]''');

void main() {
  final _Scan scan = _Scan.read();

  test('the register parses and every line carries a decision and a reason',
      () {
    expect(
      scan.registerProblems,
      isEmpty,
      reason: 'test/wiring/unwired.txt:\n${scan.registerProblems.join('\n')}',
    );
  });

  test('every file under lib is reached from lib/main.dart, or on the register',
      () {
    final List<String> unregistered = <String>[
      for (final String dead in scan.dead)
        if (!scan.register.containsKey(dead)) dead,
    ];
    expect(
      unregistered,
      isEmpty,
      reason: 'these files are under lib and nothing in the app reaches them. '
          'Either call them from where they belong, or add a line to '
          '$_register saying what each one decides and why it is not reached:\n'
          '${unregistered.join('\n')}',
    );
  });

  test('no line on the register is stale', () {
    final List<String> stale = <String>[
      for (final String path in scan.register.keys)
        if (!scan.files.contains(path))
          '$path - the file is gone'
        else if (!scan.dead.contains(path))
          '$path - it is reached now',
    ];
    expect(
      stale,
      isEmpty,
      reason: 'a line on the register that no longer describes the tree is a '
          'list that never shrinks. Take these out of $_register in the same '
          'commit that wired or removed the file:\n${stale.join('\n')}',
    );
  });

  test('the entry point is where this test thinks it is', () {
    // A guard that measures from the wrong file would find everything dead and
    // pass for the wrong reason on an empty register. It says so instead.
    expect(
      scan.files,
      contains(_entry),
      reason: '$_entry is the entry point this guard walks from, and it is not '
          'in the tree. Either the app has a new entry point - change _entry - '
          'or the tree is not the app.',
    );
    expect(
      scan.reached.length,
      greaterThan(100),
      reason: 'only ${scan.reached.length} files are reached from $_entry, '
          'which is too few for this app: the walk is broken, not the tree.',
    );
  });
}

/// One read of the tree: the files, the graph between them, what the entry
/// point reaches, and the register.
class _Scan {
  _Scan({
    required this.files,
    required this.reached,
    required this.dead,
    required this.register,
    required this.registerProblems,
  });

  /// Every .dart file under lib, as a path from the package root.
  final Set<String> files;

  /// What `lib/main.dart` reaches through imports, exports and parts.
  final Set<String> reached;

  /// Under lib, not reached, and not the entry point itself. Sorted.
  final List<String> dead;

  /// path -> decision, from the register.
  final Map<String, String> register;

  /// Anything wrong with the register file itself.
  final List<String> registerProblems;

  static _Scan read() {
    final Set<String> files = <String>{};
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true)) {
      if (e is File && e.path.endsWith('.dart')) {
        files.add(_normalise(e.path));
      }
    }

    // target -> the files that import it.
    final Map<String, Set<String>> edges = <String, Set<String>>{};
    for (final String from in files) {
      final String text = File(from).readAsStringSync();
      for (final String uri in _uris(text)) {
        final String? to = _resolve(from, uri);
        if (to == null || !files.contains(to) || to == from) continue;
        edges.putIfAbsent(from, () => <String>{}).add(to);
      }
    }

    final Set<String> reached = <String>{};
    final List<String> queue = <String>[_entry];
    while (queue.isNotEmpty) {
      final String at = queue.removeLast();
      if (!reached.add(at)) continue;
      for (final String next in edges[at] ?? const <String>{}) {
        if (!reached.contains(next)) queue.add(next);
      }
    }

    final List<String> dead = <String>[
      for (final String f in files)
        if (f != _entry && !reached.contains(f)) f,
    ]..sort();

    final Map<String, String> register = <String, String>{};
    final List<String> problems = <String>[];
    final File file = File(_register);
    if (!file.existsSync()) {
      problems.add('$_register does not exist');
    } else {
      final List<String> lines = file.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final String line = lines[i].trim();
        final int number = i + 1;
        if (line.isEmpty || line.startsWith('#')) continue;
        final List<String> parts = line.split('|');
        if (parts.length != 3) {
          problems.add('line $number: ${parts.length} fields, wanted 3 '
              '(path|decision|reason): $line');
          continue;
        }
        final String path = parts[0].trim();
        final String decision = parts[1].trim();
        final String reason = parts[2].trim();
        if (!_decisions.contains(decision)) {
          problems.add('line $number: "$decision" is not one of '
              '${_decisions.join(', ')} - $path');
        }
        if (reason
                .split(RegExp(r'\s+'))
                .where((String w) => w.isNotEmpty)
                .length <
            _leastReasonWords) {
          problems.add('line $number: the reason for $path is too thin to be '
              'one; say what the file decides and what would call it');
        }
        if (register.containsKey(path)) {
          problems.add('line $number: $path is on the register twice');
        }
        register[path] = decision;
      }
    }

    return _Scan(
      files: files,
      reached: reached,
      dead: dead,
      register: register,
      registerProblems: problems,
    );
  }
}

/// Every quoted uri in every directive of [text], conditional imports included.
///
/// A conditional import is two uris in one statement -
/// `import 'a.dart' if (dart.library.js) 'b.dart';` - and the second one starts
/// a line with `if (`, so a regex anchored on `import` sees only the first.
/// That is how four `_web.dart` files read as dead when they were the browser
/// half of a live import.
List<String> _uris(String text) {
  final List<String> uris = <String>[];
  final List<String> lines = text.split('\n');
  int i = 0;
  while (i < lines.length) {
    final String line = lines[i].trimLeft();
    // `part of` points at the parent, not at a file this one pulls in, so it is
    // not an edge in the direction this walk reads.
    final bool directive = line.startsWith('import ') ||
        line.startsWith('export ') ||
        (line.startsWith('part ') && !line.startsWith('part of'));
    if (!directive) {
      i++;
      continue;
    }
    final StringBuffer buffer = StringBuffer();
    while (i < lines.length) {
      buffer.write(lines[i]);
      final bool done = lines[i].contains(';');
      i++;
      if (done) break;
      buffer.write(' ');
    }
    final String statement = buffer.toString();
    for (final RegExpMatch m in _quoted.allMatches(statement)) {
      final String uri = m.group(1) ?? '';
      if (uri.isNotEmpty) uris.add(uri);
    }
  }
  return uris;
}

/// The file a uri points at, as a path from the package root, or null when it
/// is outside this package.
String? _resolve(String from, String uri) {
  if (uri.startsWith('dart:')) return null;
  if (uri.startsWith('package:')) {
    final String rest = uri.substring('package:'.length);
    final int slash = rest.indexOf('/');
    if (slash < 0) return null;
    // This package's own files live under lib/; anything else is a dependency.
    if (rest.substring(0, slash) != 'astruct') return null;
    return _normalise('lib/${rest.substring(slash + 1)}');
  }
  final int slash = from.lastIndexOf('/');
  final String dir = slash < 0 ? '' : from.substring(0, slash);
  return _normalise('$dir/$uri');
}

/// `lib/a/../b.dart` -> `lib/b.dart`, so two spellings of one file are one key.
String _normalise(String path) {
  final List<String> out = <String>[];
  for (final String part in path.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (out.isNotEmpty) out.removeLast();
      continue;
    }
    out.add(part);
  }
  return out.join('/');
}
