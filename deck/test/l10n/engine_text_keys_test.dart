// Every text the engine hands a page, held to one rule: a sentence the
// dictionary cannot hold.
//
// The columns page printed a full English paragraph in a red box on an Arabic
// phone. The page called `tr()`, and `tr()` had nothing to look up, because the
// engine had already put the values inside the sentence. A string with a value
// in it is a string no dictionary can hold, so it comes out in the engine's
// English wherever it lands.
//
// The rule: a getter that returns text to a page - return type String or
// String?, named for the kind of text it is - must not return a string it built
// with an interpolation. It returns a key with {0} in it, and the values beside
// it, and the page puts them where its own word order wants them.
//
// Read from the AST, not from lines. A line reader cannot tell where a
// statement ends: the sentence that started this file is one `return` written
// across two lines, with the value on the second. Two line-based versions of
// this guard reported 75 and 13 sentences that were not sentences, which is a
// guard that teaches its reader to ignore it.
//
// The number below is a ceiling, not a target. Every entry is a real defect on
// an Arabic page today. A file may only go down; a new one may not appear.
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wrappers that already do the dictionary's work: a literal inside one is
/// looked up, so it is not a sentence the engine built.
const Set<String> _translated = <String>{'tr', 'trf', 'trn', 'gapName'};

/// The English the rule is about. Two letters or more, twice: "{} mm" is a
/// number, "{} mm clear" is a sentence.
final RegExp _english = RegExp(r'[a-z]{2,}');

/// What each file owes today. Measured on 3c7c60151 + the columns fix.
const Map<String, int> _debt = <String, int>{
    'lib/engine/design/analysis/free_shape.dart': 1,
    'lib/engine/design/beam/beam_design.dart': 2,
    'lib/engine/design/beam/beam_engine.dart': 3,
    'lib/engine/design/column/column_engine.dart': 4,
    'lib/engine/design/foundation/footing_engine.dart': 4,
    'lib/engine/design/misc/column_interaction.dart': 1,
    'lib/engine/design/model/building_model.dart': 3,
    'lib/engine/design/quantities/member_inventory.dart': 1,
    'lib/engine/design/slab/ribbed_slab.dart': 8,
    'lib/engine/design/slab/slab_concentrated_load.dart': 1,
    'lib/engine/design/slab/slab_deflection.dart': 2,
    'lib/engine/design/slab/slab_engine.dart': 3,
    'lib/engine/design/slab/slab_schedule.dart': 1,
    'lib/engine/design/slab/slab_two_way.dart': 1,
    'lib/engine/design/slab/slab_yield_line.dart': 2,
    'lib/engine/design/stair/stair_bars.dart': 1,
    'lib/engine/design/stair/stair_detailing.dart': 1,
    'lib/engine/design/stair/stair_engine.dart': 1,
    'lib/engine/design/torsion/torsion_engine.dart': 3,
    'lib/engine/design/walls/wall_bars.dart': 2,
    'lib/engine/design/wind/wind_gates.dart': 1,
    'lib/engine/input/covers/cover_inputs.dart': 3,
    'lib/engine/input/covers/stair_cover.dart': 2,
    'lib/engine/input/materials/material_tables.dart': 1,
    'lib/engine/input/site/site_resolver.dart': 3,
    'lib/engine/input/tools/bar_schedule.dart': 1,
    'lib/engine/input/tools/clear_spacing.dart': 3,
    'lib/engine/input/tools/wind_tables.dart': 1,
    'lib/engine/results/source_ref.dart': 3,
};

/// Renders what the expression hands a reader: the literal text with `{}` where
/// a value goes, both arms of a conditional, and nothing at all for a call that
/// translates.
String _render(AstNode n) {
  if (n is MethodInvocation && _translated.contains(n.methodName.name)) {
    return '';
  }
  if (n is StringInterpolation) {
    final StringBuffer b = StringBuffer();
    for (final InterpolationElement e in n.elements) {
      if (e is InterpolationString) b.write(e.value);
      if (e is InterpolationExpression) b.write('{}');
    }
    return b.toString();
  }
  if (n is AdjacentStrings) return n.strings.map(_render).join();
  if (n is SimpleStringLiteral) return n.value;
  if (n is ParenthesizedExpression) return _render(n.expression);
  if (n is ConditionalExpression) {
    return '${_render(n.thenExpression)} | ${_render(n.elseExpression)}';
  }
  final _Strings c = _Strings();
  n.accept(c);
  return c.sb.toString();
}

