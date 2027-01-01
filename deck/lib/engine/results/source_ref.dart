// Where a number on a screen came from, in one type.
//
// Every number the app prints stands on something: a clause in the 2025
// Egyptian code, a page in one of the two books the engineer works from, a cell
// in his workbook, or this app's own choice. Those are different states of
// knowing, and a number that does not say which one it is asks to be trusted
// rather than checked.
//
// The order is the engineer's own: the code first, then Shaker El-Beheiry, then
// El-Leithy. A number with none of the three behind it is not dressed as code:
// it prints NO SOURCE and says it is an office value.
//
// This is the fact, not the drawing: the screen renders it, and the engine
// never imports a widget to say where a number came from.
import 'package:astruct/l10n/l10n.dart';
import '../input/text/language.dart';

bool get _arabic => currentLanguage == 'ar';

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

class SourceRef {
  const SourceRef._(
    this.kind,
    this.reference, {
    this.page = '',
    this.note = '',
    this.noteKey = '',
    this.part = '',
  });

  /// A clause read off the printed code.
  const SourceRef.code(
    String clause, {
    String page = '',
    String note = '',
    String noteKey = '',
  }) : this._(SourceKind.code, clause, page: page, note: note,
            noteKey: noteKey);

  /// A clause read off the printed 201 code, clause and page.
  const SourceRef.code201(
    String clause, {
    String page = '',
    String note = '',
    String noteKey = '',
  }) : this._(SourceKind.code201, clause, page: page, note: note,
            noteKey: noteKey);

  /// A clause number the workbook carries and nobody has checked against the
  /// print yet.
  const SourceRef.codeUnverified(
    String clause, {
    String page = '',
    String note = '',
    String noteKey = '',
  }) : this._(SourceKind.codeUnverified, clause, page: page, note: note,
            noteKey: noteKey);

  /// A page in one of the two books.
  const SourceRef.book(
    BookSource book, {
    String part = '',
    String page = '',
    String note = '',
    String noteKey = '',
  }) : this._(
         SourceKind.book,
         book == BookSource.elBeheiry ? 'Shaker El-Beheiry' : 'El-Leithy',
         page: page,
         note: note,
         noteKey: noteKey,
         part: part,
       );

  /// A value the engineer entered on this screen: the project's own input.
  const SourceRef.entered(String what, {String note = '', String noteKey = ''})
    : this._(SourceKind.entered, what, note: note);

  /// A cell in his workbook.
  const SourceRef.workbook(String cell, {String note = ''})
    : this._(SourceKind.workbook, cell, note: note);

  /// A stated method with no clause behind it.
  const SourceRef.method(String what, {String note = '', String noteKey = ''})
    : this._(SourceKind.method, what, note: note);

  /// A value this app chose.
  const SourceRef.office(String what, {String note = '', String noteKey = ''})
    : this._(SourceKind.office, what, note: note);

  /// A number nobody has said the source of. The only kind that wears the red
  /// NO SOURCE badge.
  const SourceRef.unaccounted(String what, {String note = '', String noteKey = ''})
    : this._(SourceKind.unaccounted, what, note: note);

  /// The one word or phrase in the reader's language. A citation is quoted
  /// and stays in the language it is printed in; a label is the app's own
  /// words and follows the page.
  String _t(String en, String ar) => _arabic ? ar : en;

  /// The book a code citation names, without the clause. A row that already
  /// says its clause in its own name needs the page under it, not the clause
  /// again: "…item 9 of 6-2-1-2-3" above "ECP 203-2025 6-2-1-2-3 item 9" is one
  /// clause printed twice in one card, in two languages and two sets of digits.
  /// Empty for every kind that is not a clause of a printed code.
  String get edition => switch (kind) {
    SourceKind.code => 'ECP 203-2025',
    SourceKind.code201 => 'ECP 201-2012',
    _ => '',
  };

  final SourceKind kind;
  final String reference;
  final String page;
  /// A note that is already a sentence in one language. It stays for the
  /// sources written before the dictionary rule; nothing new should add to it.
  final String note;

  /// The note as a dictionary key: the engine does not know the reader's
  /// language, so a new note is a key and the screen translates it. A source
  /// that carries this prints it in the page's language, which is what a note
  /// on a card has to do.
  final String noteKey;

  /// The note in the reader's language, whichever of the two carried it.
  String get noteText => noteKey.isNotEmpty ? tr(noteKey) : note;

