// The code's tables and clauses, as this build knows them.
//
// The page computes nothing. It reads the three registers the readings were
// written into - `docs/references/table-page-map.tsv`, `docs/clause-readings.md`
// and `docs/references/ch4-page-reads.tsv` - and prints what each row says:
// the address, the page, the state of the read and the evidence behind it.
//
// Two things are deliberate. A row whose page was never opened is shown, not
// hidden: the reader's question is "which of these can I stand on", and a list
// that silently holds only the read rows answers it with a shorter list. And
// every count is computed from the rows under it, so a number on this page
// cannot survive the row it counts.
import 'package:flutter/material.dart';

import '../../data/code_register.dart';
import '../../data/code_tables.dart';
import '../../widgets/code_table_card.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// What the filter offers: every row, the rows a page was read for, and the
/// rest.
enum RegisterFilter { all, readOnThePage, notReadOnThePage }

/// The rows the page shows, by the key a test can hold it to.
///
/// The page is a filter over three registers, and the one failure that would
/// not be visible on screen is a row the filter dropped: the list is shorter
/// and still looks right. This function is the same filter the page uses, so a
/// test can say "every row of the register is one entry, and no entry twice".
List<String> registerRowKeys(CodeRegister r, RegisterFilter filter) {
  bool keeps(ReadState s) => switch (filter) {
        RegisterFilter.all => true,
        RegisterFilter.readOnThePage => s == ReadState.readOnThePage,
        RegisterFilter.notReadOnThePage => s != ReadState.readOnThePage,
      };
  return <String>[
    for (final CodeTableRow t in r.tables)
      if (keeps(t.state)) 'table:${t.number}',
    // A clause address is not unique in the register: one clause carries
    // several items, and the same address is written twice with a different
    // printed page. The key is the row, so it carries the page and the text
    // beside the address.
    for (final ClauseRow c in r.clauses)
      if (keeps(c.state)) 'clause:${c.citation}@${c.page}|${c.title}',
    for (final ChapterFourRow c in r.chapterFour)
      if (keeps(c.state)) 'chapter4:${c.address}@${c.page}|${c.title}',
  ];
}

class TablesScreen extends StatefulWidget {
  const TablesScreen({
    super.key,
    this.register,
    this.loader,
    this.tablesLoader,
    this.cells,
  });

  /// Given in a test; the shipped registers otherwise.
  final CodeRegister? register;

  /// How the registers are read. A test passes one that answers at once; the
  /// app reads the bundle.
  final Future<CodeRegister> Function()? loader;

  /// How the cells are read. A test hands its own; the app reads the bundle.
  final Future<Map<String, CodeTable>> Function()? tablesLoader;

  /// Given in a test, so a card can be drawn without a bundle.
  final Map<String, CodeTable>? cells;

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  CodeRegister? _register;
  Map<String, CodeTable> _cells = codeTables;
  String? _failure;
  RegisterFilter _filter = RegisterFilter.all;

  @override
  void initState() {
    super.initState();
    final CodeRegister? given = widget.register;
    if (given != null) {
      _register = given;
      _cells = widget.cells ?? codeTables;
      return;
    }
    _read();
  }

