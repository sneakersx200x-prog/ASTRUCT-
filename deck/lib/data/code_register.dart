// The code's tables and clauses, as the registers in docs/references hold them.
//
// This is a reader, not a copy. The three registers are shipped with the app as
// assets and parsed here, so a row has one home: the file the reading was
// written into. A generated Dart table would be a second home, and the copy is
// always the one that drifts - the register is edited on the day a page is
// opened, and the copy is edited on the day somebody remembers.
//
// What the page built on this shows is therefore what the app knows, not what
// the code says. A clause nobody opened a page for arrives here with the
// register's own word on it, and the screen prints that word instead of an
// empty cell: "not read" is a fact about this app, and a blank would read as
// "there is nothing to read".
import 'package:flutter/services.dart' show AssetBundle, rootBundle;

/// Where the three registers are shipped, by the path they are read from.
///
/// The paths are the repository's own: the files are the ones the readings were
/// written into, not copies made for the app. A copy under `assets/` would be
/// the same file twice, and the second one is the one that stops being updated.
class CodeRegisterPaths {
  const CodeRegisterPaths._();

  /// `docs/references/table-page-map.tsv`: the code's numbered tables, the
  /// printed page each is on, the clause that carries it, and the state of the
  /// read.
  static const String tables = 'docs/references/table-page-map.tsv';

  /// `docs/clause-readings.md`: one row per clause the app cites - the address,
  /// the item letter the print sets inside it, the printed page, the number as
  /// the page prints it, the clause's text, and where the row's evidence came
  /// from.
  static const String clauses = 'docs/clause-readings.md';

  /// `docs/references/ch4-page-reads.tsv`: chapter 4 clause by clause, with the
  /// resolution each number was read at.
  static const String chapterFour = 'docs/references/ch4-page-reads.tsv';

  static const List<String> all = <String>[tables, clauses, chapterFour];
}

/// How a row of a register was established.
///
/// The register writes this in its own words, and the words are Arabic because
/// the readings were written in Arabic. They are matched here as vocabulary,
/// not as prose: each marker below is one of the register's own terms, and the
/// screen prints the term's label from the dictionary rather than the raw word,
/// so the state reads in the page's language.
enum ReadState {
  /// The page was opened and the text was read on it.
  readOnThePage,

  /// Only the number was read - a line-crop of the heading - and the text was
  /// not. A different claim from the one above, and it is not the same row.
  numberOnly,

  /// The subject was read on the page and some of its numbers are still
  /// unknown.
  partial,

  /// Taken from the chapter's contents list. An index is a list of what should
  /// be there, not a page somebody opened.
  fromTheIndex,

  /// Two readings disagree about this row.
  disputed,

  /// Transcribed from another reading and not checked against the page here.
  needsConfirmation,

  /// An address the print does not carry: the number is the app's, not the
  /// code's.
  invented,

  /// The register holds no state for this row.
  notRecorded,
}

/// The register's own words for a row's state, in the order the first match
/// wins. Longest-specific first: a row that says both «من قائمة المحتويات» and
/// «مقروء» is an index row, and a row that says «مقروء جزئياً» is partial.
const List<(String, ReadState)> _stateWords = <(String, ReadState)>[
  ('مخترع', ReadState.invented),
  ('متنازع', ReadState.disputed),
  ('محتاج تأكيد', ReadState.needsConfirmation),
  ('قائمة المحتويات', ReadState.fromTheIndex),
  ('جزئي', ReadState.partial),
  ('بالرقم', ReadState.numberOnly),
  ('مقروء', ReadState.readOnThePage),
  // Two rows the readings wrote in English: the hand-written rows carry their
  // note in the column the generated rows keep their state in, so the sentence
  // that says how the page was read sits in the evidence column. It is read
  // here rather than left as "no state", which would be a claim about the
  // register that is not true.
  ('unread', ReadState.notRecorded),
  ('read on the page', ReadState.readOnThePage),
  ('read at', ReadState.readOnThePage),
  // The Arabic twin of 'read at': the evidence cell of a hand-written row says
  // «قراءة ٢٩ ديسمبر ٨٠٠ dpi (PDF 65)» - a reading of a named PDF page, at a
  // resolution, sometimes with the footer quoted. That is a page read, and it
  // was arriving as "not recorded" because only the English spelling was known:
  // ten rows said they had been read and the page told the reader they had not.
  // Both spellings are here because the register uses both.
  ('قراءة', ReadState.readOnThePage),
  ('قراية', ReadState.readOnThePage),
];

/// The state of a row, from the word the register wrote for it.
///
/// The table register writes its states in ASCII - OK, UNREAD, NO SUCH TABLE -
/// and the clause registers write theirs in Arabic. Both arrive here.
ReadState readStateOf(String word) {
  final String w = word.trim();
  if (w.isEmpty) return ReadState.notRecorded;
  if (w == 'OK') return ReadState.readOnThePage;
  if (w == 'UNREAD') return ReadState.notRecorded;
  if (w == 'NO SUCH TABLE') return ReadState.invented;
  for (final (String marker, ReadState state) in _stateWords) {
    if (w.contains(marker)) return state;
  }
  return ReadState.notRecorded;
}

