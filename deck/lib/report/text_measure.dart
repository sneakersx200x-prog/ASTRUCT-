import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart' show PdfFont;
import 'package:pdf/widgets.dart' as pw;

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

  static PdfFont? _latin;
  static PdfFont? _arabic;

  /// Points the measure at the writer's own font objects. The page sets its
  /// words with the pdf package, and the pdf package sums glyph advances with
  /// no kerning and no hinting: a measure taken anywhere else is a different
  /// answer to the same question. Measured through TextPainter, the index's
  /// widest row came out 185 mm and printed 146.
  static Future<void> install(ByteData latin, ByteData arabic) async {
    if (_installed) return;
    final document = pw.Document().document;
    _latin = pw.Font.ttf(latin).buildFont(document);
    _arabic = pw.Font.ttf(arabic).buildFont(document);
    DxfDocument.measureText = widthOf;
    _installed = true;
  }

  /// Whether the measure is installed. A plate laid out while this is false is
  /// a plate laid out on an estimate, and the test says so.
  static bool get installed => _installed;

  /// The width of [text] set at [height], in the same unit as [height].
  ///
  /// Shaped first, because shaped is what the page sets, and then measured with
  /// the writer's own metrics: the sum of the glyphs' advance widths at the
  /// size the page uses.
  static double widthOf(String text, double height) {
    if (text.isEmpty || height <= 0) return 0;
    final face = _isArabic(text) ? _arabic : _latin;
    if (face == null) return 0;
    // Shaped before it is measured, because shaped is what the page sets: a
    // word in its isolated letters is a fifth wider than the joined word, and
    // measured unshaped the index's widest name came out 13 mm narrow and the
    // state column printed through it.
    final set = _isArabic(text) ? shapeArabic(text) : text;
    // The height that arrives here is already the size the page sets:
    // DxfDocument.widthOfText multiplies the nominal height by kTextScale once,
    // and a second multiplication here made every word a third wider than it
    // prints - the block was centred on a table wider than its own ink.
    return face.stringMetrics(set).advanceWidth * height;
  }

  static bool _isArabic(String s) {
    for (final r in s.runes) {
      if (r >= 0x0600 && r <= 0x06FF) return true;
    }
    return false;
  }
}