  Future<void> _read() async {
    try {
      final CodeRegister r =
          await (widget.loader ?? loadCodeRegister)();
      // The cells, from their own file, parsed once here rather than in build.
      // A missing asset throws, and the catch below shows it: a page that said
      // "no tables" for a missing file would report a packaging mistake as the
      // state of the code.
      final Map<String, CodeTable> cells =
          await (widget.tablesLoader ?? loadCodeTables)();
      if (!mounted) return;
      setState(() {
        _register = r;
        _cells = cells;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _failure = '$e');
    }
  }

  bool _keeps(ReadState s) => switch (_filter) {
        RegisterFilter.all => true,
        RegisterFilter.readOnThePage => s == ReadState.readOnThePage,
        RegisterFilter.notReadOnThePage => s != ReadState.readOnThePage,
      };

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final CodeRegister? r = _register;

    if (_failure != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('THE CODE TABLES'),
            subtitle: tr('the registers could not be read'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('The page shows nothing because the registers are not '
                    'in this build.'),
                    style: ts(context, size: 12.5, color: t.text)),
                const SizedBox(height: 6),
                Text(_failure!, style: ts(context, size: 11.5, color: t.amber)),
                const SizedBox(height: 8),
                Text(tr('Step: the three files have to be declared as assets '
                    'in pubspec.yaml, and the paths are the repository\'s own.'),
                    style: ts(context, size: 12, color: t.muted)),
              ],
            ),
          ),
        ],
      );
    }

    if (r == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('THE CODE TABLES'),
            subtitle: tr('reading the registers'),
            child: Text(tr('Reading the three registers the readings were '
                'written into.'),
                style: ts(context, size: 12.5, color: t.muted)),
          ),
        ],
      );
    }

    final List<_Entry> entries = _entries(r);
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int i) {
        final _Entry e = entries[i];
        return switch (e) {
          _Filter() => _filterRow(context),
          _Head() => _head(context, t, e),
          _Note() => _note(context, t, e),
          _Table() => _tableRow(context, t, e.row),
          _Clause() => _clauseRow(context, t, e.row),
          _ChapterFour() => _chapterRow(context, t, e.row),
        };
      },
    );
  }

  /// The page, flattened: a header, the filter, then three sections.
  ///
  /// One list rather than nested scroll views: a screen with three scrolling
  /// regions inside a scrolling page is a screen whose last section cannot be
  /// reached on a phone.
  List<_Entry> _entries(CodeRegister r) {
    final List<_Table> tables = <_Table>[
      for (final CodeTableRow row in r.tables)
        if (_keeps(row.state)) _Table(row),
    ];
    final List<_Clause> clauses = <_Clause>[
      for (final ClauseRow row in r.clauses)
        if (_keeps(row.state)) _Clause(row),
    ];
    final List<_ChapterFour> chapter = <_ChapterFour>[
      for (final ChapterFourRow row in r.chapterFour)
        if (_keeps(row.state)) _ChapterFour(row),
    ];
    return <_Entry>[
      _Head(
        tr('THE CODE TABLES'),
        trf('{0} rows across three registers: the numbered tables, the clauses '
            'the app cites, and chapter 4 clause by clause',
            <String>['${r.total}']),
      ),
      if (r.byState[ReadState.notRecorded] != null)
        _Note(
          trf('{0} rows have no state in the register: nobody has opened a page '
              'for them, and they are printed as unstated rather than as read',
              <String>['${r.byState[ReadState.notRecorded]}']),
          warn: true,
        ),
      const _Filter(),
      _Head(tr('THE TABLES'),
          trf('{0} rows, one per numbered table of the code',
              <String>['${r.tables.length}'])),
      if (tables.isEmpty) _Note(tr('nothing here matches the filter')),
      ...tables,
      _Head(tr('THE CLAUSES'),
          trf('{0} rows, one per clause the app cites',
              <String>['${r.clauses.length}'])),
      if (clauses.isEmpty) _Note(tr('nothing here matches the filter')),
      ...clauses,
      _Head(tr('CHAPTER 4, CLAUSE BY CLAUSE'),
          trf('{0} rows, one per clause of chapter 4',
              <String>['${r.chapterFour.length}'])),
      if (chapter.isEmpty) _Note(tr('nothing here matches the filter')),
      ...chapter,
      _Head(tr('WHAT THIS PAGE DOES NOT SAY'), ''),
      _Note(tr('It does not say a clause is compliant or that a number is '
          'right. It says which page was opened, at what resolution, and what '
          'the register recorded - and a row nobody read is printed as one.')),
    ];
  }

  Widget _head(BuildContext context, AppTokens t, _Head h) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: SectionCard(
        title: h.title,
        subtitle: h.subtitle.isEmpty ? null : h.subtitle,
        child: const SizedBox.shrink(),
      ),
    );
  }

  Widget _filterRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SectionCard(
        title: tr('SHOW'),
        subtitle: tr('the rows a page was read for, or every row'),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final (RegisterFilter f, String label)
                in <(RegisterFilter, String)>[
              (RegisterFilter.all, tr('every row')),
              (RegisterFilter.readOnThePage, tr('read on the page')),
              (RegisterFilter.notReadOnThePage, tr('not read on the page')),
            ])
              ChoiceChip(
                label: Text(label, style: ts(context, size: 11.5)),
                selected: _filter == f,
                onSelected: (_) => setState(() => _filter = f),
              ),
          ],
        ),
      ),
    );
  }

  Widget _note(BuildContext context, AppTokens t, _Note note) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        note.text,
        style: ts(context, size: 11.5, color: note.warn ? t.amber : t.muted),
      ),
    );
  }

  /// True when a cell holds something a reader can use: not empty, not the
  /// register's em dash, and not the question mark it writes when it does not
  /// know. The registers use all three for "nothing here", and a row that
  /// printed «بند —» beside a table with no clause reads as a clause whose
  /// number was lost.
  bool _has(String v) {
    final String s = v.trim();
    return s.isNotEmpty && s != '\u2014' && s != '-' && s != '\u061F';
  }

  /// True when a page cell carries digits. «ص.» alone is the register saying it
  /// has no page, and a page reference with no number in it is a reference to
  /// nowhere.
  bool _page(String v) => _has(v) && RegExp(r'\d').hasMatch(v);

  Widget _tableRow(BuildContext context, AppTokens t, CodeTableRow row) {
    // The cells, when the app holds them: the card is the table, and the
    // evidence goes small under it instead of in a paragraph on its face.
    final CodeTable? cells = _cells[row.number];
    if (cells != null) return CodeTableCard(table: cells);
    return _Row(
      state: row.state,
      title: trf('Table {0}', <String>[row.number]),
      page: _page(row.page) ? row.page : '',
      detail: row.evidence,
      chips: <String>[
        if (_has(row.clause)) trf('cl. {0}', <String>[row.clause]),
        if (_has(row.printed)) trf('printed {0}', <String>[row.printed]),
      ],
    );
  }

  Widget _clauseRow(BuildContext context, AppTokens t, ClauseRow row) {
    return _Row(
      state: row.state,
      title: row.citation,
      page: row.pageKnown && _page(row.page) ? row.page : '',
      detail: row.evidence,
      body: row.title,
      chips: <String>[
        if (_has(row.printed)) trf('printed {0}', <String>[row.printed]),
        if (!row.pageKnown) tr('no page recorded'),
      ],
    );
  }

  Widget _chapterRow(BuildContext context, AppTokens t, ChapterFourRow row) {
    return _Row(
      state: row.state,
      title: row.address,
      page: _page(row.page) ? row.page : '',
      detail: row.method,
      body: row.title,
      chips: <String>[
        if (_has(row.printed)) trf('printed {0}', <String>[row.printed]),
        if (_has(row.dpi)) trf('{0} dpi', <String>[row.dpi]),
      ],
    );
  }
}

