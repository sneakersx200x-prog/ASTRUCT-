import 'package:flutter/material.dart';

/// The direction a run of text is laid out in: right to left when its first
/// strong character is Arabic, left to right otherwise.
///
/// Every painter in this folder used to force [TextDirection.ltr], which is
/// right for `Ø16 @ 200` and wrong for a word in Arabic: the glyphs of a shaped
/// Arabic word were placed left to right, so the word printed backwards and a
/// sentence printed in the reverse order of its words. The direction belongs to
/// the text, not to the drawing.
///
/// It lives in its own file because two painters use it and neither owns the
/// other: the stair's sheet and the report's drawing both write a word that can
/// be Arabic.
TextDirection directionOf(String text) {
  for (final int r in text.runes) {
    if (_isArabic(r)) return TextDirection.rtl;
    if (_isLatin(r)) return TextDirection.ltr;
  }
  return TextDirection.ltr;
}

bool _isArabic(int r) =>
    (r >= 0x0600 && r <= 0x06FF) || // Arabic
    (r >= 0x0750 && r <= 0x077F) || // Arabic supplement
    (r >= 0x08A0 && r <= 0x08FF) || // Arabic extended-A
    (r >= 0xFB50 && r <= 0xFDFF) || // presentation forms A
    (r >= 0xFE70 && r <= 0xFEFF); // presentation forms B

bool _isLatin(int r) =>
    (r >= 0x0041 && r <= 0x005A) || (r >= 0x0061 && r <= 0x007A);
