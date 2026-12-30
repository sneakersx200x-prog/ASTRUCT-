// A line drawn in the direction it was written in.
//
// An Arabic page sets every line in a right-to-left paragraph, and an English
// sentence printed inside one is then laid out from the right: its words keep
// their order only because the string carries its own isolate, and the lines
// still break from the wrong edge and end up flush to the wrong side. The same
// goes the other way - an Arabic sentence on a page set in English.
//
// This is not a translation and not a per-page switch. The direction comes from
// the line itself, from its first strong character, so one page prints its
// Arabic lines right to left and its English lines and its equations left to
// right, each wrapping from the edge it is read from.
//
// The line's own units are isolated here as well ([ltrRefs]), because a line a
// screen builds by joining an Arabic label to a number never passed through
// tr(): `الارتكاز تحت مساحة التحميل 4-2-4-1: 225289 kN` printed the clause as
// 1-4-2-4 and the comparison backwards. Isolating is idempotent, so a string
// tr() has already isolated comes back as it was.
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../painters/text_direction.dart';
import '../painters/drawing_words.dart';

class BidiText extends StatelessWidget {
  const BidiText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final String line = ltrRefs(text);
    final TextDirection direction = directionOf(line);
    return Directionality(
      textDirection: direction,
      child: Text(
        line,
        // The style a caller passes is a face and a size, not a promise that
        // the face has Arabic glyphs: this widget exists to draw Arabic, and
        // it was the last place an Arabic label could still come out as empty
        // boxes.
        style: style == null ? null : arabicReady(style),
        maxLines: maxLines,
        overflow: overflow,
        textAlign: textAlign ?? TextAlign.start,
      ),
    );
  }
}
