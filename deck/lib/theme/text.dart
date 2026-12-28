import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../state/app_state.dart';

/// Text style factory. Uses Inter (English) / IBM Plex Sans Arabic (Arabic)
/// from google_fonts with the exact weight requested, so w500/w600/w700 are
/// real font files and not synthesised bold. Falls back to the theme font.
/// The app's one text-style helper.
///
/// The name is short because it is used on almost every line of every screen,
/// and that is also why it must not be reused: a local called `ts` shadows this
/// function for the rest of the method. The shape that did it twice in this
/// repository was `final double? ts = _at('ld_t')` - a slab thickness - and the
/// compiler then reported every `ts(context, ...)` below it as "the function
/// can't be unconditionally invoked because it can be 'null'", which names the
/// call and not the shadow. tool/no_shadowed_ts.py fails the build on a local
/// with this name, so the next person reads the rule instead of the error.
TextStyle ts(
  BuildContext context, {
  double size = 13,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
  double? spacing,
  bool tnum = false,
}) {
  final AppState app = context.app;
  final TextStyle base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
  final TextStyle style = base.copyWith(
    fontSize: size,
    color: color ?? context.tokens.text,
    height: height,
    letterSpacing: spacing,
    fontFeatures: tnum ? const <FontFeature>[FontFeature.tabularFigures()] : null,
  );
  return style.copyWith(
    fontWeight: weight,
    fontFamily: app.isAr ? 'IBM Plex Sans Arabic' : 'Inter',
    fontFamilyFallback: const <String>['IBM Plex Sans Arabic', 'Inter'],
  );
}
