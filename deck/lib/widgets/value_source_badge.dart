import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';

/// Whose number a row is printing: the analysis's or the engineer's.
///
/// Two numbers can live in one row - the one the engine computed and the one
/// the engineer typed over it - and the reader has to tell them apart without
/// reading a sentence. The badge is small, bordered and beside the value, so
/// the row still reads label, number, source in one pass.
enum ValueSource {
  /// The analysis wrote it.
  computed,

  /// The engineer wrote it, and the design uses it.
  typed,
}

/// The badge itself. One widget for every screen, so a typed number looks the
/// same on the walls page as it does on the columns page.
class ValueSourceBadge extends StatelessWidget {
  const ValueSourceBadge(this.source, {super.key});

  final ValueSource source;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool typed = source == ValueSource.typed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: t.muted),
      ),
      child: Text(
        typed ? tr('typed by hand') : tr('computed'),
        style: TextStyle(color: typed ? t.warn : t.faint, fontSize: 10),
      ),
    );
  }
}
