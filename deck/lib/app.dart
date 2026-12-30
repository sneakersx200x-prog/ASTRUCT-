import 'report/identity.dart';
import 'package:flutter/material.dart';

import 'diagnostics/feedback_capture.dart';
import 'shell/app_shell.dart';
import 'splash/splash_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

/// The app's navigator, held here so the launch half of the update check can
/// put its notice in front of whatever screen is up.
///
/// The check runs from `main`, before the first frame, and a notice that arrives
/// before the app has a navigator would be dropped in silence; the gate waits on
/// this key instead of guessing.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Root widget. [webFonts] = false disables Google Fonts (tests / offline).
class AstructApp extends StatefulWidget {
  const AstructApp({Key? key, this.webFonts = true, this.state}) : super(key: key);

  final bool webFonts;

  /// The state the app runs on, when the caller has already built it from the
  /// phone's own settings ([AppState.fromDisk]). Null in a test that wants a
  /// plain in-memory app.
  final AppState? state;

  @override
  State<AstructApp> createState() => _AstructAppState();
}

class _AstructAppState extends State<AstructApp> {
  late final AppState _state = widget.state ?? AppState(webFonts: widget.webFonts, computeOffMain: true);

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: Builder(
        builder: (BuildContext context) {
          final AppState s = AppScope.of(context);
          return MaterialApp(
            navigatorKey: appNavigatorKey,
            debugShowCheckedModeBanner: false,
            title: kAppName,
            // The theme changes on the tap, not over the next fifth of a
            // second. MaterialApp animates a theme change by default, so the
            // words arrived at once and the colours followed: the reader taps,
            // sees the same page, and watches it arrive. One tap, one frame is
            // what the settings setters already promise - "the screen changes
            // on the tap, and the file follows" - and the animation was the one
            // place that did not keep it.
            themeAnimationDuration: Duration.zero,
            themeMode: s.themeMode,
            theme: AppTheme.build(Brightness.light, isAr: s.isAr, webFonts: widget.webFonts),
            darkTheme: AppTheme.build(Brightness.dark, isAr: s.isAr, webFonts: widget.webFonts),
            // RTL without flutter_localizations: wrap the whole app.
            builder: (BuildContext context, Widget? child) {
              return Directionality(
                textDirection: s.isAr ? TextDirection.rtl : TextDirection.ltr,
                // The one boundary a defect report photographs. Without it the
                // report carries the words and the log but no picture, which is
                // the half that shows him what he was looking at.
                child: RepaintBoundary(
                  key: kAppBoundaryKey,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: const _SplashGate(),
          );
        },
      ),
    );
  }
}

/// Shows the intro once per cold start, then the app.
class _SplashGate extends StatefulWidget {
  const _SplashGate();

  @override
  State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate> {
  bool _seen = false;

  @override
  Widget build(BuildContext context) {
    if (_seen) return const AppShell();
    return SplashScreen(onDone: () => setState(() => _seen = true));
  }
}
