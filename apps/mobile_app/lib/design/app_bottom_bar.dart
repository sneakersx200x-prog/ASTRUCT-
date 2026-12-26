// The bar at the foot of every screen.
//
// The drawer is how a reader moves sideways from where they are; the bar is how
// they move between the four places the app is made of. Both are on every
// screen, because a reader who has to go back to the home screen to change
// direction is a reader doing the app's work for it.
//
// One bar, not one per screen: the home screen's bar and a sheet's bar were
// built twice, and a bar built twice is a bar that reads differently on the two
// halves of the same app.
//
// No "add project" here. Starting a project is the first thing the home screen
// offers, beside the project card, and it was buried in the bar behind the
// projects list - two taps and a screen away from the one thing the page is
// about.
import 'package:material_ui/material_ui.dart';

import '../app_route.dart';
import '../l10n.dart';
import 'modules_page.dart';
import '../projects_screen.dart';
import '../settings_screen.dart';
import 'tokens.dart';
import '../tools_screen.dart';

class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, this.current});

  /// The item that reads as the screen the reader is on. Null on a screen that
  /// is none of the four, where every item is a way out and none is "here".
  final String? current;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.groundTop,
        border: Border(top: BorderSide(color: context.palette.hairline)),
      ),
      child: SafeArea(
        top: false,
        // The bar's height is its content's, not a number: at 2.0 text the
        // labels wrap to two lines and the 60 px box cut the second line off
        // the bottom of the screen. 60 is the floor it falls back to at 1.0.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          // The five labels scale, but only so far: "Modules" at 2.0 is 74 px
          // and the item is 72, so the word broke in the middle ("Module" and a
          // lone "s" under it). A bar label is a signpost, not a paragraph -
          // Flutter's own NavigationBar caps its labels the same way - so the
          // cap is here, and the bar still grows if a label ever needs it.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Row(
              children: [
                Expanded(
                  child: AppBottomBarItem(
                    icon: Icons.home_rounded,
                    label: tr('Home'),
                    active: current == 'home',
                    // The home screen is the first route: returning to it is
                    // popping the stack, not pushing a second copy of the app.
                    onTap: current == 'home'
                        ? null
                        : () =>
                              Navigator.of(context).popUntil((r) => r.isFirst),
                  ),
                ),
                Expanded(
                  child: AppBottomBarItem(
                    key: const ValueKey('bar-modules'),
                    icon: Icons.apps,
                    label: tr('Modules'),
                    active: current == 'modules',
                    onTap: () =>
                        Navigator.of(context)
                            .push(appRoute<void>((_) => const ModulesPage())),
                  ),
                ),
                Expanded(
                  child: AppBottomBarItem(
                    key: const ValueKey('bar-projects'),
                    icon: Icons.folder_outlined,
                    label: tr('Projects'),
                    active: current == 'projects',
                    onTap: () => Navigator.of(context)
                        .push(appRoute<void>((_) => const ProjectsScreen())),
                  ),
                ),
                Expanded(
                  child: AppBottomBarItem(
                    key: const ValueKey('bar-tools'),
                    icon: Icons.build_outlined,
                    label: tr('Tools'),
                    active: current == 'tools',
                    onTap: () =>
                        Navigator.of(context)
                            .push(appRoute<void>((_) => const ToolsScreen())),
                  ),
                ),
                Expanded(
                  child: AppBottomBarItem(
                    key: const ValueKey('bar-settings'),
                    icon: Icons.settings_outlined,
                    label: tr('Settings'),
                    active: current == 'settings',
                    onTap: () => Navigator.of(context)
                        .push(appRoute<void>((_) => const SettingsScreen())),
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

class AppBottomBarItem extends StatelessWidget {
  const AppBottomBarItem({
    super.key,
    required this.icon,
    required this.label,
    this.active = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? MColors.blue500 : const Color(0xFF7C8FA6);
    // An item with no screen behind it is a label, not a button: it is inert
    // and it does not swallow a tap that would otherwise do nothing.
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              // The label is Arabic and this style named no family at all, so the
              // bar fell to the platform face while every other Arabic word on
              // the screen was set in the theme's. The theme's chain, in full.
              fontFamily: 'Manrope',
              fontFamilyFallback: const [
                'IBMPlexSansArabic',
                'NotoSansMath',
                'NotoSansArabic',
              ],
              fontSize: 9.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return body;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: body,
    );
  }
}
