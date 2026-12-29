// The modules page: every row of the nav, in its own group, each opening its
// own screen.
//
// The rows are `Nav.all` - the same list the sidebar draws - so this page
// cannot offer a module the shell does not have, and a row added to the nav
// appears here without a second edit. It exists because a phone has no sidebar:
// the bottom bar carries five shortcuts, and the other twenty-odd modules had
// no door at all until this page.
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/nav_items.dart';
import '../l10n/l10n.dart';
import '../painters/module_mark_painter.dart';
import '../shell/routes.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

class ModulesScreen extends StatelessWidget {
  const ModulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(tr('Modules page'),
            style: ts(context, size: 20, weight: FontWeight.w600, color: t.text)),
        const SizedBox(height: 6),
        Text(tr('Every screen this build has, in the order the sidebar offers them'),
            style: ts(context, size: 12.5, color: t.muted)),
        const SizedBox(height: 8),
        const ModuleList(showGroups: true),
      ],
    );
  }
}

/// The nav's rows as a list a thumb can hit.
///
/// Used by this page and by the dashboard's card, so the two cannot disagree
/// about what the app has: the card used to print a counter of a parallel list
/// while the sidebar held the real rows, and a reader saw two answers to the
/// same question on the same morning.
class ModuleList extends StatelessWidget {
  const ModuleList({super.key, this.showGroups = true});

  final bool showGroups;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<Widget> out = <Widget>[];
    for (final NavGroup g in Nav.groups) {
      if (showGroups) {
        out.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text(g.label(context.isAr),
              style: ts(context, size: 12.5, weight: FontWeight.w700, color: t.muted)),
        ));
      }
      for (final NavItem item in g.items) {
        out.add(ModuleRow(item: item));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out);
  }
}

/// One row: the module's mark, its name, and whether it opens.
///
/// A row that opens nothing says so and still opens: its page names what the
/// build is missing, which is information the reader asked for by tapping.
class ModuleRow extends StatelessWidget {
  const ModuleRow({super.key, required this.item});

  final NavItem item;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final bool wired = navIdRouted(item.id);
    return InkWell(
      onTap: () => app.setNav(item.id),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: <Widget>[
            // The module's own mark where it has one, its icon where it does
            // not: a list of eight drawings says what the app designs, and a
            // list of eight folders says what the menu holds.
            SizedBox(
              width: 24,
              height: 24,
              child: hasModuleMark(item.id)
                  ? CustomPaint(
                      painter: ModuleMarkPainter(
                        id: item.id,
                        ink: wired ? t.blue : t.faint,
                        steel: wired ? t.rose : t.faint,
                      ),
                    )
                  : Icon(item.icon, size: 20, color: wired ? t.blue : t.faint),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(item.label(context.isAr),
                  style: ts(context, size: 13.5,
                      weight: FontWeight.w600, color: t.text)),
            ),
            if (!wired)
              Text(tr('not wired yet'),
                  style: ts(context, size: 10.5, color: t.warn)),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right, size: 18, color: t.faint),
          ],
        ),
      ),
    );
  }
}
