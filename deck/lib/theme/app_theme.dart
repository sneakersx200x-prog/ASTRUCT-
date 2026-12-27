import 'package:flutter/material.dart';

import 'tokens.dart';

class AppTheme {
  AppTheme._();

  /// [webFonts] = false skips Google Fonts (used by tests / offline builds).
  static ThemeData build(Brightness brightness, {required bool isAr, bool webFonts = true}) {
    final AppTokens t = brightness == Brightness.dark ? AppTokens.dark : AppTokens.light;

    final TextTheme base = ThemeData(brightness: brightness, useMaterial3: true).textTheme;
    TextTheme tt = base;
    tt = tt.apply(bodyColor: t.text, displayColor: t.text);

    // fromSeed + copyWith works on every stable Flutter 3.x.
    final ColorScheme scheme = ColorScheme.fromSeed(seedColor: t.inverse, brightness: brightness).copyWith(
      primary: t.inverse,
      onPrimary: t.onInverse,
      secondary: t.muted,
      onSecondary: t.onInverse,
      error: t.fail,
      onError: t.onInverse,
      surface: t.surface,
      onSurface: t.text,
      outline: t.border,
    );

    // The faces are bundled, not fetched: the app has to work with no network,
    // and a page whose words depend on a download is a page of empty boxes the
    // first time it is opened offline.
    tt = tt.apply(
      fontFamily: isAr ? 'IBM Plex Sans Arabic' : 'Inter',
      fontFamilyFallback: const <String>['IBM Plex Sans Arabic', 'Inter'],
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: t.bg,
      canvasColor: t.bg,
      textTheme: tt,
      primaryTextTheme: tt,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      dividerColor: t.border,
      visualDensity: VisualDensity.compact,
      extensions: <ThemeExtension<dynamic>>[t],
    );
  }
}
