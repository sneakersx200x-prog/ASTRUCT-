// A clause function that exists, has a test, and is called by nothing is a
// green light with no road under it. Five of them were in that state on 26
// December: the tests passed, the numbers never reached the engineer.
//
// This is not a lint. It walks the functions that carry a clause's number and
// asks, of each one, either that some file other than the one that declares it
// calls it, or that there is a written reason it must not be called - and then
// checks that the reason's evidence still exists in the file it names. An
// exception whose evidence has gone is a stale exception, and it fails here
// rather than being inherited by the next reader.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

class _ClauseFunction {
  const _ClauseFunction({
    required this.name,
    required this.declaredIn,
    this.calledIn,
    this.notCalledBecause,
    this.allowedCallers = const <String>{},
    this.evidenceIn,
    this.evidenceText,
  });

  final String name;
  final String declaredIn;

  /// A file that must call it. Null where the entry carries a reason instead.
  final String? calledIn;

  /// Callers that are right even though the member path is not one of them.
  final Set<String> allowedCallers;

  /// Why it is right that the member path does not call it. Empty is not
  /// allowed.
  final String? notCalledBecause;

  /// The file that holds the evidence for [notCalledBecause], and the text that
  /// must still be there. When the consumer changes, this fails and somebody
  /// decides again instead of inheriting the exception.
  final String? evidenceIn;
  final String? evidenceText;
}

const _functions = <_ClauseFunction>[
  _ClauseFunction(
    name: 'verticalBaseShearKN',
    declaredIn: 'lib/seismic_engine.dart',
    calledIn: 'lib/seismic_screen.dart',
  ),
  _ClauseFunction(
    name: 'foundationResponseFactor',
    declaredIn: 'lib/seismic_engine.dart',
    calledIn: 'lib/seismic_engine.dart',
  ),
  _ClauseFunction(
    name: 'pileResponseFactor',
    declaredIn: 'lib/seismic_engine.dart',
    calledIn: 'lib/seismic_engine.dart',
  ),
  _ClauseFunction(
    name: 'combineDirections',
    declaredIn: 'lib/seismic_engine.dart',
    notCalledBecause:
        'The column design applies both directions at their own peaks at the '
        'same time, which is more onerous than the clause: 1.41 (SRSS) or 1.30 '
        '(100 % + 0.30) of one direction is less than both at full value. '
        'Calling the combination there would lower a design the clause does not '
        'lower, so the function stays as the clause in code and the member '
        'keeps the stricter rule. Its one caller is combineWithVertical, for '
        'the case where 8-7-3-5-2 item 1 does not apply and only the two '
        'horizontal components are combined - which is not a member design.',
    allowedCallers: {'lib/seismic_engine.dart'},
    evidenceIn: 'lib/column_engine.dart',
    evidenceText: 'share * loc.myKNm * 1000 / t',
  ),
  _ClauseFunction(
    name: 'torsionalAmplification',
    declaredIn: 'lib/seismic_engine.dart',
    notCalledBecause:
        'Eq (8-20) amplifies the accidental torsion an ELEMENT carries, and the '
        'distribution of the storey torsion to the resisting members is the gap '
        'element-action note in seismic_engine.dart names: it waits on a frame '
        'analysis. Wiring it to the storey moment would apply a per-element '
        'factor to a whole-storey number.',
    evidenceIn: 'lib/seismic_engine.dart',
    evidenceText: 'What is still not carried is the distribution of a storey',
  ),
];

