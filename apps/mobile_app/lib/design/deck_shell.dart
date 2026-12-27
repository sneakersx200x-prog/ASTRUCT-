// The frame every screen sits in, built from the ASTRUCT design deck.
//
// The deck draws the frame once and the screens inside it: a neutral chrome -
// black, white and grey - with the colour spectrum kept for data. The numbers
// here are the deck's: a 58 top bar on a phone and 68 on a wide window, a 62
// bottom bar, a 280 sidebar that becomes a 76 rail on a tablet.
//
// Two things are the owner's, not the deck's, and both are recorded rather than
// argued: the header carries six elements where the deck draws three, and the
// bottom bar carries six places where the deck draws five. The names are his.
import 'package:material_ui/material_ui.dart';

import 'system/tokens.dart';

/// Where the reader is, as the bottom bar and the sidebar understand it.
enum DeckPlace { project, projectData, modules, dashboard, tools, settings }

extension DeckPlaceName on DeckPlace {
  String get ar => const <DeckPlace, String>{
        DeckPlace.project: 'المشروع',
        DeckPlace.projectData: 'بيانات المشروع',
        DeckPlace.modules: 'المودولات',
        DeckPlace.dashboard: 'الداشبورد',
        DeckPlace.tools: 'الأدوات',
        DeckPlace.settings: 'الإعدادات',
      }[this]!;

  String get en => const <DeckPlace, String>{
        DeckPlace.project: 'Project',
        DeckPlace.projectData: 'Project data',
        DeckPlace.modules: 'Modules',
        DeckPlace.dashboard: 'Dashboard',
        DeckPlace.tools: 'Tools',
        DeckPlace.settings: 'Settings',
      }[this]!;

  IconData get icon => const <DeckPlace, IconData>{
        DeckPlace.project: Icons.folder_outlined,
        DeckPlace.projectData: Icons.dataset_outlined,
        DeckPlace.modules: Icons.grid_view_outlined,
        DeckPlace.dashboard: Icons.space_dashboard_outlined,
        DeckPlace.tools: Icons.handyman_outlined,
        DeckPlace.settings: Icons.settings_outlined,
      }[this]!;
}

/// Sidebar groups, in the deck's order.
const Map<String, List<DeckPlace>> kDeckGroups = <String, List<DeckPlace>>{
  'Workspace': <DeckPlace>[DeckPlace.project, DeckPlace.projectData, DeckPlace.modules, DeckPlace.dashboard],
  'Output': <DeckPlace>[DeckPlace.tools, DeckPlace.settings],
};

/// The width at which the sidebar gives way to the rail, and the rail to the
/// bottom bar. The deck's own breakpoints.
const double kDeckWide = 1280;
const double kDeckTablet = 720;

class DeckShell extends StatelessWidget {
  const DeckShell({
    super.key,
    required this.child,
    required this.title,
    this.subtitle,
    this.current,
    this.onPlace,
    this.onBack,
    this.arabic = true,
  });

  final Widget child;
  final String title;
  final String? subtitle;
  final DeckPlace? current;
  final ValueChanged<DeckPlace>? onPlace;
  final VoidCallback? onBack;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final double width = MediaQuery.sizeOf(context).width;
    final bool wide = width >= kDeckWide;
    final bool tablet = width >= kDeckTablet && width < kDeckWide;

    final Widget page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DeckTopBar(
          title: title,
          subtitle: subtitle,
          arabic: arabic,
          compact: width < kDeckTablet,
          onBack: onBack,
        ),
        Expanded(child: child),
      ],
    );

    if (wide || tablet) {
      return Directionality(
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          backgroundColor: p.background,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DeckSidebar(expanded: wide, current: current, onPlace: onPlace, arabic: arabic),
              Expanded(child: page),
            ],
          ),
        ),
      );
    }

    return Directionality(
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: p.background,
        body: SafeArea(bottom: false, child: page),
        bottomNavigationBar: DeckBottomBar(current: current, onPlace: onPlace, arabic: arabic),
      ),
    );
  }
}

