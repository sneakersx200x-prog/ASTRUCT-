// Arabic as a shop drawing has to carry it: presentation forms, in visual
// order, so the sheet reads with no help from whatever opens it.
//
// A DXF text is a string of code points and nothing else. Put the plain word
// in and every viewer does what it likes: AutoCAD shapes and orders it, a phone
// or a browser shows the letters reversed and unjoined, and the note reads as
// nonsense to the man on site. So the word is shaped here, once, into the
// presentation forms the font actually has, and the run is put in visual order.
//
// The forms are the ones Arial carries (the Arabic Presentation Forms-B block),
// and a shaper that meets them leaves them alone, so the sheet reads the same
// in AutoCAD as it does in a viewer that does nothing.
//
// Mixed lines are ordered by direction, not by reversing the string: in
// "سمك 140 مم" the number keeps its own left-to-right order and only the runs
// change places, which is what the Unicode bidirectional algorithm does for a
// right-to-left line.

/// The four forms of a letter, in the order the block lists them:
/// isolated, final, initial, medial. A zero means the letter has no such form.
const Map<int, List<int>> _kForms = {
  0x0621: [65152, 0, 0, 0],
  0x0622: [65153, 65154, 0, 0],
  0x0623: [65155, 65156, 0, 0],
  0x0624: [65157, 65158, 0, 0],
  0x0625: [65159, 65160, 0, 0],
  0x0626: [65161, 65162, 65163, 65164],
  0x0627: [65165, 65166, 0, 0],
  0x0628: [65167, 65168, 65169, 65170],
  0x0629: [65171, 65172, 0, 0],
  0x062A: [65173, 65174, 65175, 65176],
  0x062B: [65177, 65178, 65179, 65180],
  0x062C: [65181, 65182, 65183, 65184],
  0x062D: [65185, 65186, 65187, 65188],
  0x062E: [65189, 65190, 65191, 65192],
  0x062F: [65193, 65194, 0, 0],
  0x0630: [65195, 65196, 0, 0],
  0x0631: [65197, 65198, 0, 0],
  0x0632: [65199, 65200, 0, 0],
  0x0633: [65201, 65202, 65203, 65204],
  0x0634: [65205, 65206, 65207, 65208],
  0x0635: [65209, 65210, 65211, 65212],
  0x0636: [65213, 65214, 65215, 65216],
  0x0637: [65217, 65218, 65219, 65220],
  0x0638: [65221, 65222, 65223, 65224],
  0x0639: [65225, 65226, 65227, 65228],
  0x063A: [65229, 65230, 65231, 65232],
  0x0641: [65233, 65234, 65235, 65236],
  0x0642: [65237, 65238, 65239, 65240],
  0x0643: [65241, 65242, 65243, 65244],
  0x0644: [65245, 65246, 65247, 65248],
  0x0645: [65249, 65250, 65251, 65252],
  0x0646: [65253, 65254, 65255, 65256],
  0x0647: [65257, 65258, 65259, 65260],
  0x0648: [65261, 65262, 0, 0],
  0x0649: [65263, 65264, 0, 0],
  0x064A: [65265, 65266, 65267, 65268],
};

/// Lam followed by one of the alefs is one glyph, not two letters: the isolated
/// form and the final form.
const Map<int, List<int>> _kLamAlef = {
  0x0622: [0xFEF5, 0xFEF6],
  0x0623: [0xFEF7, 0xFEF8],
  0x0625: [0xFEF9, 0xFEFA],
  0x0627: [0xFEFB, 0xFEFC],
};

bool _isArabicLetter(int c) =>
    (c >= 0x0620 && c <= 0x064A) ||
    (c >= 0x066E && c <= 0x06D3) ||
    (c >= 0x06D5 && c <= 0x06FF) ||
    (c >= 0x0750 && c <= 0x077F);

/// True when the letter joins the one after it: it has an initial form.
bool _joinsNext(int c) => (_kForms[c]?[2] ?? 0) != 0;

/// True when the letter joins the one before it: it has a final form.
bool _joinsPrev(int c) => (_kForms[c]?[1] ?? 0) != 0;

/// One run of Arabic letters, shaped.
List<int> _shapeRun(List<int> run) {
  final out = <int>[];
  for (var i = 0; i < run.length; i++) {
    final c = run[i];
    final prev = i > 0 ? run[i - 1] : null;
    // The lam-alef ligature first: it takes two letters and prints one glyph.
    final ligature = c == 0x0644 && i + 1 < run.length
        ? _kLamAlef[run[i + 1]]
        : null;
    if (ligature != null) {
      final joinsPrev = prev != null && _joinsNext(prev);
      out.add(joinsPrev ? ligature[1] : ligature[0]);
      i++;
      continue;
    }
    final forms = _kForms[c];
    if (forms == null) {
      out.add(c);
      continue;
    }
    final next = i + 1 < run.length ? run[i + 1] : null;
    final joinPrev = prev != null && _joinsNext(prev) && forms[1] != 0;
    final joinNext = next != null && forms[2] != 0 && _joinsPrev(next);
    out.add(
      joinPrev && joinNext
          ? forms[3]
          : joinPrev
          ? forms[1]
          : joinNext
          ? forms[2]
          : forms[0],
    );
  }
  return out;
}

/// [text] with its Arabic shaped and ordered for a drawing, or [text] itself
/// when it carries no Arabic. A string that already carries presentation forms
/// is left alone: shaping it twice would reverse it twice.
String arabicForDxf(String text) {
  final cps = text.runes.toList();
  if (!cps.any(_isArabicLetter)) return text;
  final runs = <({bool rtl, List<int> cps})>[];
  for (final c in cps) {
    final rtl = _isArabicLetter(c) || c == 0x060C || c == 0x061B || c == 0x061F;
    if (runs.isNotEmpty && runs.last.rtl == rtl) {
      runs.last.cps.add(c);
    } else {
      runs.add((rtl: rtl, cps: <int>[c]));
    }
  }
  // The line's own direction is its first STRONG character's, and a digit is
  // not one: "2. المنسوب هو وش القاعدة" is a right-to-left line whose number
  // belongs at its right end. Taking the first run's direction put the number
  // on the wrong side of every numbered note on the sheet.
  final baseRtl = !runs.any(
    (r) =>
        !r.rtl &&
        r.cps.any((c) => (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A)),
  );
  // A run's own trailing space belongs between it and the Arabic word beside
  // it, and laying the runs out right to left puts that space on the far side:
  // "1. القواعد" printed as "1.القواعد" with the number welded to the word.
  // The gap moves to the run's other end with the run.
  List<int> flipGap(List<int> cps) {
    var lead = 0, trail = 0;
    while (lead < cps.length && cps[lead] == 0x20) lead++;
    while (trail < cps.length - lead && cps[cps.length - 1 - trail] == 0x20) {
      trail++;
    }
    if (lead == 0 && trail == 0) return cps;
    final core = cps.sublist(lead, cps.length - trail);
    return [...List.filled(trail, 0x20), ...core, ...List.filled(lead, 0x20)];
  }

  final laid = [
    for (final r in runs) r.rtl ? _shapeRun(r.cps).reversed.toList() : r.cps,
  ];
  if (baseRtl) {
    for (var i = 0; i < laid.length; i++) {
      if (!runs[i].rtl) laid[i] = flipGap(laid[i]);
    }
  }
  final ordered = baseRtl ? laid.reversed : laid;
  return String.fromCharCodes(ordered.expand((e) => e));
}
