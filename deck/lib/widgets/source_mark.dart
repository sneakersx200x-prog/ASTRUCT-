// Where a number on a card came from, as one widget.
//
// A value with no mark reads as the app's own. A mark that stays on a number
// the engineer typed is the same lie the other way round: `Concrete fcu` said
// `default` while it held 35. So the mark is a function of the value's source,
// and a page that prints a number prints the source beside it.
//
// Three sources, and they are the three a reader acts on:
//   [ValueSource.engineDefault] the engine's own number - he has to replace it
//                               from the report or the soil, and it is not his.
//   [ValueSource.project]       his, entered on a page of this project.
//   [ValueSource.computed]      not entered at all: it came out of the loads or
//                               the design, and no field holds it.

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

/// Where a number came from.
enum ValueSource {
  /// The engine's own: shown so the page is not empty, replaced by the reader.
  engineDefault('default'),

  /// The engineer's, entered on this project.
  project('from the project'),

  /// Computed from other inputs; no field holds it.
  computed('from the loads');

  const ValueSource(this.label);

  /// The words the mark prints, looked up in the dictionary.
  final String label;
}

/// The mark itself: the source's own words, small and faint.
class SourceMark extends StatelessWidget {
  const SourceMark({super.key, required this.source, this.color});

  final ValueSource source;

  /// The page's own colour for a mark it wants louder than faint - a row that
  /// is waiting for an input, for one.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Text(
      tr(source.label),
      style: ts(context, size: 9.5, color: color ?? t.faint),
    );
  }
}
