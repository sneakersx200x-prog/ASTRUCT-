import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../state/app_state.dart';

/// Text style factory. Inter for English, IBM Plex Sans Arabic for Arabic, both
/// bundled rather than fetched, at the weight the caller asks for.
///
/// That sentence is only worth writing because something holds it: the four
/// Arabic weights are four files in the pubspec, and Inter is one variable file
/// whose wght axis the engine sets, so w500/w600/w700 are a heavier face and
/// not the 400 face drawn again. test/guards/font_weights_test.dart measures
/// both, and goes red on the day either stops being true.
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
