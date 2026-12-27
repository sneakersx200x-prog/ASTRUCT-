import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../state/app_state.dart';

/// Text style factory. Uses Inter (English) / IBM Plex Sans Arabic (Arabic)
/// from google_fonts with the exact weight requested, so w500/w600/w700 are
/// real font files and not synthesised bold. Falls back to the theme font.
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
