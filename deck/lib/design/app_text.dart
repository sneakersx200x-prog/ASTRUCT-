import 'package:flutter/material.dart';

import '../engine/input/text/reference.dart';

/// The only text on a screen.
///
/// Every line that reaches pixels goes through `display()`, so a reference in
/// an Arabic line cannot print with its dash flipped. The direction is read
/// from the widget tree, not passed by the caller: a caller that has to decide
/// is a caller that can decide wrong, and 67 of them is 67 chances to.
///
/// The parameters are `Text`'s own, so moving a line here is mechanical.
class AppText extends StatelessWidget {
  const AppText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.selectionColor,
  });

  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final Color? selectionColor;

  @override
  Widget build(BuildContext context) {
    final TextDirection direction = textDirection ?? Directionality.of(context);
    return Text(
      display(data, rtl: direction == TextDirection.rtl),
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: direction,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      textWidthBasis: textWidthBasis,
      selectionColor: selectionColor,
    );
  }
}
