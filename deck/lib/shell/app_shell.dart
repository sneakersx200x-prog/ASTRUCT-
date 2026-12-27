import 'package:flutter/material.dart';

import '../data/nav_items.dart';
import '../screens/dashboard_screen.dart';
import '../screens/inputs_screen.dart';
import '../screens/pile_cap_screen.dart';
import '../screens/placeholder_screen.dart';
import '../screens/projects_screen.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/save_banner.dart';
import 'bottom_nav.dart';
import 'sidebar.dart';
import 'top_bar.dart';

/// Responsive frame: sidebar (280) / rail (76) / bottom bar, top bar, page.
class AppShell extends StatelessWidget {
  const AppShell({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final ScreenClass sc = context.screenClass;
    final AppTokens t = context.tokens;

    final Widget page = AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      // Default layout is a loose, centred Stack: a short page (the dashboard on a
      // tall window) would float in the middle. Expand so pages fill the area.
      layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
        fit: StackFit.expand,
        children: <Widget>[...previous, if (current != null) current],
      ),
      child: KeyedSubtree(
        key: ValueKey<String>(app.navId),
        child: app.navId == 'projects'
            ? const ProjectsScreen()
            : app.navId == 'dashboard'
            ? const DashboardScreen()
            : app.navId == 'inputs'
            ? const InputsScreen()
            : app.navId == 'caps'
            ? const PileCapScreen()
            : PlaceholderScreen(item: Nav.byId(app.navId)),
      ),
    );

    if (sc == ScreenClass.mobile) {
      return Scaffold(
        backgroundColor: t.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const TopBar(compact: true),
              // Every screen in this build shows the mock banner, not the
              // dashboard alone: a card that prints 417 kg/m3 on a screen of
              // its own is not covered by a strip that sits over another one.
              const MockBanner(),
              // The store's own answer, on every screen: a save that failed is
              // not allowed to be invisible because the reader moved on.
              const SaveBanner(),
              Expanded(child: page),
            ],
          ),
        ),
        bottomNavigationBar: const BottomNav(),
      );
    }

    return Scaffold(
      backgroundColor: t.bg,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Sidebar(expanded: sc == ScreenClass.desktop),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const TopBar(compact: false),
                const SaveBanner(),
                Expanded(child: page),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One line, on every screen: the numbers in this build are sample data.
///
/// The deck is the interface and nothing else - no engine, no calculation - and
/// a figure like 417 kg/m3 that looks like a mix design is the one thing a
/// reader could carry into a real job. The strip says which it is, and it says
/// it on the screen the figure is on.
class MockBanner extends StatelessWidget {
  const MockBanner({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      color: t.warn.withOpacity(0.12),
      child: Row(
        children: <Widget>[
          Icon(Icons.info_outline, size: 14, color: t.warn),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'بيانات تجريبية — مش حساب تصميم',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: t.warn,
                letterSpacing: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
