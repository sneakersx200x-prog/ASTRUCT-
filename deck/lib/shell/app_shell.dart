import 'package:flutter/material.dart';

import '../data/nav_items.dart';
import '../screens/dashboard_screen.dart';
import '../screens/inputs_screen.dart';
import '../screens/placeholder_screen.dart';
import '../screens/projects_screen.dart';
import '../screens/flat_slab_screen.dart';
import '../screens/slab/slab_screen.dart';
import '../diagnostics/frame_log.dart' show timeFirstFrame;
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/field_door.dart';
import '../widgets/save_banner.dart';
import 'bottom_nav.dart';
import 'sidebar.dart';
import 'top_bar.dart';
import 'routes.dart';

/// Responsive frame: sidebar (280) / rail (76) / bottom bar, top bar, page.
class AppShell extends StatelessWidget {
  const AppShell({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    // The platform's back walks the trail before it leaves the app: a reader
    // three pages deep who presses back expects the page he came from, not the
    // home screen of his phone.
    return PopScope(
      canPop: !app.canGoBack,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) app.goBack();
      },
      child: _shell(context),
    );
  }

  Widget _shell(BuildContext context) {
    final AppState app = context.app;
    // The first frame of a screen, timed where it happens: from the build that
    // opens it to the end of the frame that draws it. One stopwatch per
    // navigation, recorded whether or not the build was made to be measured.
    timeFirstFrame(app.navId);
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
        // The page's own door: a card that names a field sets
        // `AppState.pendingField` and the page opens at that field instead of
        // at its top. Wrapped here, once, so every page the app can open has
        // it and no page has to know the card exists.
        child: FieldDoorScope(
          key: ValueKey<String>('door-${app.navId}'),
          child: screenFor(app.navId) ??
              PlaceholderScreen(item: Nav.byId(app.navId)),
        ),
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