/// One numbered table of the code: what the print calls it, the page it is on,
/// the clause that carries it, and the state of the read.
class CodeTableRow {
  const CodeTableRow({
    required this.number,
    required this.printed,
    required this.page,
    required this.clause,
    required this.stateWord,
    required this.state,
    required this.evidence,
  });

  /// The number the app cites, e.g. `4-10`.
  final String number;

  /// The number as the page prints it, e.g. `١٠-٤`. The print mirrors its
  /// groups, so the two are different strings and both are kept.
  final String printed;

  /// The printed page, digits only, e.g. `4-65`.
  final String page;

  /// The clause that carries the table, e.g. `4-3-1-3-1`.
  final String clause;

  /// The register's own word for the read.
  final String stateWord;

  final ReadState state;

  /// The register's note: what was read, at what resolution, and what the
  /// earlier notes got wrong.
  final String evidence;
}

/// One clause the app cites, as the register prints it.
class ClauseRow {
  const ClauseRow({
    required this.address,
    required this.item,
    required this.page,
    required this.printed,
    required this.title,
    required this.stateWord,
    required this.state,
    required this.evidence,
  });

  /// The address, digits and dashes only, e.g. `6-4-7`.
  final String address;

  /// The item letter the print sets inside the clause - «أ», «ب», «ج» - or an
  /// em dash when the row is the clause itself.
  final String item;

  /// The printed page, as the register writes it, e.g. `ص.6-3`. `ص.—` is a
  /// page nobody opened, and it is kept as the register wrote it.
  final String page;

  /// The number as the page prints it, or an em dash.
  final String printed;

  /// The clause's own text, in the code's language.
  final String title;

  final String stateWord;
  final ReadState state;
  final String evidence;

  /// The pair the app cites, `address-item`, when the row is an item.
  String get citation => item == '—' || item.isEmpty ? address : '$address-$item';

  /// True when the register records a printed page for this row.
  bool get pageKnown {
    final String p = page.trim();
    return p.isNotEmpty && p != '؟' && p != 'ص.—' && p != '—';
  }
}

/// One clause of chapter 4, with the resolution it was read at.
class ChapterFourRow {
  const ChapterFourRow({
    required this.printed,
    required this.address,
    required this.page,
    required this.title,
    required this.stateWord,
    required this.state,
    required this.dpi,
    required this.method,
  });

  /// The number as the page prints it, e.g. `٢-١-٣-٤`.
  final String printed;

  /// The address the app cites, e.g. `4-3-1-2`.
  final String address;

  /// The printed page, e.g. `4-63`.
  final String page;

  final String title;
  final String stateWord;
  final ReadState state;

  /// The resolution the read was made at, e.g. `400`. Empty when the register
  /// does not say - and a read whose resolution is unknown is not the same
  /// claim as one read at 1200 dpi.
  final String dpi;

  /// How it was read: a line-crop, a whole page, a zoom on one group.
  final String method;
}

/// The three registers, parsed, with the counts the screen prints.
///
/// Every count here is computed from the rows. A number typed beside a table is
/// a number that survives the row being deleted, and this page exists to say
/// what the app actually holds.
class CodeRegister {
  const CodeRegister({
    required this.tables,
    required this.clauses,
    required this.chapterFour,
  });

  final List<CodeTableRow> tables;
  final List<ClauseRow> clauses;
  final List<ChapterFourRow> chapterFour;

  /// Rows in all three registers.
  int get total => tables.length + clauses.length + chapterFour.length;

  /// How many rows carry each state, over the three registers.
  Map<ReadState, int> get byState {
    final Map<ReadState, int> out = <ReadState, int>{};
    for (final ReadState s in <ReadState>[
      for (final CodeTableRow r in tables) r.state,
      for (final ClauseRow r in clauses) r.state,
      for (final ChapterFourRow r in chapterFour) r.state,
    ]) {
      out[s] = (out[s] ?? 0) + 1;
    }
    return out;
  }

  /// The rows a page was opened and read for. Not the same as "read": a number
  /// read off a line-crop of the heading is a weaker claim and is counted
  /// apart.
  int get readOnThePage =>
      (byState[ReadState.readOnThePage] ?? 0);

  /// Every row a page was not opened for, whatever the register's word.
  int get notReadOnThePage => total - readOnThePage;

  /// The clause rows whose page the register does not record.
  int get clausesWithNoPage =>
      clauses.where((ClauseRow r) => !r.pageKnown).length;
}

