// Numbers as he types them.
//
// His phone is Arabic, so the keyboard offers ٠١٢٣٤٥٦٧٨٩ and the Arabic decimal
// separator ٫, not 0-9 and a full stop. `double.tryParse` returns null for
// every one of those, and a field that quietly rejects what he types reads as
// "the app does not save" or "adding a project does nothing". Every number the
// app reads from a text field goes through here.

// The Arabic-Indic set, not the ASCII one. The constant held '0123456789'
// while the comment above said ٠١٢٣٤٥٦٧٨٩: every digit he typed on an Arabic
// keyboard fell through unchanged, `double.tryParse` answered null, and the
// field read as empty. ASCII digits still pass: they are not in this set, so
// they are written out as they came.
const String _arabicIndic = '٠١٢٣٤٥٦٧٨٩';
const String _extendedIndic = '۰۱۲۳۴۵۶۷۸۹';

/// The ASCII form of a number typed in any of the digit sets an Arabic keyboard
/// can produce, with the separators it can produce mapped to the ones Dart
/// understands.
String normalizeNumberText(String raw) {
  final out = StringBuffer();
  for (final rune in raw.runes) {
    final ch = String.fromCharCode(rune);
    final a = _arabicIndic.indexOf(ch);
    if (a >= 0) {
      out.write(a);
      continue;
    }
    final e = _extendedIndic.indexOf(ch);
    if (e >= 0) {
      out.write(e);
      continue;
    }
    switch (rune) {
      case 0x066B: // ٫ Arabic decimal separator
      case 0x060C: // ، Arabic comma
      case 0x061B: // ؛ Arabic semicolon
      case 0x066C: // ٬ Arabic thousands separator
        out.write(rune == 0x066B ? '.' : ',');
      case 0x200F: // right-to-left mark
      case 0x200E: // left-to-right mark
      case 0x00A0: // no-break space
      case 0x202F: // narrow no-break space
      case 0x066A: // ٪ percent sign, never part of a number here
        break;
      default:
        out.write(ch);
    }
  }
  return out.toString();
}

/// One number, or null if what is there is not a finite one.
///
/// `double.tryParse('NaN')` returns NaN and `double.tryParse('Infinity')`
/// returns Infinity, and neither is null. A field holding either reaches the
/// engine as a number it never had: the rows print `NaN`, or the first
/// `round()` on the way to a drawing throws
/// `Unsupported operation: Infinity or NaN toInt` and the page is gone. A
/// number too large for a double, `1e400`, parses to the same Infinity, so the
/// gate is not only about the two words.
///
/// The text is taken as it is written, with no digit or separator rewriting:
/// each screen already normalizes the text its own way before it gets here, and
/// a shared normalizer would move numbers that are right today.
double? parseFinite(String? raw) {
  if (raw == null) return null;
  return finiteNum(double.tryParse(raw.trim()));
}

/// One number the app already holds, or null if it is not a finite one.
///
/// The same rule as [parseFinite], one step later: a value that reached the
/// project from a field, an import or an older build is not re-read from text,
/// and NaN and Infinity arrive here as numbers. A reader that asks `!= null`
/// takes both for a number somebody entered, and the page prints `NaN` under
/// the field it is showing.
double? finiteNum(num? v) {
  if (v == null) return null;
  final double d = v.toDouble();
  return d.isFinite ? d : null;
}

/// A number read from a field the engineer typed into.
///
/// [parseFinite] takes the text exactly as written, which is right for a value
/// the app stored itself and wrong for a keystroke: his keyboard offers ٠١٢٣٤٥٦٧٨٩ and ٫, and `double.tryParse` answers null for every one of them, so
/// the field reads as empty. This is [parseNumber], which normalizes the digits
/// and reads a decimal comma as a decimal comma, and it is what a screen calls
/// for a keystroke.
///
/// [parseFinite] itself is left alone: it also reads values the app wrote into
/// the project, and rewriting digits on that path would change a stored value
/// nobody typed.
double? parseFieldNumber(String? raw) => parseNumber(raw);

/// One number, or null if what he typed is not one. A decimal comma is
/// accepted as well as a point, because a numeric keypad set to Arabic often
/// produces one.
double? parseNumber(String? raw) {
  if (raw == null) return null;
  final text = normalizeNumberText(raw).trim();
  if (text.isEmpty) return null;
  final direct = parseFinite(text);
  if (direct != null) return direct;
  if (text.contains(',') && !text.contains('.')) {
    final parts = text.split(',');
    if (parts.length == 2) {
      // Three digits after the comma is a thousands separator, not a decimal
      // comma: 1,250 is twelve hundred and fifty, 6,5 is six and a half.
      if (parts[1].length == 3) {
        return parseFinite(parts.join());
      }
      return parseFinite('${parts[0]}.${parts[1]}');
    }
  }
  // Several commas are all thousands separators: 1,250,000.
  if (text.contains(',')) {
    return parseFinite(text.replaceAll(',', ''));
  }
  return null;
}

/// A list of numbers from one field, split on anything that separates them in
/// either script. Zeros and negatives are dropped: a span of zero is not a
/// span, and the screens that call this treat the rest as the grid.
List<double> parseNumberList(String? raw) {
  if (raw == null) return const [];
  final text = normalizeNumberText(raw);
  return text
      .split(RegExp(r'[,\s;]+'))
      .where((s) => s.trim().isNotEmpty)
      .map(parseNumber)
      .whereType<double>()
      .where((v) => v > 0)
      .toList();
}