  /// The reference as the reader sees it.
  ///
  /// A clause, a page and a cell are printed as they are: they are addresses,
  /// not sentences. A method, an office value, an entered input and an
  /// unaccounted number are sentences, so they go through the dictionary - a key
  /// with no entry comes back unchanged, which is why the older ones still read
  /// in English instead of going blank.
  String get referenceText {
    switch (kind) {
      case SourceKind.code:
      case SourceKind.code201:
      case SourceKind.codeUnverified:
      case SourceKind.book:
      case SourceKind.workbook:
        return reference;
      case SourceKind.entered:
      case SourceKind.method:
      case SourceKind.office:
      case SourceKind.unaccounted:
        return tr(reference);
    }
  }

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
        return _t('● code 201', '● كود 201');
      case SourceKind.codeUnverified:
        return _t('○ code, not verified', '○ كود، غير متحقق');
      case SourceKind.book:
        return _t('■ book', '■ كتاب');
      case SourceKind.workbook:
        return _t('○ workbook', '○ ورقة العمل');
      case SourceKind.entered:
        return _t('▷ entered', '▷ مدخل');
      case SourceKind.method:
        return _t('◆ method', '◆ ${tr('method')}');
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
        return _t('code 201', 'كود 201');
      case SourceKind.codeUnverified:
        return _t('code?', 'كود؟');
      case SourceKind.book:
        return _t('book', 'كتاب');
      case SourceKind.workbook:
        return _t('workbook', 'ورقة العمل');
      case SourceKind.entered:
        return _t('entered', 'مدخل');
      case SourceKind.method:
        return _t('method', 'طريقة');
      case SourceKind.office:
        return _t('office', 'قيمة من التطبيق');
      case SourceKind.unaccounted:
        return _t('NO SOURCE', 'بلا مصدر');
    }
  }

  /// A citation's own words, in the page's language.
  ///
  /// "ECP 203-2025 6-44, p.6-52" was printed whole in an Arabic app: the book's
  /// name, the comma and the word "p." are the app's words, and only the clause
  /// and the page are the book's. The digits stay Latin, as [pageRef] explains:
  /// a man sent to look up «٦-٤٤» in a book printed 6-44 is sent to a page that
  /// is not there.
  String get _bookName => switch (kind) {
    SourceKind.code => _arabic ? tr('ECP 203-2025') : 'ECP 203-2025',
    SourceKind.code201 => _arabic ? tr('ECP 201-2012') : 'ECP 201-2012',
    _ => '',
  };

  /// The citation's part in the page's language: an equation is «معادلة», a
  /// table «جدول», an item «بند», and a bare clause number is left as the book
  /// prints it.
  String get _referenceWords {
    final String r = referenceText;
    if (!_arabic) return r;
    // A citation carries its own words: "item 2", "Table 4-9", "Eq 4-76". The
    // prefix forms are translated first, then any `item N` left inside the
    // reference - a clause cited as "6-2-1-2-3 item 2, with 4-2-5-4-1 item ب"
    // printed two English words in an Arabic row, and a reader who is told a
    // clause number is being quoted reads `item 2` as part of the number.
    String out = r;
    for (final String en in <String>['Eq. ', 'Eq ', 'Table. ', 'Table ', 'Item ', 'item ']) {
      if (out.startsWith(en)) {
        final String rest = out.substring(en.length);
        final String word = en.trim().toLowerCase();
        out = trf(word == 'eq'
            ? 'equation {0}'
            : word == 'table'
                ? 'table {0}'
                : 'item {0}', <String>[rest]);
        break;
      }
    }
    // "6-2-1-2-3 item 2, with 4-2-5-4-1 item ب" is one clause pointing at
    // another. Printed as it stands in an Arabic row it carried two English
    // words and an English comma between two clause numbers, and the row read
    // as if the numbers themselves were part of a foreign sentence.
    out = out.replaceAllMapped(
      RegExp(r'([0-9][0-9\-]*)\s+[Ii]tem\s+([0-9]+|[\u0621-\u064A])'),
      (Match m) => trf('{0} of {1}', <String>[
        trf('item {0}', <String>[m.group(2)!]),
        m.group(1)!,
      ]),
    );
    final List<String> withParts = out.split(', with ');
    if (withParts.length > 1) {
      String joined = withParts.first;
      for (final String part in withParts.skip(1)) {
        joined = '$joined${trf(', with {0}', <String>[part])}';
      }
      out = joined;
    }
    out = out.replaceAllMapped(
      RegExp(r'[Ii]tem ([0-9]+)'),
      (Match m) => trf('item {0}', <String>[m.group(1)!]),
    );
    // A clause number is Latin digits and hyphens inside a right-to-left line,
    // and unisolated `4-3-1-2` renders as `2-1-3-4`. But a reference that now
    // holds an Arabic word - "البند 2 من 6-2-1-2-3" - cannot be isolated whole:
    // an isolate is one direction, and the Arabic inside it would be laid out
    // the wrong way round. Those are isolated fragment by fragment where they
    // are printed (`ltrRefs`), which is the display path's job.
    if (RegExp(r'[\u0621-\u064A]').hasMatch(out)) return out;
    return '\u2066$out\u2069';
  }

  /// The comma between a clause and its page, in the page's language.
  String get _and => _arabic ? tr(', ') : ', ';

  /// The reference as it is printed under a number.
  String get label {
    // A citation is data: `ECP 203-2025 Eq 4-27, p.4-12`, with nothing invisible
    // inside it. The direction marks that keep `201-2012` from turning around
    // are a property of the page it is printed on, and they are added there
    // (`ltrRefs`, and the row's own isolate) - a comparison, a register lookup
    // or an export of this string must not have to know they exist.
    return _label;
  }

  String get _label {
    switch (kind) {
      case SourceKind.code:
        return page.isEmpty
            ? '$_bookName $_referenceWords'
            : '$_bookName $_referenceWords$_and${pageRef(page)}';
      case SourceKind.code201:
        return page.isEmpty
            ? '$_bookName $_referenceWords'
            : '$_bookName $_referenceWords$_and${pageRef(page)}';
      case SourceKind.codeUnverified:
        final tail = page.isEmpty ? '' : '$_and${pageRef(page)}';
        return '$_bookName $_referenceWords$tail '
            '${_t('(from the workbook, not yet checked against the print)', '(من الورقة، ولم يراجع على المطبوع بعد)')}';
      case SourceKind.book:
        return page.isEmpty
            ? _referenceWords
            : '$_referenceWords$_and${pageRef(page)}';
      case SourceKind.workbook:
        return _t('Workbook $reference', 'ورقة العمل \u2066$reference\u2069');
      case SourceKind.entered:
        // What was entered, not only that something was, and in the language
        // of the page: an Arabic gloss inside an English line was a string that
        // was never finished, and he has flagged that before.
        if (_arabic) {
          return reference.isEmpty
              ? 'مدخل على الشاشة'
              : 'مدخل على الشاشة: \u2066$referenceText\u2069';
        }
        return reference.isEmpty
            ? 'entered on this screen'
            : 'entered: $referenceText';
      case SourceKind.method:
        // The wrapper was translated and the sentence inside it was not, so an
        // Arabic page read "طريقة: the storey forces run delivers" - Arabic and
        // English in one line, and not a sentence in either language. The same
        // defect the office case below fixed. The sentence is resolved through
        // the dictionary first; a method the dictionary does not carry prints
        // the marker rather than English inside an Arabic line.
        if (_arabic) {
          final String ar = arOf(referenceText);
          if (ar == referenceText) {
            return 'طريقة: ${tr('this row has no translated note')}';
          }
          return 'طريقة: \u2066$ar\u2069';
        }
        return 'method: $referenceText';
      case SourceKind.office:
        // The reference on an office row is a sentence the dictionary carries,
        // not an address: translating only the wrapper printed
        // "قيمة من التطبيق: the code is silent on a plain-concrete layer...".
        // The reference is resolved through the dictionary first, then wrapped.
        final String officeRef = _arabic ? arOf(referenceText) : referenceText;
        return _t('office value: $officeRef', 'قيمة من التطبيق: \u2066$officeRef\u2069');
      case SourceKind.unaccounted:
        return _t('NO SOURCE: $referenceText', 'بلا مصدر: \u2066$referenceText\u2069');
    }
  }

  /// The reference with whatever else the source needs to be found: the part of
  /// a book, and any note the caller attached.
  String get labelWithNote {
    final extra = [if (part.isNotEmpty) part, if (noteText.isNotEmpty) noteText];
    return extra.isEmpty ? label : '$label (${extra.join('; ')})';
  }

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
        return '$badge  ·  $referenceText${noteText.isEmpty ? '' : ' ($noteText)'}';
      case SourceKind.entered:
        return '$badge  ·  $referenceText';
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
        ref = referenceText;
      case SourceKind.method:
      case SourceKind.office:
      case SourceKind.unaccounted:
        ref = referenceText;
    }
    final extra = [if (part.isNotEmpty) part, if (noteText.isNotEmpty) noteText];
    return extra.isEmpty ? ref : '$ref (${extra.join('; ')})';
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
      other.noteKey == noteKey &&
      other.part == part;

  @override
  int get hashCode => Object.hash(kind, reference, page, note, noteKey, part);

  @override
  String toString() => '$badge  ·  $labelWithNote';
}