class _Strings extends RecursiveAstVisitor<void> {
  final StringBuffer sb = StringBuffer();
  @override
  void visitStringInterpolation(StringInterpolation node) {
    sb.write(_render(node));
  }
}

/// One built sentence: the getter that returns it and the text itself.
class _Built {
  _Built(this.getter, this.text);
  final String getter;
  final String text;
}

class _Reader extends RecursiveAstVisitor<void> {
  final List<_Built> built = <_Built>[];
  String? _getter;

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final String? rt = node.returnType?.toSource();
    if (!node.isGetter || (rt != 'String' && rt != 'String?')) return;
    _getter = node.name.lexeme;
    node.body.accept(this);
    _getter = null;
  }

  void _take(AstNode expr) {
    if (_getter == null) return;
    final String s = _render(expr);
    if (!s.contains('{}')) return;
    if (_english.allMatches(s.toLowerCase()).length < 2) return;
    built.add(_Built(_getter!, s.replaceAll('\n', ' ').trim()));
  }

  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) =>
      _take(node.expression);

  @override
  void visitReturnStatement(ReturnStatement node) {
    final Expression? e = node.expression;
    if (e != null) _take(e);
  }
}

void main() {
  test('no engine getter returns a sentence it built with a value in it', () {
    final Map<String, List<_Built>> byFile = <String, List<_Built>>{};
    for (final FileSystemEntity entity in Directory('lib/engine')
        .listSync(recursive: true, followLinks: false)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final CompilationUnit unit =
          parseString(content: entity.readAsStringSync(), throwIfDiagnostics: false)
              .unit;
      final _Reader r = _Reader();
      unit.accept(r);
      if (r.built.isNotEmpty) byFile[entity.path] = r.built;
    }

    // A baseline of the sentences themselves, not a number per file. A number
    // measured on one tree is stale on the next one, and a ceiling that is
    // raised to fit teaches everyone to raise it again. The list only shrinks:
    // a sentence that is not in it fails, and one that no longer exists has to
    // leave it in the same commit.
    final Set<String> current = <String>{
      for (final MapEntry<String, List<_Built>> e in byFile.entries)
        for (final _Built b in e.value) '${e.key} :: ${b.getter} :: ${b.text}',
    };
    final File baseline = File('test/l10n/engine_text_baseline.tsv');
    final Set<String> known = <String>{
      for (final String line in baseline.readAsLinesSync())
        if (line.trim().isNotEmpty) line,
    };
    if (const bool.fromEnvironment('WRITE_BASELINE')) {
      for (final String line in current.toList()..sort()) {
        // ignore: avoid_print
        print('BASELINE\t$line');
      }
    }
    final List<String> grown = current.difference(known).toList()..sort();
    final List<String> gone = known.difference(current).toList()..sort();
    final int total = current.length;
    final int ceiling = known.length;
    expect(gone, isEmpty,
        reason: 'these sentences no longer exist, so they leave the baseline '
            'in this commit:\n${gone.join('\n')}');
    // A file that went down is progress; a file that left the list is progress.
    // What this fails on is a new sentence, and it prints the sentence.
    expect(
      grown,
      isEmpty,
      reason: 'engine text: $total built sentences against a ceiling of '
          '$ceiling. A getter that returns a sentence with a value inside it '
          'prints the engine English on an Arabic page - return a key with {0} '
          'and the values beside it, and let the page say it.\n'
          '${grown.join('\n')}',
    );
    // ignore: avoid_print
    print('engine text: $total built sentences, ceiling $ceiling, '
        '${byFile.length} files');
  });
}
