import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/module_status.dart';
import '../engine/input/text/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

/// The page a module shows before its screen exists.
///
/// It is not allowed to be one sentence on every module. The reader who lands
/// here is asking one question - what is missing, the engine or the screen -
/// and the answer is different on every page: the beam engine is thirteen
/// files, and the code tables have no module at all. [moduleStatus] holds that
/// answer per nav id, and the page shows it instead of a shrug.
///
/// Every sentence comes from the dictionary, so an Arabic reader reads Arabic:
/// the words are keys in `l10n.dart`, not Arabic typed beside English here.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({Key? key, required this.item}) : super(key: key);

  final NavItem item;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    final ModuleStatus? status = moduleStatus[item.id];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: t.border),
                  ),
                  child: Icon(item.icon, size: 28, color: t.muted),
                ),
                const SizedBox(height: 20),
                Text(
                  item.label(ar),
                  textAlign: TextAlign.center,
                  style: ts(context, size: 22, weight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                if (status == null)
                  Text(
                    tr(
                      'This module screen is the next step. Cards, charts and '
                      'tokens from the dashboard are reusable here.',
                    ),
                    textAlign: TextAlign.center,
                    style: ts(context, size: 13.5, color: t.muted, height: 1.5),
                  )
                else ...<Widget>[
                  // What is already there. The reader is told which half of the
                  // work is done before he is told which half is not.
                  Text(
                    tr(status.exists),
                    textAlign: TextAlign.center,
                    style: ts(context, size: 13.5, color: t.muted, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    tr('Still missing'),
                    textAlign: TextAlign.center,
                    style: ts(
                      context,
                      size: 11,
                      weight: FontWeight.w700,
                      color: t.warn,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr(status.missing),
                    textAlign: TextAlign.center,
                    style: ts(context, size: 13.5, height: 1.5),
                  ),
                ],
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: t.border),
                  ),
                  child: Text(
                    tr('Coming next'),
                    style: ts(
                      context,
                      size: 12,
                      weight: FontWeight.w600,
                      color: t.muted,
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
