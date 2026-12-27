// Where a number on a screen came from, in one type.
//
// Every number the app prints stands on something: a clause in the 2025
// Egyptian code, a page in one of the two books the engineer works from, a cell
// in his workbook, or this app's own choice. Those are four different states of
// knowing, and a number that does not say which one it is asks to be trusted
// rather than checked.
//
// The order is the engineer's own: the code first, then Shaker El-Beheiry, then
// El-Leithy. A number with none of the three behind it is not dressed as code:
// it prints NO SOURCE and says it is an office value.
//
// One type, one renderer: [SourceRef] holds the fact and [SourceLine] prints it,
// so the same source reads the same way on every screen and a screen cannot
// invent a fifth wording.

import 'package:material_ui/material_ui.dart';

import 'design/tokens.dart';
import 'l10n.dart';

/// Which of the kinds a number's source is.
enum SourceKind {
  /// Read off the printed 2025 Egyptian code, clause and page.
  code,

  /// Read off the printed 201 code - the loads code, whose chapter 7 is the
  /// wind chapter. It is a second book with its own clause numbers and its own
  /// pages, so it is a second kind: a citation that says "ECP 203-2025 7-3"
  /// names a clause in a book that has no chapter 7.
  code201,

  /// A clause number that came from the workbook or from an earlier reading and
  /// has not been confirmed against the print. It looks like a code reference
  /// and is not one yet, so it says so.
  codeUnverified,

  /// A page in one of the two books, in the engineer's own order of trust.
  book,

  /// A cell in his workbook: his own sheet's value, not a code value.
  workbook,

  /// A value the project holds because the engineer typed it on this screen.
  ///
  /// Not the workbook: a cell letter says the number sits in a cell of his own
  /// file, and a span typed on the slab screen sits nowhere. Not [office]
  /// either: an office value is one this app chose. An input is a fifth state
  /// of knowing, and it is the one the app is mostly made of.
  entered,

  /// A stated method with no clause of the code behind it: a stiffness
  /// solution, the unit-load theorem, a closed-form formula from a textbook.
  /// Something stands behind the number and the code does not, which is not
  /// the same as nothing standing behind it.
  method,

  /// A value this app chose: a default, a rule of thumb, a number that is the
  /// app's own decision rather than a reading of anything.
  office,

  /// Nobody has said where this came from. Reserved for a number the app
  /// genuinely cannot account for: a red badge on a number that does have a
  /// source teaches the reader to ignore the badge.
  unaccounted,
}

/// The books the engineer named, in the order he named them.
enum BookSource { elBeheiry, elLeithy }

/// The English words that sit inside a clause reference: `6-2-1-2-3 item 1`,
/// `Tables 2-1 to 2-3`, `Table 2-25`. The clause number, the equation number and
/// the page mark stay Latin; the word that says what kind of mark it is does
/// not, because it is a word and the sheet is Arabic.
/// A clause reference is a mark, and it stays Latin.
///
/// The words inside it - `item`, `Table`, `to` - were translated here for one
/// build, and the result was a clause printed in the wrong order: the number
/// beside an Arabic word takes the paragraph's direction, and «6-2-1-2-3 item 1»
/// came out as «بند 1 6-2-1-2-3». A reference that reads back to front is worse
/// than one that carries two English words, so the line is left as the code
/// prints it. What the clause says in Arabic belongs in the note under it, which
/// is where the tab puts it.
String _clauseWords(String s) => s;

class SourceRef {
  const SourceRef._(
    this.kind,
    this.reference, {
    this.page = '',
    this.note = '',
    this.part = '',
  });

  /// A clause read off the printed code.
  const SourceRef.code(String clause, {String page = '', String note = ''})
    : this._(SourceKind.code, clause, page: page, note: note);

  /// A clause read off the printed 201 code, clause and page.
  const SourceRef.code201(String clause, {String page = '', String note = ''})
    : this._(SourceKind.code201, clause, page: page, note: note);

  /// A clause number the workbook carries and nobody has checked against the
  /// print yet.
  const SourceRef.codeUnverified(
    String clause, {
    String page = '',
    String note = '',
  }) : this._(SourceKind.codeUnverified, clause, page: page, note: note);

