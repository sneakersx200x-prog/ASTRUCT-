import 'package:flutter/material.dart';

import '../report/identity.dart';
import '../data/models.dart';
import '../data/nav_items.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/brand_mark.dart';
import '../widgets/pressable.dart';
import 'routes.dart';
import '../engine/input/project/storage_keys.dart';

/// Left navigation. [expanded] = 280 px with labels, otherwise a 76 px rail.
class Sidebar extends StatelessWidget {
  const Sidebar({Key? key, required this.expanded}) : super(key: key);

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    final AppState app = context.app;

    final List<Widget> navChildren = <Widget>[];
    for (final NavGroup g in Nav.groups) {
      if (expanded) {
        navChildren.add(
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 18, 10, 6),
            child: Text(
              g.label(ar).toUpperCase(),
              style: ts(context, size: 10.5, weight: FontWeight.w600, color: t.faint, spacing: ar ? 0 : 0.9),
            ),
          ),
        );
      } else {
        navChildren.add(const SizedBox(height: 8));
      }
      for (final NavItem item in g.items) {
        navChildren.add(
          _NavTile(
            item: item,
            expanded: expanded,
            selected: app.navId == item.id,
            // A row whose id opens no screen is not offered: it says it is not
            // in this build and it does not press. A row that presses and opens
            // an empty page is the reader's evidence that the app is broken.
            onTap: navIdRouted(item.id) ? () => app.setNav(item.id) : null,
          ),
        );
      }
    }

    return Container(
      width: expanded ? 280 : 76,
      decoration: BoxDecoration(
        color: t.bg,
        border: BorderDirectional(end: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Brand(expanded: expanded),
            _ProjectSwitcher(expanded: expanded),
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 14, vertical: 2),
                children: navChildren,
              ),
            ),
            _Footer(expanded: expanded),
          ],
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({Key? key, required this.expanded}) : super(key: key);

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    if (!expanded) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(0, 18, 0, 14),
        child: Center(child: BrandMark(size: 38)),
      );
    }
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 16, 14),
      child: Row(
        children: <Widget>[
          const BrandMark(size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  kAppName,
                  style: ts(context, size: 16, weight: FontWeight.w800, spacing: 1.6, height: 1.1),
                ),
                const SizedBox(height: 3),
                Text(
                  context.tr('RC DESIGN & TAKEOFF', 'تصميم وحصر خرسانة'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context, size: 10, weight: FontWeight.w500, color: t.faint, spacing: context.isAr ? 0 : 0.8),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectSwitcher extends StatelessWidget {
  const _ProjectSwitcher({Key? key, required this.expanded}) : super(key: key);

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;

    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Pressable(
          onTap: () {},
          radius: 12,
          color: t.surface,
          border: Border.all(color: t.border),
          tooltip: context.app.project?.name ?? tr('No project open'),
          child: SizedBox(
            height: 44,
            child: Center(child: Icon(Icons.apartment_outlined, size: 19, color: t.muted)),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Pressable(
        onTap: () {},
        radius: 12,
        color: t.surface,
        border: Border.all(color: t.border),
        padding: const EdgeInsets.all(10),
        child: Row(
          children: <Widget>[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: t.border),
              ),
              child: Icon(Icons.apartment_outlined, size: 17, color: t.muted),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    context.app.project?.name ?? tr('No project open'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(context, size: 13, weight: FontWeight.w600, height: 1.2),
                  ),
                  const SizedBox(height: 2),
                  // With no project open the line above already says so; the
                  // second line says what to do about it instead of repeating
                  // the same sentence under itself.
                  Text(
                    context.app.project == null
                        ? tr('Open or create one')
                        : '${context.app.project!.numberAt(StorageKey.modelFloors)?.toInt() ?? '—'} ${tr('Floors')} · '
                            '${context.app.project!.numbersAt(StorageKey.modelXSpans, const <double>[]).fold<double>(0, (double a, double b) => a + b).toStringAsFixed(0)} × '
                            '${context.app.project!.numbersAt(StorageKey.modelYSpans, const <double>[]).fold<double>(0, (double a, double b) => a + b).toStringAsFixed(0)} m',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(context, size: 11.5, color: t.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.unfold_more, size: 16, color: t.faint),
          ],
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    Key? key,
    required this.item,
    required this.expanded,
    required this.selected,
    required this.onTap,
  }) : super(key: key);

  final NavItem item;
  final bool expanded;
  final bool selected;

  /// Null when this row opens no screen: the tile is drawn, it says it is not
  /// in this build, and it does not press.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    final bool routed = onTap != null;
    final Color fg = selected ? t.text : (routed ? t.muted : t.faint);
    final Color bg = selected ? t.hover : Colors.transparent;
    final BoxBorder? border = selected ? Border.all(color: t.border) : Border.all(color: Colors.transparent);

    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Pressable(
          onTap: onTap,
          radius: 11,
          color: bg,
          border: border,
          tooltip: routed ? item.label(ar) : '${item.label(ar)} · ${tr('Not in this build')}',
          child: SizedBox(
            height: 42,
            child: Center(child: Icon(item.icon, size: 19, color: fg)),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 1),
      child: Pressable(
        onTap: onTap,
        radius: 10,
        color: bg,
        border: border,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: SizedBox(
          // 32, not 38: the deck fits twelve places and three group headings in
          // an 810 window with the footer in view. Twelve tiles at 38 pushed the
          // last one under the development-build card.
          height: 32,
          child: Row(
            children: <Widget>[
              Icon(item.icon, size: 18, color: fg),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  item.label(ar),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context, size: 13.5, weight: selected ? FontWeight.w600 : FontWeight.w500, color: fg),
                ),
              ),
              if (selected)
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: t.text, shape: BoxShape.circle),
                )
              else if (!routed)
                Text(
                  tr('Not in this build'),
                  style: ts(context, size: 9.5, color: t.faint),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({Key? key, required this.expanded}) : super(key: key);

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;

    final Widget avatar = Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: t.inverse,
        shape: BoxShape.circle,
      ),
      child: Text(
        ar ? Ownership.monogramAr : Ownership.monogramEn,
        style: ts(context, size: ar ? 14 : 11.5, weight: FontWeight.w700, color: t.onInverse),
      ),
    );

    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Tooltip(
              message: context.tr('Development build · not code-verified', 'نسخة تطوير · غير معتمدة بالكود'),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t.warn.op(0.10),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: t.warn.op(0.30)),
                ),
                child: Icon(Icons.warning_amber_rounded, size: 19, color: t.warn),
              ),
            ),
            const SizedBox(height: 12),
            avatar,
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.warn.op(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.warn.op(0.28)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(Icons.warning_amber_rounded, size: 17, color: t.warn),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        context.tr('Development build', 'نسخة تطوير'),
                        style: ts(context, size: 12, weight: FontWeight.w700, color: t.warn, height: 1.2),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        context.tr('Not code-verified. Review required.', 'غير معتمدة بالكود. مراجعة مطلوبة.'),
                        style: ts(context, size: 11.5, color: t.muted, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              avatar,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      ar ? Ownership.nameAr : Ownership.nameEn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(context, size: 12.5, weight: FontWeight.w600, height: 1.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr('Designer', 'المهندس المصمم'),
                      style: ts(context, size: 11, color: t.faint),
                    ),
                  ],
                ),
              ),
              Icon(Icons.more_horiz, size: 18, color: t.faint),
            ],
          ),
        ],
      ),
    );
  }
}
