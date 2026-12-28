import 'package:flutter/material.dart';

import '../app_version.dart';
import 'package:astruct/l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../update/check_log.dart';
import 'last_check_line.dart';
import 'project_transfer.dart';
import 'self_test_button.dart';

/// The build on the phone, and the way into the diagnostics, until Settings
/// exists.
///
/// There is no Settings screen in the deck yet, and a check nobody can reach is
/// a check that is not there. So the version is behind a long press on the brand
/// in the top bar: it shows which build this is, and the one button that runs the
/// three checks a phone has to answer. When Settings is built, the button moves
/// there and this goes back to being a version label.
class VersionLongPress extends StatelessWidget {
  const VersionLongPress({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // The same footprint as the child: a long press on the brand must not
      // change what the bar looks like or what it lays out.
      behavior: HitTestBehavior.opaque,
      onLongPress: () => showVersionSheet(context),
      child: child,
    );
  }
}

/// The build, and the way to the checks.
///
/// [lastCheck] is the seam a test (and the screenshot harness) uses to show the
/// sheet in a state the phone only reaches when something goes wrong.
Future<void> showVersionSheet(
  BuildContext context, {
  Future<LastCheck?> Function()? lastCheck,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => VersionSheet(lastCheck: lastCheck),
  );
}

class VersionSheet extends StatelessWidget {
  const VersionSheet({super.key, this.lastCheck});

  final Future<LastCheck?> Function()? lastCheck;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    return Dialog(
      backgroundColor: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: t.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'ASTRUCT',
                  style: ts(context, size: 15, weight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(installedStamp, style: ts(context, size: 12, color: t.muted)),
                const SizedBox(height: 10),
                LastCheckLine(read: lastCheck ?? CheckLog.read),
                const SizedBox(height: 14),
                const DiagnosticsSelfTestButton(),
                const SizedBox(height: 10),
                const ProjectTransfer(),
                const SizedBox(height: 14),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      uiText('Close', ar: ar),
                      style: ts(context, size: 12.5, color: t.muted),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
