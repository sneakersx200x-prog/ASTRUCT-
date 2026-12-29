/// One line, broken into the runs of one script it is written in.
///
/// The sheet's subtitle is one string in the dictionary and two scripts on the
/// paper: `ECP 203-2025 · one-way ribbed slab · 4.75 × 5.75 m · t 300 mm, fcu 30,
/// fy 420`. Handed to the pdf library as one string inside a right-to-left
/// paragraph, the neutral punctuation between the runs is placed by the
/// paragraph's direction, not the line's: the comma before `fy` was swallowed by
/// the run beside it and `fcu` and `fy` came out in each other's place. Printed
/// as one run per script, each laid out in its own direction and the runs placed
/// in the order the line was written, the numbers keep their order and the
/// punctuation keeps its place.
library;

class BidiRun {
  const BidiRun(this.text, {required this.rtl});

  final String text;

  /// True for a run of Arabic, which is laid out right to left.
  final bool rtl;

  @override
  String toString() => '${rtl ? 'R' : 'L'}($text)';
}

/// True for a character of the Arabic script, in any of the blocks it is written
/// in: the base block, the supplement, the extended block and the presentation
/// forms the shaper produces.
bool isArabicRune(int c) =>
    (c >= 0x0600 && c <= 0x06FF) ||
    (c >= 0x0750 && c <= 0x077F) ||
    (c >= 0x08A0 && c <= 0x08FF) ||
    (c >= 0xFB50 && c <= 0xFDFF) ||
    (c >= 0xFE70 && c <= 0xFEFF);

bool _isDigit(int c) => (c >= 0x30 && c <= 0x39) || (c >= 0x0660 && c <= 0x0669);

/// [text] as runs, in the order it was written.
///
/// The line is read a word at a time, because a word is the smallest thing that
/// has a direction here: `203-2025` is a number and reads left to right inside
/// an Arabic line, and a run of digits that rode with the Arabic beside it came
/// out reversed - `2025-203` on the sheet. A field separator - the dot between
/// fields, the comma between two grades - is a boundary of its own: printed as
/// one run with the words around it, `fcu 30, fy 420` was read `fy` first.
List<BidiRun> bidiRuns(String text) {
  final tokens = <String>[];
  final buf = StringBuffer();
  void endToken() {
    if (buf.isEmpty) return;
    tokens.add(buf.toString());
    buf.clear();
  }

  for (final int c in text.runes) {
    if (c == 0x20) {
      endToken();
      tokens.add(' ');
      continue;
    }
    if (c == 0x00B7 || c == 0x060C || c == 0x002C) {
      endToken();
      tokens.add(String.fromCharCode(c));
      continue;
    }
    buf.writeCharCode(c);
  }
  endToken();

  final out = <BidiRun>[];
  final run = StringBuffer();
  final spaces = StringBuffer();
  bool? runRtl;
  void flush() {
    if (run.isEmpty) return;
    out.add(BidiRun(run.toString(), rtl: runRtl ?? false));
    run.clear();
  }

  for (final String t in tokens) {
    if (t == ' ') {
      spaces.write(t);
      continue;
    }
    final bool? rtl = _directionOf(t);
    if (rtl == null) {
      // Punctuation with no word of its own: it stays in the run it follows and
      // ends it. `fcu 30, fy 420` is two fields, and printed as one run the
      // reader met `fy` first.
      run.write(spaces);
      spaces.clear();
      run.write(t);
      flush();
      continue;
    }
    if (runRtl != null && rtl != runRtl) {
      // The gap between two runs is the layout's: a space carried inside a run
      // lands on the far side of it half the time, because a run's own
      // direction decides which end its first character sits at.
      flush();
      spaces.clear();
    } else if (run.isNotEmpty) {
      run.write(spaces);
      spaces.clear();
    }
    runRtl = rtl;
    run.write(t);
  }
  run.write(spaces);
  flush();
  return out;
}

/// The direction of one word, or null for a word of pure punctuation.
bool? _directionOf(String word) {
  for (final int c in word.runes) {
    if (isArabicRune(c)) return true;
    if ((c >= 0x41 && c <= 0x5A) ||
        (c >= 0x61 && c <= 0x7A) ||
        (c >= 0xC0 && c <= 0x24F) ||
        _isDigit(c)) {
      return false;
    }
  }
  return null;
}
