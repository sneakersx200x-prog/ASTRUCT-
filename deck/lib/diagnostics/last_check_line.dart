import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../update/check_log.dart';
import '../update/release_check.dart';

/// What the last update check came to, in one line and one colour.
///
/// "No update" and "I could not ask" are not the same answer, and a screen that
/// prints one word for both sends the engineer to the wrong place: the first is
/// a normal morning, the second is a phone that will never hear about a release.
/// So there are four outcomes here and four colours, and the reason is named.
class LastCheckLine extends StatefulWidget {
  const LastCheckLine({super.key, this.read = CheckLog.read});

  /// The record, from the file the app and the alarm both write.
  final Future<LastCheck?> Function() read;

  @override
  State<LastCheckLine> createState() => LastCheckLineState();
}

class LastCheckLineState extends State<LastCheckLine> {
  LastCheck? _last;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    widget.read().then((LastCheck? last) {
      if (!mounted) return;
      setState(() {
        _last = last;
        _loaded = true;
      });
    }).catchError((Object _) {
      if (!mounted) return;
      setState(() => _loaded = true);
    });
  }

  /// The state, for a test that reads it instead of the pixels.
  String get state {
    if (!_loaded) return 'loading';
    final LastCheck? last = _last;
    if (last == null) return 'never';
    if (last.ok) return last.version == null ? 'none' : 'found';
    return switch (last.failure) {
      CheckFailure.notFound => 'norelease',
      CheckFailure.noNetwork || CheckFailure.timeout => 'offline',
      _ => 'failed',
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    final Color color = switch (state) {
      // Nothing to say yet, and a check that found nothing newer: both are the
      // quiet case, and neither is a fault.
      'loading' || 'never' || 'none' => t.muted,
      'found' => t.green,
      // A release that is not published is a gap on our side, not his: amber,
      // not red. A connection that failed is his to retry.
      'norelease' => t.amber,
      'offline' || 'failed' => t.rose,
      _ => t.muted,
    };
    final String word = switch (state) {
      'loading' => uiText('Last check', ar: ar),
      'never' => uiText('never run', ar: ar),
      'none' => uiText('no update', ar: ar),
      'found' => uiText('found a newer release', ar: ar),
      'norelease' => uiText('no release published', ar: ar),
      'offline' => uiText('the connection failed', ar: ar),
      'failed' => uiText('the check failed', ar: ar),
      _ => uiText('Last check', ar: ar),
    };
    final LastCheck? last = _last;
    final String at = last == null
        ? ''
        : ' · ${last.at.hour.toString().padLeft(2, '0')}:'
              '${last.at.minute.toString().padLeft(2, '0')}';
    return Row(
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${uiText('Last check', ar: ar)}: $word$at',
            style: ts(context, size: 12, color: color),
          ),
        ),
      ],
    );
  }
}
