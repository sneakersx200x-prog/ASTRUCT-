import 'dart:ui' show FontLoader;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../dxf/dxf_document.dart';
import 'arabic_shape.dart';

/// The width of a word, measured in the face it is printed in.
///
/// A DXF text carries a point and no width, so every layout that has to know
/// how much room a word takes asks [DxfDocument.widthOfText], and this is what
/// answers. Three coefficients stood in the tree before it - 0.7 em in the
/// document's extent, 0.62 for Latin and 1.0 for Arabic in the index, 0.55 and
/// 0.52 in the page - and the same Arabic word was half as wide in one file as
/// in another. A coefficient is a guess about a font; the font is right here.
class TextMeasure {
  TextMeasure._();

  static const String latinFamily = 'plate-measure-latin';
  static const String arabicFamily = 'plate-measure-arabic';

  static bool _installed = false;

  /// Registers the two faces with the engine and points [DxfDocument] at the
  /// measure that uses them. Called by [ReportFonts.load], which every path
  /// that prints a plate goes through, so the estimate cannot be what a plate
  /// is laid out on.
  static Future<void> install(ByteData latin, ByteData arabic) async {
    if (_installed) return;
    await (FontLoader(latinFamily)..addFont(Future.value(latin))).load();
    await (FontLoader(arabicFamily)..addFont(Future.value(arabic))).load();
    DxfDocument.measureText = widthOf;
    _installed = true;
  }

  /// Whether the measure is installed. A plate laid out while this is false is
  /// a plate laid out on an estimate, and the test says so.
  static bool get installed => _installed;

  /// The width of [text] set at [height], in the same unit as [height].
  ///
  /// The whole string is measured in one pass, not a letter at a time: Arabic
  /// joins, and a sum of isolated letters is wider than the word it prints.
  static double widthOf(String text, double height) {
    if (text.isEmpty || height <= 0) return 0;
    // The whole string in one face, chosen the way the page chooses it: the
    // Arabic face for a line that carries Arabic, with the Latin face behind it
    // for the glyphs it lacks. Measuring a mixed line run by run looked more
    // careful and was 26% wide - the index's widest row measured 185 mm and
    // printed 146 - and a layout that believes it leaves a 60 mm band between a
    // name and the state that follows it.
    return _widthOfRun(text, height, _isArabic(text));
  }

  static double _widthOfRun(String text, double height, bool arabic) {
    // Shaped before it is measured, because shaped is what prints: a word in
    // its isolated letters is a fifth wider than the joined word the page sets,
    // and a layout that measures the letters centres its block on a width the
    // page never takes.
    final set = arabic ? shapeArabic(text) : text;
    final painter = TextPainter(
      text: TextSpan(
        text: set,
        style: TextStyle(
          fontFamily: arabic ? arabicFamily : latinFamily,
          fontFamilyFallback: [arabic ? latinFamily : arabicFamily],
          fontSize: height,
          height: 1,
        ),
      ),
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return painter.width;
  }

  static bool _isArabic(String s) {
    for (final r in s.runes) {
      if (r >= 0x0600 && r <= 0x06FF) return true;
    }
    return false;
  }
}