/// The header: six controls and the page's name under them.
///
/// The deck draws three - the language, the theme and the bell. The owner asked
/// for six and named them: back, language, theme, bell, help, flag. His six are
/// what is drawn; the difference is written down, not argued.
class DeckTopBar extends StatelessWidget {
  const DeckTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.compact = true,
    this.arabic = true,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final bool compact;
  final bool arabic;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    return Container(
      height: compact ? 58 : 68,
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 20),
      decoration: BoxDecoration(
        color: p.background,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: <Widget>[
          _IconButton(icon: Icons.arrow_forward, onTap: onBack, compact: compact),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 15 : 16,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: p.textSecondary),
                  ),
              ],
            ),
          ),
          _Chip(text: arabic ? 'EN' : 'ع'),
          const SizedBox(width: 4),
          _IconButton(icon: Icons.dark_mode_outlined, compact: compact),
          const SizedBox(width: 4),
          _IconButton(icon: Icons.notifications_none_rounded, compact: compact, dot: true),
          const SizedBox(width: 4),
          _IconButton(icon: Icons.help_outline_rounded, compact: compact),
          const SizedBox(width: 4),
          _IconButton(icon: Icons.flag_outlined, compact: compact),
        ],
      ),
    );
  }
}

/// The bottom bar: the six places the owner named, in his order.
class DeckBottomBar extends StatelessWidget {
  const DeckBottomBar({super.key, this.current, this.onPlace, this.arabic = true});

  final DeckPlace? current;
  final ValueChanged<DeckPlace>? onPlace;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: <Widget>[
              for (final DeckPlace place in DeckPlace.values)
                Expanded(
                  child: _BottomTile(
                    place: place,
                    label: arabic ? place.ar : place.en,
                    selected: place == current,
                    onTap: onPlace == null ? null : () => onPlace!(place),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomTile extends StatelessWidget {
  const _BottomTile({
    required this.place,
    required this.label,
    required this.selected,
    this.onTap,
  });

  final DeckPlace place;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final Color fg = selected ? p.textPrimary : p.textSecondary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 2,
            width: selected ? 24 : 0,
            decoration: BoxDecoration(
              color: p.textPrimary,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(2)),
            ),
          ),
          const SizedBox(height: 8),
          Icon(place.icon, size: 20, color: fg),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// The sidebar, 280 wide, and the rail it becomes on a tablet, 76.
class DeckSidebar extends StatelessWidget {
  const DeckSidebar({
    super.key,
    required this.expanded,
    this.current,
    this.onPlace,
    this.arabic = true,
  });

  final bool expanded;
  final DeckPlace? current;
  final ValueChanged<DeckPlace>? onPlace;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    return Container(
      width: expanded ? 280 : 76,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(left: BorderSide(color: p.border), right: BorderSide(color: p.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 68,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(color: p.textPrimary, borderRadius: BorderRadius.circular(7)),
                    child: Center(
                      child: Text(
                        'A',
                        style: TextStyle(color: p.background, fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ),
                  ),
                  if (expanded) ...<Widget>[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'ASTRUCT',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textPrimary),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Divider(height: 1, color: p.border),
          for (final MapEntry<String, List<DeckPlace>> group in kDeckGroups.entries) ...<Widget>[
            if (expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
                child: Text(
                  arabic
                      ? (group.key == 'Workspace' ? 'مساحة العمل' : 'المخرجات')
                      : group.key.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
              ),
            for (final DeckPlace place in group.value) _SidebarRow(
              place: place,
              label: arabic ? place.ar : place.en,
              selected: place == current,
              expanded: expanded,
              onTap: onPlace == null ? null : () => onPlace!(place),
            ),
          ],
        ],
      ),
    );
  }
}

class _SidebarRow extends StatelessWidget {
  const _SidebarRow({
    required this.place,
    required this.label,
    required this.selected,
    required this.expanded,
    this.onTap,
  });

  final DeckPlace place;
  final String label;
  final bool selected;
  final bool expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final Color fg = selected ? p.textPrimary : p.textSecondary;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: expanded ? 10 : 14, vertical: 2),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 38,
          padding: EdgeInsets.symmetric(horizontal: expanded ? 10 : 0),
          decoration: BoxDecoration(
            color: selected ? p.surfaceAlt : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: <Widget>[
              Icon(place.icon, size: 18, color: fg),
              if (expanded) ...<Widget>[
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({required this.icon, this.onTap, this.compact = true, this.dot = false});

  final IconData icon;
  final VoidCallback? onTap;
  final bool compact;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final double size = compact ? 32 : 38;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: p.border),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Icon(icon, size: compact ? 16 : 18, color: p.textSecondary),
            if (dot)
              Positioned(
                top: 7,
                left: 8,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: p.error,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.surface, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: p.border),
      ),
      child: Center(
        child: Text(
          text,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textSecondary),
        ),
      ),
    );
  }
}