  /// A page in one of the two books.
  const SourceRef.book(
    BookSource book, {
    String part = '',
    String page = '',
    String note = '',
  }) : this._(
         SourceKind.book,
         book == BookSource.elBeheiry ? 'Shaker El-Beheiry' : 'El-Leithy',
         page: page,
         note: note,
         part: part,
       );

  /// A value the engineer entered on this screen: the project's own input.
  const SourceRef.entered(String what, {String note = ''})
    : this._(SourceKind.entered, what, note: note);

  /// A cell in his workbook.
  const SourceRef.workbook(String cell, {String note = ''})
    : this._(SourceKind.workbook, cell, note: note);

  /// A stated method with no clause behind it.
  const SourceRef.method(String what, {String note = ''})
    : this._(SourceKind.method, what, note: note);

  /// A value this app chose.
  const SourceRef.office(String what, {String note = ''})
    : this._(SourceKind.office, what, note: note);

  /// A number nobody has said the source of. The only kind that wears the red
  /// NO SOURCE badge.
  const SourceRef.unaccounted(String what, {String note = ''})
    : this._(SourceKind.unaccounted, what, note: note);

  /// The one word or phrase in the reader's language. A citation is quoted
  /// and stays in the language it is printed in; a label is the app's own
  /// words and follows the page.
  String _t(String en, String ar) => isArabic ? ar : en;

  final SourceKind kind;
  final String reference;
  final String page;
  final String note;

  /// Which part of the book, when the book is in parts.
  final String part;

  /// A clause that has not been read off the printed code is not a code source,
  /// whatever it looks like.
  bool get isPrintedCode =>
      kind == SourceKind.code || kind == SourceKind.code201;

  /// True for the one kind that has nothing published behind it, which is the
  /// one the engineer must be able to spot without reading.
  bool get isOfficeValue => kind == SourceKind.office;

  /// True for a value the project holds because he typed it. It is not a
  /// source and must never be used as the answer to a missing one.
  bool get isEntered => kind == SourceKind.entered;

  /// The short mark the screen prints beside the value: a symbol and a word, so
  /// the kinds are told apart by shape as well as by colour.
  String get badge {
    switch (kind) {
      case SourceKind.code:
        return _t('● code', '● كود');
      case SourceKind.code201:
        return _t('● code 201', '● كود ٢٠١');
      case SourceKind.codeUnverified:
        return _t('◐ code, not verified', '◐ كود، غير مُتحقَّق');
      case SourceKind.book:
        return _t('▣ book', '▣ كتاب');
      case SourceKind.workbook:
        return _t('○ workbook', '○ ورقة العمل');
      case SourceKind.entered:
        return _t('▷ entered', '▷ مُدخل');
      case SourceKind.method:
        return _t('◆ method', '◆ طريقة');
      case SourceKind.office:
        return _t('◇ office', '◇ قيمة من التطبيق');
      case SourceKind.unaccounted:
        return _t('◇ NO SOURCE', '◇ بلا مصدر');
    }
  }

  /// The short word the row carries, and nothing else.
  ///
  /// A screen is a place to read numbers, not a place to read provenance: the
  /// full sentence is one tap away in [SourceBadge], and the row keeps a mark
  /// and a word so the eye can find the ones that matter — an unsourced number
  /// and a number that is not verified yet.
  String get shortBadge {
    switch (kind) {
      case SourceKind.code:
        return _t('code', 'كود');
      case SourceKind.code201:
        return _t('code 201', 'كود ٢٠١');
      case SourceKind.codeUnverified:
        return _t('code?', 'كود؟');
      case SourceKind.book:
        return _t('book', 'كتاب');
      case SourceKind.workbook:
        return _t('workbook', 'ورقة العمل');
      case SourceKind.entered:
        return _t('entered', 'مُدخل');
      case SourceKind.method:
        return _t('method', 'طريقة');
      case SourceKind.office:
        return _t('office', 'قيمة من التطبيق');
      case SourceKind.unaccounted:
        return _t('NO SOURCE', 'بلا مصدر');
    }
  }