/// Parse the three registers.
///
/// Throws [FormatException] when a register parses no row at all: that is the
/// file arriving empty or its columns moving, and a screen that showed "0
/// tables" for it would be reporting the app's own read as a fact about the
/// code.
CodeRegister parseCodeRegister({
  required String tablesTsv,
  required String clauseMarkdown,
  required String chapterFourTsv,
}) {
  final List<CodeTableRow> tables = _parseTables(tablesTsv);
  final List<ClauseRow> clauses = _parseClauses(clauseMarkdown);
  final List<ChapterFourRow> chapterFour = _parseChapterFour(chapterFourTsv);
  if (tables.isEmpty) {
    throw const FormatException(
      'the table register parsed no row: docs/references/table-page-map.tsv',
    );
  }
  if (clauses.isEmpty) {
    throw const FormatException(
      'the clause register parsed no row: docs/clause-readings.md',
    );
  }
  if (chapterFour.isEmpty) {
    throw const FormatException(
      'the chapter-4 register parsed no row: docs/references/ch4-page-reads.tsv',
    );
  }
  return CodeRegister(
    tables: tables,
    clauses: clauses,
    chapterFour: chapterFour,
  );
}

/// The address of a clause or a table: digits and dashes, and the item letter
/// the print sets inside a clause when the row is one item of it.
///
/// `8-2-أ` and `6-13-ب` are table numbers in the register, and the letter is
/// part of the number the same way the hyphen is: a reader that refused it
/// would drop eleven rows of the table register and print a shorter list as if
/// the code had fewer tables. The letter is written as a range rather than as
/// the seven letters seen so far, because the items run past them.
final RegExp _address =
    RegExp(r'^\d+(?:-\d+)*(?:-[\u0621-\u064A]\u0640?)?$');

/// The leading address of a cell that carries one and then prose:
/// `2-3-4-4-1 (p.2-38 points at it)`.
final RegExp _leadingAddress = RegExp(r'^(\d+(?:-\d+)*)');

List<CodeTableRow> _parseTables(String tsv) {
  final List<CodeTableRow> out = <CodeTableRow>[];
  for (final String line in tsv.split('\n')) {
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    final List<String> cells = line.split('\t');
    // Eight columns: the number, the edition, the printed form, the page, the
    // clause, where the page came from, the state and the note. A row with
    // fewer is a row this reader does not understand, and it is skipped rather
    // than read with the columns shifted by one.
    if (cells.length < 8) continue;
    final String number = cells[0].trim();
    if (!_address.hasMatch(number)) continue;
    final String clauseCell = cells[4].trim();
    final RegExpMatch? lead = _leadingAddress.firstMatch(clauseCell);
    final String stateWord = cells[6].trim();
    out.add(
      CodeTableRow(
        number: number,
        printed: cells[2].trim(),
        page: cells[3].trim(),
        clause: lead == null ? clauseCell : lead.group(1)!,
        stateWord: stateWord,
        state: readStateOf(stateWord),
        evidence: cells[7].trim(),
      ),
    );
  }
  return out;
}

List<ClauseRow> _parseClauses(String markdown) {
  final List<ClauseRow> out = <ClauseRow>[];
  for (final String line in markdown.split('\n')) {
    final String s = line.trim();
    if (!s.startsWith('|')) continue;
    final List<String> cells = s.split('|');
    // A seven-cell row is `| a | b | ... | g |`: the split puts an empty piece
    // on each end, so seven cells arrive as nine pieces.
    if (cells.length < 9) continue;
    final String address = cells[1].trim();
    if (!_address.hasMatch(address)) continue;
    final String stateWord = cells[6].trim();
    final String evidence = cells[7].trim();
    out.add(
      ClauseRow(
        address: address,
        item: cells[2].trim(),
        page: cells[3].trim(),
        printed: cells[4].trim(),
        title: cells[5].trim(),
        stateWord: stateWord,
        state: readStateOf('$stateWord $evidence'),
        evidence: evidence,
      ),
    );
  }
  return out;
}

List<ChapterFourRow> _parseChapterFour(String tsv) {
  final List<ChapterFourRow> out = <ChapterFourRow>[];
  for (final String line in tsv.split('\n')) {
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    final List<String> cells = line.split('\t');
    // Seven columns: the printed form, the address, the page, the title, the
    // state, the resolution and the method.
    if (cells.length < 7) continue;
    final String address = cells[1].trim();
    if (!_address.hasMatch(address)) continue;
    final String stateWord = cells[4].trim();
    out.add(
      ChapterFourRow(
        printed: cells[0].trim(),
        address: address,
        page: cells[2].trim(),
        title: cells[3].trim(),
        stateWord: stateWord,
        state: readStateOf(stateWord),
        dpi: cells[5].trim(),
        method: cells[6].trim(),
      ),
    );
  }
  return out;
}

/// The registers, read out of the app's own bundle.
///
/// [bundle] is the caller's when a test hands one over; the app's is
/// [rootBundle]. A failure here is the asset not being in the build, and it is
/// thrown rather than swallowed: a page that printed "0 tables" for a missing
/// file would be reporting a packaging mistake as the state of the code.
Future<CodeRegister> loadCodeRegister([AssetBundle? bundle]) async {
  final AssetBundle b = bundle ?? rootBundle;
  return parseCodeRegister(
    tablesTsv: await b.loadString(CodeRegisterPaths.tables),
    clauseMarkdown: await b.loadString(CodeRegisterPaths.clauses),
    chapterFourTsv: await b.loadString(CodeRegisterPaths.chapterFour),
  );
}