void main() {
  test('every clause function is reachable, or says why it is not', () {
    final lib = Directory('lib');
    final sources = <String, String>{
      for (final f in lib.listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart')) f.path: f.readAsStringSync(),
    };
    expect(sources, isNotEmpty, reason: 'no sources read: the walk is broken');

    final problems = <String>[];

    // The registry is not the whole story: a clause function written tomorrow
    // must be caught tomorrow, not when somebody remembers this file. Every
    // public static function in the engine whose doc comment names a clause or
    // a printed page is a clause function, and each one is held to the same
    // rule. A function that is not in the registry and is called by nothing is
    // reported here rather than inherited.
    final known = {for (final f in _functions) f.name};
    final discovered = _clauseFunctionsIn(sources['lib/seismic_engine.dart']!);
    // The walk is a regex over the source, so it can be broken by a rename and
    // then find nothing and pass. These two lines are what make its silence
    // mean something.
    expect(
      discovered.length,
      greaterThan(10),
      reason: 'the clause-function walk found ${discovered.length} entries: it '
          'is broken, and a broken walk is a check that cannot fail',
    );
    expect(discovered, contains('designSd'));
    for (final entry in discovered) {
      if (known.contains(entry)) continue;
      final callers = [
        for (final e in sources.entries)
          if (_callSites(e.value, entry).isNotEmpty) e.key,
      ];
      if (callers.isEmpty) {
        problems.add(
          '$entry carries a clause in its doc comment and is called by '
          'nothing. Either call it on the path that produces the number, or add '
          'it to this file with the reason it must not be.',
        );
      }
    }

    for (final fn in _functions) {
      // A declaration and a forwarder are not callers. The engine declares the
      // function and SeismicActions forwards to it with `=> SeismicElements.x(`;
      // counting either as a call site is how five dead functions stayed green.
      final real = <String>[
        for (final e in sources.entries)
          if (_callSites(e.value, fn.name).isNotEmpty) e.key,
      ];
      final wanted = fn.calledIn;
      if (wanted != null) {
        if (!real.contains(wanted)) {
          problems.add(
            '${fn.name} is not called from $wanted. Callers found: '
            '${real.isEmpty ? "none" : real.join(", ")}.',
          );
        }
        if (fn.notCalledBecause != null) {
          problems.add('${fn.name} has both a caller and a reason it has none.');
        }
        continue;
      }
      if (fn.notCalledBecause == null || fn.notCalledBecause!.trim().isEmpty) {
        problems.add('${fn.name} is called by nothing and carries no reason.');
        continue;
      }
      final unexpected = [
        for (final c in real)
          if (!fn.allowedCallers.contains(c)) c,
      ];
      if (unexpected.isNotEmpty) {
        problems.add(
          '${fn.name} now has a caller the exception does not allow '
          '(${unexpected.join(", ")}). One of the two is wrong.',
        );
      }
      final evidence = sources[fn.evidenceIn];
      if (evidence == null) {
        problems.add('${fn.name}: evidence file ${fn.evidenceIn} is gone.');
      } else if (!evidence.contains(fn.evidenceText!)) {
        problems.add(
          '${fn.name}: the reason points at ${fn.evidenceIn} and the text it '
          'quotes («${fn.evidenceText}») is not there any more. The exception '
          'is stale: decide again.',
        );
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}

/// The call sites of [name] in [source], with the declaration and the
/// `=> SeismicElements.x(` forwarder removed first.
List<int> _callSites(String source, String name) {
  final out = <int>[];
  final lines = source.split('\n');
  final decl = RegExp(
    r'^\s*(static\s+)?[A-Za-z_][A-Za-z0-9_<>, ?]*\s+' +
        RegExp.escape(name) +
        r'\s*\(',
  );
  // The forwarder, whether it starts the line or follows a `=>` on the one
  // before it, and a declaration whose return type sits on the line above.
  final forward = RegExp(
    r'(^\s*|=>\s*)SeismicElements\.' + RegExp.escape(name) + r'\s*\(',
  );
  final continuation = RegExp('^\\s*' + RegExp.escape(name) + r'\s*\(');
  final call = RegExp(RegExp.escape(name) + r'\s*\(');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (decl.hasMatch(line)) continue;
    if (forward.hasMatch(line)) continue;
    if (continuation.hasMatch(line)) continue;
    if (call.hasMatch(line)) out.add(i);
  }
  return out;
}

/// The public static functions of the engine whose doc comment names a clause
/// (a `8-…` number) or a printed page (`p.…`). The doc comment is the one
/// immediately above the declaration, which is the convention this file already
/// follows: a function that carries a clause says so where it is declared.
Set<String> _clauseFunctionsIn(String source) {
  final lines = source.split('\n');
  final decl = RegExp(r'^  static [A-Za-z_].*?\s([a-zA-Z_][A-Za-z0-9_]*)\s*\(');
  final out = <String>{};
  for (var i = 0; i < lines.length; i++) {
    final m = decl.firstMatch(lines[i]);
    if (m == null) continue;
    final name = m.group(1)!;
    if (name == 'run' || name == 'main') continue;
    // Walk back over the declaration's own signature lines to its doc comment.
    var j = i - 1;
    while (j >= 0 && !lines[j].trimLeft().startsWith('///')) {
      if (!lines[j].trim().startsWith('//') &&
          !lines[j].trim().endsWith(',') &&
          !lines[j].trim().endsWith('{') &&
          lines[j].trim().isNotEmpty &&
          !lines[j].trim().startsWith('required') &&
          !lines[j].trim().startsWith('this.')) {
        break;
      }
      j--;
    }
    final doc = <String>[];
    while (j >= 0 && lines[j].trimLeft().startsWith('///')) {
      doc.add(lines[j]);
      j--;
    }
    final text = doc.join('\n');
    if (RegExp(r'\b8-\d').hasMatch(text) || RegExp(r'\bp\.\d').hasMatch(text)) {
      out.add(name);
    }
  }
  return out;
}