// ---------------------------------------------------------------- the entries
//
// The page is one flat list, so a row is an object rather than a widget: a
// ListView.builder can then build the four hundred rows it holds one screenful
// at a time.

sealed class _Entry {
  const _Entry();
}

class _Head extends _Entry {
  const _Head(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// The filter's own row: it holds no data, so it is a marker and the state is
/// read from the page.
class _Filter extends _Entry {
  const _Filter();
}

class _Note extends _Entry {
  const _Note(this.text, {this.warn = false});
  final String text;

  /// True for a line the reader has to act on: the rows nobody read, and how
  /// many there are. A note in the muted grey beside forty others is a note
  /// nobody stops at.
  final bool warn;
}

class _Table extends _Entry {
  const _Table(this.row);
  final CodeTableRow row;

  /// The cells, when the app holds them for this table. Null is "the reading
  /// has not been handed over in this shape", and the row then keeps its
  /// evidence behind a tap, as before.
  CodeTable? get cells => codeTables[row.number];
}

class _Clause extends _Entry {
  const _Clause(this.row);
  final ClauseRow row;
}

class _ChapterFour extends _Entry {
  const _ChapterFour(this.row);
  final ChapterFourRow row;
}

// ------------------------------------------------------------------- one row

/// One register row: the state, the address, the page, and - on a tap - the
/// evidence the register holds for it.
///
/// The evidence is behind a tap because some of it is a page's worth of notes,
/// and a list where every row is ten lines is a list nobody scrolls. The row is
/// still complete: what is hidden is the note, never the state.
class _Row extends StatefulWidget {
  const _Row({
    required this.state,
    required this.title,
    required this.page,
    required this.detail,
    this.body = '',
    this.chips = const <String>[],
  });

  final ReadState state;
  final String title;
  final String page;
  final String detail;
  final String body;
  final List<String> chips;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _open = false;

  Color _stateColor(AppTokens t) => switch (widget.state) {
        ReadState.readOnThePage => t.ok,
        ReadState.disputed || ReadState.invented => t.fail,
        ReadState.numberOnly ||
        ReadState.partial ||
        ReadState.fromTheIndex =>
          t.warn,
        ReadState.needsConfirmation || ReadState.notRecorded => t.muted,
      };

  String get _stateLabel => switch (widget.state) {
        ReadState.readOnThePage => tr('read on the page'),
        ReadState.numberOnly => tr('the number was read, not the text'),
        ReadState.partial => tr('partly read'),
        ReadState.fromTheIndex => tr('from the contents list'),
        ReadState.disputed => tr('two readings disagree'),
        ReadState.needsConfirmation => tr('transcribed, not checked on the page'),
        ReadState.invented => tr('an address the print does not carry'),
        ReadState.notRecorded => tr('the register holds no state'),
      };

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Color c = _stateColor(t);
    final bool hasDetail = widget.detail.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: hasDetail ? () => setState(() => _open = !_open) : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The address on its own line, the state under it. The state
                // label is a sentence - "the number was read, not the text" -
                // and beside a long address on a 360 px phone it overflowed the
                // row by 60 pixels: a chip and an address cannot share a line
                // when neither may be cut.
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.title,
                        style: ts(context,
                            size: 13, weight: FontWeight.w600, tnum: true),
                      ),
                    ),
                    if (widget.page.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(pageRef(widget.page),
                          style: ts(context,
                              size: 11.5, color: t.muted, tnum: true)),
                    ],
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: c.op(0.14),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          _stateLabel,
                          style: ts(context,
                              size: 9.5, weight: FontWeight.w700, color: c),
                        ),
                      ),
                      for (final String chip in widget.chips)
                        Text(chip, style: ts(context, size: 10, color: t.faint)),
                    ],
                  ),
                ),
                if (widget.body.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      widget.body,
                      maxLines: _open ? 40 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: ts(context, size: 12, color: t.text, height: 1.35),
                    ),
                  ),
                if (_open && hasDetail)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      widget.detail,
                      style: ts(context, size: 11, color: t.muted, height: 1.4),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
