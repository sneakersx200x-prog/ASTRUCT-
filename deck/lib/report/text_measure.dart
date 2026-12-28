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
    // A row of the index is Arabic and English in one string, and the page sets
    // each run in its own face - the Arabic face for the Arabic, the Latin face
    // for the English. Measured as one string in one face the row came out
    // about a quarter narrow, which is what put the state column 40 mm from the
    // names and made the block print off the middle of its sheet. So the string
    // is cut into runs of one script, and each run is measured in the face that
    // will set it.
    var width = 0.0;
    final run = StringBuffer();
    bool? runArabic;
    void flush() {
      if (run.isEmpty) return;
      width += _widthOfRun(run.toString(), height, runArabic!);
      run.clear();
    }

    for (final r in text.runes) {
      final arabic = r >= 0x0600 && r <= 0x06FF;
      if (runArabic != null && arabic != runArabic) flush();
      runArabic = arabic;
      run.writeCharCode(r);
    }
    flush();
    return width;
  }

  static double _widthOfRun(String text, double height, bool arabic) {
    final face = arabic ? _arabic : _latin;
    if (face == null) return 0;
    // A run of spaces and marks between two scripts takes whichever face the
    // page's bidi hands it, and the two faces space differently: the separator
    // in an index row printed 4 mm wider than the Latin face measures it. The
    // wider of the two is the safe reading, and it is the one the page takes.
    if (!arabic && _latin != null && _arabic != null && text.trim().isEmpty) {
      final a = _latin!.stringMetrics(text).advanceWidth;
      final b = _arabic!.stringMetrics(text).advanceWidth;
      return (a > b ? a : b) * height;
    }
    // Shaped before it is measured, because shaped is what the page sets.
    final set = arabic ? shapeArabic(text) : text;
    return face.stringMetrics(set).advanceWidth * height;
  }

  static bool _isArabic(String s) {
    for (final r in s.runes) {
      if (r >= 0x0600 && r <= 0x06FF) return true;
    }
    return false;
  }
}