  /// The reference as it is printed under a number.
  String get label {
    switch (kind) {
      case SourceKind.code:
        return page.isEmpty
            ? 'ECP 203-2025 $reference'
            : 'ECP 203-2025 $reference, ${_t('p.', 'ص.')} $page';
      case SourceKind.code201:
        return page.isEmpty
            ? 'ECP 201-2012 $reference'
            : 'ECP 201-2012 $reference, ${_t('p.', 'ص.')} $page';
      case SourceKind.codeUnverified:
        final tail = page.isEmpty ? '' : ', ${_t('p.', 'ص.')} $page';
        return 'ECP 203-2025 $reference$tail '
            '${_t('(from the workbook, not yet checked against the print)', '(من الورقة، ولم يراجع على المطبوع بعد)')}';
      case SourceKind.book:
        return page.isEmpty ? reference : '$reference, ${_t('p.', 'ص.')} $page';
      case SourceKind.workbook:
        return _t('Workbook $reference', 'ورقة العمل $reference');
      case SourceKind.entered:
        // What was entered, not only that something was, and in the language
        // of the page: an Arabic gloss inside an English line was a string that
        // was never finished, and he has flagged that before.
        if (isArabic) {
          return reference.isEmpty
              ? 'مُدخل على الشاشة'
              : 'مُدخل على الشاشة: $reference';
        }
        return reference.isEmpty
            ? 'entered on this screen'
            : 'entered: $reference';
      case SourceKind.method:
        return _t('method: $reference', 'طريقة: $reference');
      case SourceKind.office:
        return _t('office value: $reference', 'قيمة من التطبيق: $reference');
      case SourceKind.unaccounted:
        return _t('NO SOURCE: $reference', 'بلا مصدر: $reference');
    }
  }

  /// The reference with whatever else the source needs to be found: the part of
  /// a book, and any note the caller attached.
  String get labelWithNote {
    final extra = [if (part.isNotEmpty) part, if (note.isNotEmpty) note];
    return extra.isEmpty ? label : '$label (${extra.join('; ')})';
  }

  /// The whole line a screen prints under a number: the badge, then the
  /// reference. The office badge already says NO SOURCE, and the office label
  /// began with the same two words, so the row read "NO SOURCE · NO SOURCE -
  /// office value: ...". The line says it once.
  /// The whole line a screen prints under a number: the badge, then the
  /// reference. The office badge already says NO SOURCE, and the office label
  /// began with the same two words, so the row read "NO SOURCE · NO SOURCE -
  /// office value: ...". The line says it once.
  String get line {
    switch (kind) {
      case SourceKind.method:
      case SourceKind.office:
      case SourceKind.unaccounted:
        // The badge already carries the kind, so the line does not say it
        // twice: "NO SOURCE · NO SOURCE - office value" was the first version.
        return '$badge  ·  $reference${note.isEmpty ? '' : ' ($note)'}';
      case SourceKind.entered:
        return '$badge  ·  $reference';
      default:
        return '$badge  ·  $labelWithNote';
    }
  }

  /// The same line without the badge: what [SourceLine] prints as its own
  /// left-to-right run, so a reference cannot be reordered by the Arabic
  /// paragraph it used to sit in.
  ///
  /// The page marker is Latin here even on an Arabic screen, and that is the
  /// point: «ص.6-38» inside a left-to-right run still reorders the digits,
  /// because the Arabic prefix carries its own direction. `p.6-38` cannot.
  String get referenceWithNote {
    final String ref;
    switch (kind) {
      case SourceKind.code:
        ref = page.isEmpty
            ? 'ECP 203-2025 $reference'
            : 'ECP 203-2025 $reference, p.$page';
      case SourceKind.code201:
        ref = page.isEmpty
            ? 'ECP 201-2012 $reference'
            : 'ECP 201-2012 $reference, p.$page';
      case SourceKind.codeUnverified:
        ref = page.isEmpty
            ? 'ECP 203-2025 $reference'
            : 'ECP 203-2025 $reference, p.$page';
      case SourceKind.book:
        ref = page.isEmpty ? reference : '$reference, p.$page';
      case SourceKind.workbook:
        ref = 'Workbook $reference';
      case SourceKind.entered:
        ref = reference;
      case SourceKind.method:
      case SourceKind.office:
      case SourceKind.unaccounted:
        ref = reference;
    }
    final extra = [if (part.isNotEmpty) part, if (note.isNotEmpty) note];
    return extra.isEmpty ? ref : '$ref (${extra.join('; ')})';
  }

