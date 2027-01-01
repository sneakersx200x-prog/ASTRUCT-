import 'package:flutter/material.dart';

import '../data/nav_items.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/brand_mark.dart';
import '../widgets/pressable.dart';
import '../widgets/segmented.dart';
import '../screens/tools/feedback_card.dart';

/// The bar names the page, not the nav item.
///
/// A nav item is short because the sidebar has to hold it; the page says its own
/// title at the top and the bar has to agree with it. The bar used to borrow the
/// nav's word, so renaming a nav item silently renamed a page.
String _pageTitle(BuildContext context, String navId, bool ar) {
  switch (navId) {
    case 'dashboard':
      // The dictionary, not a literal: the bar and the page it names read the
      // same key, and 'لوحة النتائج' (a results board) is not a dashboard.
      return tr('Project dashboard');
    default:
      return Nav.byId(navId).label(ar);
  }
}

/// Top bar. [compact] = phone layout (brand + title + two actions).
class TopBar extends StatelessWidget {
  const TopBar({Key? key, required this.compact}) : super(key: key);

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final bool ar = context.isAr;
    final double width = MediaQuery.sizeOf(context).width;
    final String page = _pageTitle(context, app.navId, ar);

    final Widget themeBtn = _IconBtn(
      icon: t.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      tooltip: context.tr('Toggle theme', 'تبديل الوضع'),
      onTap: app.toggleTheme,
    );
    // The door to the settings page, in the bar he was already looking at: the
    // language and the theme were two buttons here, and the page they belong to
    // had no way in from any screen.
    final Widget settingsBtn = _IconBtn(
      icon: Icons.settings_outlined,
      tooltip: context.tr('Settings', 'الإعدادات'),
      onTap: () => app.setNav('settings'),
    );
    final Widget bellBtn = _IconBtn(
      icon: Icons.notifications_none_rounded,
      tooltip: context.tr('Notifications', 'الإشعارات'),
      dot: true,
      onTap: () {},
    );

    // The defect report, from wherever he is. The card writes the page it was
    // opened on and the pages behind it, and it lived only on the tools page,
    // so every report said tools. It opens in a sheet rather than on a page of
    // its own: navigating would put the report's own page last in the trail,
    // which is the same defect one step over.
    final Widget reportBtn = _IconBtn(
      icon: Icons.bug_report_outlined,
      tooltip: context.tr('Report a defect', 'بلّغ عن عيب'),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (BuildContext c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(child: const FeedbackCard()),
          ),
        ),
      ),
    );

    if (compact) {
      return Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: t.bg,
          border: Border(bottom: BorderSide(color: t.border)),
        ),
        child: Row(
          children: <Widget>[
            if (context.app.canGoBack) ...<Widget>[
              const _BackButton(),
              const SizedBox(width: 8),
            ],
            const BrandMark(size: 30),
            const SizedBox(width: 10),
            Expanded(
              // The page's name is never cut in the header: it shrinks to the
              // width it has.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  page,
                  maxLines: 1,
                  style: ts(context, size: 17, weight: FontWeight.w700),
                ),
              ),
            ),
            Pressable(
              onTap: () => app.setArabic(!ar),
              radius: 10,
              color: t.surface,
              border: Border.all(color: t.border),
              child: SizedBox(
                width: 42,
                height: 38,
                child: Center(
                  child: Text(
                    ar ? 'EN' : 'ع',
                    style: ts(context, size: ar ? 12.5 : 15, weight: FontWeight.w700, color: t.muted),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            themeBtn,
            const SizedBox(width: 8),
            settingsBtn,
            const SizedBox(width: 8),
            bellBtn,
            const SizedBox(width: 8),
            reportBtn,
          ],
        ),
      );
    }

    final bool showSearch = width >= 1500;
    final TextStyle faint = ts(context, size: 13, color: t.faint);

    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: width >= 1280 ? 28 : 20),
      decoration: BoxDecoration(
        color: t.bg,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: <Widget>[
          if (context.app.canGoBack) ...<Widget>[
            const _BackButton(),
            const SizedBox(width: 10),
          ],
          // The breadcrumb is the project's own door: a reader asking "which
          // project am I in" is one tap from the list of them, and on a phone
          // that tap is the only one there is.
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => context.app.setNav('projects'),
              child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(text: context.tr('Projects', 'المشاريع'), style: faint),
                  TextSpan(text: '   /   ', style: faint),
                  TextSpan(
                    // The breadcrumb already says there is no project; this button says what it
          // does about it rather than repeating the state a third time.
          text: context.app.project?.name ?? tr('Choose a project'),
                    style: ts(context, size: 13, color: t.muted),
                  ),
                  TextSpan(text: '   /   ', style: faint),
                  TextSpan(text: page, style: ts(context, size: 13, weight: FontWeight.w600)),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            ),
          ),
          const SizedBox(width: 16),
          if (showSearch) ...<Widget>[
            const _SearchBox(),
            const SizedBox(width: 12),
          ],
          Segmented<bool>(
            options: const <SegOption<bool>>[
              SegOption<bool>(false, 'EN'),
              SegOption<bool>(true, 'عربي'),
            ],
            value: ar,
            onChanged: app.setArabic,
          ),
          const SizedBox(width: 10),
          themeBtn,
          const SizedBox(width: 8),
          bellBtn,
          const SizedBox(width: 8),
          reportBtn,
          const SizedBox(width: 12),
          _ExportButton(label: context.tr('Export report', 'تصدير التقرير')),
        ],
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({
    Key? key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.dot = false,
  }) : super(key: key);

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Pressable(
      onTap: onTap,
      radius: 10,
      color: t.surface,
      border: Border.all(color: t.border),
      tooltip: tooltip,
      child: SizedBox(
        width: 38,
        height: 38,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Icon(icon, size: 18, color: t.muted),
            if (dot)
              PositionedDirectional(
                top: 9,
                end: 10,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: t.rose,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.surface, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Container(
      width: 300,
      height: 38,
      padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.search, size: 18, color: t.faint),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.tr('Search modules, elements…', 'ابحث في الوحدات والعناصر…'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(context, size: 13, color: t.faint),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: t.border),
            ),
            child: Text('Ctrl K', style: ts(context, size: 10.5, weight: FontWeight.w600, color: t.faint)),
          ),
        ],
      ),
    );
  }
}

class _ExportButton extends StatelessWidget {
  const _ExportButton({Key? key, required this.label}) : super(key: key);

  final String label;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return SizedBox(
      height: 38,
      child: Pressable(
        onTap: () {},
        radius: 10,
        color: t.inverse,
        hoverColor: t.inverse.op(0.88),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.file_download_outlined, size: 17, color: t.onInverse),
              const SizedBox(width: 8),
              Text(label, maxLines: 1, style: ts(context, size: 13, weight: FontWeight.w600, color: t.onInverse)),
            ],
          ),
        ),
      ),
    );
  }
}


/// The way back, on every screen that was reached from another one.
///
/// The shell sets a page rather than pushing a route, so the browser's own back
/// arrow does not exist here: without this the reader who opens Columns from
/// the modules list has no way to return to it, and the platform's back would
/// leave the app. The arrow flips with the reading direction, so in Arabic it
/// points right, which is the direction the reader came from.
class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Pressable(
      onTap: () => context.app.goBack(),
      radius: 10,
      color: t.surface,
      border: Border.all(color: t.border),
      child: SizedBox(
        width: 38,
        height: 34,
        child: Center(
          child: Icon(Icons.arrow_back, size: 18, color: t.text),
        ),
      ),
    );
  }
}