  /// The same source with its words in the sheet's language.
  ///
  /// A clause number has no translation and comes back unchanged. A method's
  /// sentence, a practice note, a warning - those are prose, and prose is
  /// Arabic on an Arabic sheet. Translating where the source is drawn rather
  /// than where it is made is what makes one entry work for every engine that
  /// cites it: the stair, the slab and the beam all name the same clause, and
  /// none of them should have to remember to wrap it.
  SourceRef localized() => SourceRef._(
    kind,
    _clauseWords(tr(reference)),
    page: page,
    note: tr(note),
    part: tr(part),
  );

  /// True when the reference carries Arabic words, so the line is read right
  /// to left like the rest of the page. A bare clause number is Latin and keeps
  /// its left-to-right run.
  bool get hasArabicWords {
    // Arabic letters in the result, and nothing else. The test used to be
    // `tr(reference) != reference`, which `tr` satisfies without translating a
    // word: it marks every hyphenated number with U+200E, so a clause reference
    // that stayed English counted as Arabic and the line was laid out right to
    // left - «ECP 203-2025 Eq 4-1, p.4-4» printed as «p.4-4, Eq 4-1 ECP
    // 203-2025».
    return RegExp(r'[\u0600-\u06FF]').hasMatch(tr(reference));
  }

  /// The colour the badge prints in. It is never the same colour as a verified
  /// clause, so an office value cannot be mistaken for one at a glance.
  Color colour(SheetPalette p) {
    switch (kind) {
      case SourceKind.code:
      case SourceKind.code201:
        return p.pass;
      case SourceKind.codeUnverified:
        return p.review;
      case SourceKind.book:
        return p.brand;
      case SourceKind.workbook:
        return p.mutedDeep;
      case SourceKind.entered:
        return p.ink;
      case SourceKind.method:
        // A method is a source. Painting it like a failure is what made honest
        // rows read as broken ones. It is a soft ink of its own rather than
        // `inkSoft`, because in the dark palette `inkSoft` and `muted` are the
        // same grey - so a method row and an office row printed in one colour
        // and a reader could not tell a source from a value with none.
        return p.ink.withValues(alpha: 0.72);
      case SourceKind.office:
        return p.muted;
      case SourceKind.unaccounted:
        return p.fail;
    }
  }

  /// Two sources are the same when they say the same thing; a screen that
  /// groups its numbers by source can use this as a key.
  @override
  bool operator ==(Object other) =>
      other is SourceRef &&
      other.kind == kind &&
      other.reference == reference &&
      other.page == page &&
      other.note == note &&
      other.part == part;

  @override
  int get hashCode => Object.hash(kind, reference, page, note, part);

  @override
  String toString() => '$badge  ·  $labelWithNote';
}

/// The mark a row carries: a symbol, a word, and the full reference behind a
/// tap. The row stays readable and the provenance is still one gesture away.
class SourceBadge extends StatelessWidget {
  const SourceBadge(this.source, {super.key, this.onTap});

  final SourceRef source;

  /// What the tap does. The screen passes its own sheet, so the row and its
  /// detail open in the same place; with no callback the badge is a label.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colour = source.colour(context.palette);
    final text = Text(
      '${source.badge.split(' ').first} ${source.shortBadge}',
      style: TextStyle(fontSize: 8.5, color: colour),
    );
    if (onTap == null) return text;
    return InkWell(
      onTap: onTap,
      child: Tooltip(message: source.labelWithNote, child: text),
    );
  }
}

/// One line under a number: the badge, then the reference, in the kind's own
/// colour. The badge is text, not an icon, so it survives a screen reader and a
/// black-and-white print.
/// A Latin run inside an Arabic sentence.
///
/// A method's line carries both: an Arabic sentence about where the number came
/// from and the clause's own marks - `Eq 4-66 (4-50)`, `ECP p.3-5`,
/// `6-2-1-3-2`. Set as one paragraph, bidi takes the brackets and the hyphens
/// and reorders the ends of the run, and the row printed «(51-4)» where the
/// clause says «(4-51)». Each Latin run is isolated, which keeps its own order
/// without lifting it out of the sentence.
/// A run may begin with a mark and not only with a letter: «ص.3-5» is a page
/// number in Arabic dress, and left to the paragraph its `.3-5` was reordered
/// to `5-3.` - a page that does not exist.
final RegExp _latinRun = RegExp(
  r"[A-Za-z0-9.][A-Za-z0-9 .,;:()\[\]/+\-–—_·%]*[A-Za-z0-9)]",
);

bool _hasArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

/// A divided expression - `span / 30`, `Lc / 10`, `As/3`.
///
/// The slash is neutral, so the paragraph is free to lay the two halves out in
/// its own direction and «span / 30» printed «30 / span»: a length divided by a
/// number, read as a number divided by a length. Marked left to right, which is
/// invisible and takes the choice away from the paragraph.
final RegExp _dividedRun = RegExp(r'[A-Za-z_]+\s*/\s*[A-Za-z0-9_]+');

String _ltrIslands(String s) => s
    .replaceAllMapped(_dividedRun, (m) => '\u200E${m[0]}\u200E')
    // Marks, not isolates. U+2066..U+2069 hold a run together and draw a
    // visible glyph in this font: a note reading «على عمق 638 mm» printed a dot
    // before the number, and every reader took it for a decimal point - «0.638
    // mm». The left-to-right mark is invisible and keeps the run's order.
    .replaceAllMapped(_latinRun, (m) => '\u200E${m[0]}\u200E');

class SourceLine extends StatelessWidget {
  const SourceLine(this.source, {super.key, this.dense = false});

  final SourceRef source;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = dense ? 10.0 : 10.5;
    final style = TextStyle(
      fontSize: size,
      height: lineHeight(1.3),
      color: source.colour(p),
    );
    // The badge is Arabic and the reference is not. Set as one paragraph, the
    // paragraph's direction takes the hyphen between digit groups and 6-38 is
    // printed 38-6 - the same reversal the frame screen had. The app's own
    // answer is layout rather than an isolate (an isolate drew a visible mark
    // on every page), so the reference is its own run, left to right, beside
    // the Arabic badge.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(source.badge, style: style),
        const SizedBox(width: 5),
        Expanded(
          child: Builder(
            builder: (context) {
              final shown = source.localized();
              final arabic = source.hasArabicWords;
              // A method is a sentence and a practice note is a sentence: once
              // it is Arabic it is read right to left like every other line on
              // the page. A clause reference has no Arabic in it and stays a
              // left-to-right run, which is what keeps 6-8-2-2-2 from printing
              // as 2-2-8-6.
              final note = shown.note.trim();
              if (arabic && note.isEmpty) {
                return Text(
                  _ltrIslands(shown.referenceWithNote),
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: style,
                );
              }
              if (arabic) {
                // The sentence and what it says about the clause are two
                // thoughts. In one paragraph the parenthesis ran to three lines
                // on a phone and buried the sentence it belonged to, so the
                // sentence keeps its line and the parenthesis gets its own.
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _ltrIslands(shown.reference),
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: style,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      _ltrIslands(note),
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: style.copyWith(
                        color: style.color?.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                );
              }
              // A clause's marks and a sentence about the clause are two
              // things, and set as one paragraph bidi swaps their ends: the row
              // printed «ECP p.3-5» as «5-3.ص» and moved the Arabic sentence's
              // full stop into the reference. The marks keep the line they have
              // always had, and the sentence that explains them goes under it,
              // in the page's own direction.
              final marks = shown.referenceWithNote;
              if (note.isEmpty || !_hasArabic(note)) {
                return Text(
                  marks,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  style: style,
                );
              }
              final withoutNote = marks.replaceAll('($note)', '').trimRight();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    withoutNote,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    style: style,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _ltrIslands(note),
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: style,
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
