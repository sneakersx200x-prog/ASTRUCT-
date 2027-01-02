// The verification tab: every check the designs made, on one page.
//
// The rows existed and nothing showed them. `checksForModel` collected them, the
// results board turned the list into a count - "48 of 60 elements" - and the
// count says there is a problem without saying where. A slab 180 mm thick was
// designed, its top mesh was computed, the row said FAIL, and no page in the app
// printed it: the app knew the slab was over the clause and kept it to itself.
//
// The order is the reader's, not the engine's: what failed, then what could not
// be computed, then everything else, and the rows that passed last. An engineer
// opens this page to find the problem; a page that starts with ninety green rows
// makes him scroll for it.
import 'package:flutter/material.dart';

import 'package:astruct/l10n/l10n.dart';
import '../../engine/results/check.dart';
import '../../engine/results/check_text.dart';
import '../../engine/results/checks_for_model.dart';
import '../../engine/results/required_inputs.dart';
import '../../engine/results/source_ref.dart';
import '../../engine/results/project_reading.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/no_project_door.dart';
import '../../widgets/section_card.dart';
import '../../widgets/gap_name.dart';

/// The page's own order: a failure first, then a row that could not be
/// computed, then the states that are not a verdict on the element, and a pass
/// last. Ties keep the engine's order, which groups an element's rows together.
int verificationRank(CheckVerdict v) => switch (v) {
  CheckVerdict.fail => 0,
  CheckVerdict.notComputed => 1,
  CheckVerdict.review => 2,
  CheckVerdict.notChecked => 3,
  CheckVerdict.notApplicable => 4,
  CheckVerdict.silent => 5,
  CheckVerdict.pass => 6,
};

/// The rows in the page's order. Stable: two rows of one element that rank the
/// same keep the order their engine made them in.
List<ElementCheck> verificationOrder(List<ElementCheck> rows) {
  final List<ElementCheck> out = List<ElementCheck>.of(rows);
  final Map<ElementCheck, int> seat = <ElementCheck, int>{
    for (int i = 0; i < rows.length; i++) rows[i]: i,
  };
  out.sort((ElementCheck a, ElementCheck b) {
    final int byRank =
        verificationRank(a.check.verdict).compareTo(verificationRank(b.check.verdict));
    if (byRank != 0) return byRank;
    return seat[a]!.compareTo(seat[b]!);
  });
  return out;
}

/// The element families the engine decided nothing about, named with the
/// reason the rows carry.
///
/// The header counts rows, and a family with no design is one `notComputed` row
/// among five hundred: on a project whose column design was refused the page
/// read «184 passed · 501 rows in all · 2 not computed», and the two rows that
/// said the columns were never designed were two numbers inside a count that
/// read as a clean building. The family that failed was the one thing the
/// header could not say in words.
///
/// So a family is named here when none of its rows is a verdict the engine
/// made - pass, fail or review. A family with one decided row is a family that
/// was checked, whatever else its rows say.
List<({String name, String reason})> familiesWithNoChecks(
  List<ElementCheck> rows,
) {
  final Map<String, List<ElementCheck>> byFamily =
      <String, List<ElementCheck>>{};
  for (final ElementCheck r in rows) {
    (byFamily[r.elementKey] ??= <ElementCheck>[]).add(r);
  }
  final List<({String name, String reason})> out =
      <({String name, String reason})>[];
  byFamily.forEach((String key, List<ElementCheck> family) {
    final bool decided = family.any((ElementCheck r) =>
        r.check.verdict == CheckVerdict.pass ||
        r.check.verdict == CheckVerdict.fail ||
        r.check.verdict == CheckVerdict.review);
    if (decided) return;
    // The row's own sentence first: `fillInEn` names the field that closes the
    // gap, and it is the one a reader can act on.
    String reason = '';
    for (final ElementCheck r in family) {
      final String s = r.check.fillInEn.isNotEmpty
          ? r.check.fillInEn
          : (r.check.noteEn.isNotEmpty ? r.check.noteEn : '');
      if (s.isNotEmpty) {
        reason = s;
        break;
      }
    }
    out.add((
      name: trf(key, const <String>['']).trim(),
      reason: reason.isEmpty ? tr('nothing was computed for it') : tr(reason),
    ));
  });
  return out;
}

class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

/// A model key in the page's words. The gap is the answer, and a key an
/// engineer has to look up is not an answer: each one is the field's own name
/// on the sheet that writes it.
/// The sentence a page with no rows prints, and what the reader does about it.
///
/// Three states, and each has two lines: what is missing, and the step that
/// fixes it. A page that says only the first leaves the engineer knowing
/// something is wrong and not what to do about it, which is half the job.
///
/// The decision is here rather than inside the state so all three are tested:
/// two of them a fixture reaches, and the third - a project whose design has
/// not run - is a state no small fixture lands in, which is exactly the state
/// that would otherwise ship untested.
({String? why, String? next, String? nav}) verificationEmpty({
  required bool hasProject,
  required bool hasModel,
  required bool hasRows,
  /// What the model is missing, when it is missing. Without it this page said
  /// "no spans are entered" whatever was missing, and sent an engineer to type
  /// spans he had already entered.
  List<String> modelGaps = const <String>[],
  /// The design is running off the main isolate and has not answered yet. It is
  /// not a missing project and not a missing model: the page has everything it
  /// needs and is waiting for the numbers.
  bool computing = false,
}) {
  if (hasProject && hasModel && computing && !hasRows) {
    return (
      nav: null,
      why: tr('the design is being computed'),
      next: tr(
        'the numbers fill this page when the run finishes; there is nothing to '
        'type or open',
      ),
    );
  }
  if (!hasProject) {
    return (
      nav: null,
      why: tr('no project is open'),
      next: tr(
        'open a project, or make one, and this page is made from its own '
        'numbers',
      ),
    );
  }
  if (!hasModel) {
    final bool grid =
        modelGaps.isEmpty ||
        modelGaps.contains('xSpans') ||
        modelGaps.contains('ySpans');
    if (grid) {
      return (
        why: tr('the project has no grid yet: no spans are entered'),
        next: tr(
          'enter the spans on the model screen, and the grid the checks run on '
          'exists',
        ),
        // The sentence names a screen and gives no way to reach it. The door
        // is the button: one tap to the page that holds the spans.
        nav: 'project',
      );
    }
    return (
      nav: null,
      why: trf('the building is not built yet: {0} is not entered', <String>[
        modelGaps.map(gapName).join(' · '),
      ]),
      next: tr(
        'the project sheet holds the building: open it and fill the field it '
        'names',
      ),
    );
  }
  if (!hasRows) {
    return (
      nav: null,
      why: tr('no element design has run: nothing has been checked yet'),
      next: tr(
        'open the element you are designing and run its design, and its rows '
        'are listed here',
      ),
    );
  }
  return (why: null, next: null, nav: null);
}

class _VerificationScreenState extends State<VerificationScreen> {
  List<ElementCheck>? _rows;
  int? _key;
  String? _why;

  /// Whether the page is empty because no project is open: the one empty state
  /// that has a door, because it is the one the reader can go through himself.
  bool _door = false;

  /// What the reader does about [_why].
  ///
  /// A page that is empty and says only that it is empty leaves him to work out
  /// whether the app is broken, whether he opened the wrong thing, or whether
  /// there is nothing to see yet. Each state here names the next step.
  String? _next;

  /// The screen that holds what this page is missing, when one does. The
  /// sentence names it; the button is the way there.
  String? _nav;

  /// The rows, read once per change of the project's values: the column design
  /// and the footings chain are what this page costs, and a theme or a scroll
  /// must not pay for them again.
  List<ElementCheck> _rowsFor(AppState app) {
    final int key = Object.hash(app.revision.value, app.valueRevision.value);
    if (_rows != null && _key == key) return _rows!;
    _key = key;
    final project = app.project;
    final model = app.model;
    if (project == null || model == null) {
      _rows = const <ElementCheck>[];
      final ({String? why, String? next, String? nav}) empty = verificationEmpty(
        hasProject: project != null,
        hasModel: model != null,
        hasRows: false,
      );
      _why = empty.why;
    _nav = empty.nav;
      _nav = empty.nav;
      _next = empty.next;
      _door = project == null;
      return _rows!;
    }
    final ProjectReading? reading = app.reading();
    if (reading == null) {
      _rows = const <ElementCheck>[];
      final ({String? why, String? next, String? nav}) empty = verificationEmpty(
        hasProject: true,
        hasModel: true,
        hasRows: false,
        computing: app.computing,
      );
      _why = empty.why;
    _nav = empty.nav;
      _nav = empty.nav;
      _next = empty.next;
      _door = false;
      return _rows!;
    }
    _rows = verificationOrder(checksForModel(reading));
    final ({String? why, String? next, String? nav}) empty = verificationEmpty(
      hasProject: true,
      hasModel: true,
      hasRows: _rows!.isNotEmpty,
    );
    _why = empty.why;
    _nav = empty.nav;
    _next = empty.next;
    _door = false;
    return _rows!;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final List<ElementCheck> rows = _rowsFor(app);

    int of(CheckVerdict v) =>
        rows.where((ElementCheck r) => r.check.verdict == v).length;
    // The families the engine decided nothing about, named with the reason
    // their own rows carry. A header that counts rows cannot say this.
    final List<({String name, String reason})> absent = familiesWithNoChecks(rows);
    // Every state the list holds, and the count of rows, so the header adds up.
    // It named four of the seven and printed the total beside them: 501 against
    // 540, with 39 rows in states the header never mentioned - not applicable,
    // not checked, silent. A header that names four states and shows a fifth
    // total is a label that describes part of what it covers, which is the
    // defect this page's card exists for.
    // A state with no rows in it is not information: "0 not checked · 0 silent"
    // costs the reader a scan and tells him nothing. Every state that exists is
    // named, the zeros are left out, and the total stays so the line still adds
    // up - 1 + 59 + 20 + 39 + 421 = 540 on the reference building.
    String state(int n, String key) =>
        trf(key, <String>['$n']);
    final List<String> parts = <String>[
      if (of(CheckVerdict.fail) > 0) state(of(CheckVerdict.fail), '{0} failed'),
      if (of(CheckVerdict.notComputed) > 0)
        state(of(CheckVerdict.notComputed), '{0} not computed'),
      if (of(CheckVerdict.review) > 0)
        state(of(CheckVerdict.review), '{0} under review'),
      if (of(CheckVerdict.notApplicable) > 0)
        state(of(CheckVerdict.notApplicable), '{0} not applicable'),
      if (of(CheckVerdict.notChecked) > 0)
        state(of(CheckVerdict.notChecked), '{0} not checked'),
      if (of(CheckVerdict.silent) > 0)
        state(of(CheckVerdict.silent), '{0} silent'),
      if (of(CheckVerdict.pass) > 0) state(of(CheckVerdict.pass), '{0} passed'),
      state(rows.length, '{0} rows in all'),
      if (absent.isNotEmpty)
        trf('{0} families have no check: {1}', <String>[
          '${absent.length}',
          absent
              .map((({String name, String reason}) a) => '${a.name} - ${a.reason}')
              .join(' · '),
        ]),
    ];
    final String counts = <String>[
      ...parts,
      // The list is sorted worst first, and a page that does not say so invites
      // the reader to assume it is not sorted at all. One word, in the header,
      // rather than the second line that used to repeat the total.
      tr('worst first'),
    ].join(' · ');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('Verification'),
          subtitle: counts,
          child: _why != null
              ? (_door
                  ? NoProjectDoor(reason: _why!, next: _next)
                  : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(_why!, style: ts(context, size: 12.5, color: t.warn)),
                    if (_next != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          _next!,
                          style: ts(context, size: 12.5, color: t.muted),
                        ),
                      ),
                    if (_nav != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: FilledButton.tonal(
                          onPressed: () => context.app.setNav(_nav!),
                          child: Text(tr('Open the page that holds it')),
                        ),
                      ),
                  ],
                ))
              // The row count moved into the header line, where it can be
              // checked against the states beside it. A second line repeating
              // the total was the shape before the header named every state.
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 12),
        VerificationList(rows: rows),
      ],
    );
  }
}

/// The glyph for a verdict, as an icon: the same seven shapes the model's own
/// marks draw, from a font the app ships rather than from the text.
IconData _markIcon(CheckVerdict v) => switch (v) {
  CheckVerdict.pass => Icons.check,
  CheckVerdict.fail => Icons.close,
  CheckVerdict.notComputed => Icons.remove,
  CheckVerdict.review => Icons.help_outline,
  CheckVerdict.silent => Icons.block,
  CheckVerdict.notChecked => Icons.not_interested,
  CheckVerdict.notApplicable => Icons.circle_outlined,
};

/// The rows, as the page draws them. One widget, so a golden can show the list
/// the screen shows without standing up a whole project behind it.
class VerificationList extends StatelessWidget {
  const VerificationList({super.key, required this.rows});

  final List<ElementCheck> rows;

  /// One printed row per reason. Twenty-four footing groups said the same four
  /// sentences, so one fact took four screens and the page looked like it had
  /// far more wrong with it than it did. Rows with no number of their own and
  /// the same sentence print once, with the count of what they stand for; a row
  /// that is the only one of its kind prints exactly as it did.
  ///
  /// Only rows with no value and no limit are grouped: two passes that share a
  /// sentence are still two different numbers, and folding them would hide the
  /// second one.
  static List<_RowGroup> group(List<ElementCheck> rows) {
    final Map<String, _RowGroup> byKey = <String, _RowGroup>{};
    for (final ElementCheck row in rows) {
      final bool numberless =
          row.check.value == null && row.check.limit == null;
      final String key = numberless
          ? '${row.check.verdict}|${row.check.nameKey}|${row.check.note()}'
          : 'row-${byKey.length}-${row.elementId}-${row.check.id}';
      final _RowGroup? g = byKey[key];
      if (g == null) {
        byKey[key] = _RowGroup(row);
      } else {
        g.count++;
      }
    }
    return byKey.values.toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final List<_RowGroup> groups = group(rows);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final _RowGroup g in groups)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CheckTile(row: g.first, groupCount: g.count),
          ),
      ],
    );
  }
}

/// Rows that print as one: the first of them, and how many it stands for.
class _RowGroup {
  _RowGroup(this.first);
  final ElementCheck first;
  int count = 1;
}

/// The clause a reference opens with, and the item it names: the reference
/// `6-2-1-2-3 item 2, with 4-2-5-4-1 item ب` opens with `6-2-1-2-3 item 2`.
/// Empty when the reference does not open with a clause number at all.
String _openingClause(String reference) {
  final Match? m =
      RegExp(r'^[0-9]+(?:-[0-9]+)+(?:\s+item\s+[^\s,]+)?').firstMatch(reference);
  return m?.group(0) ?? '';
}

/// The line under a row: the book and the page, and a second clause when the
/// row stands on one.
///
/// The row's own name already says its clause - "امتداد السيخ بعد منطقة الشد،
/// البند ٢ من 6-2-1-2-3" - and the line under it said it again, in English and
/// in Latin digits: one clause printed twice in one card. The name keeps the
/// clause; this line keeps the book, the page and whatever the name does not
/// say. A row whose name carries no clause prints the whole citation as before,
/// so nothing loses its reference.
String _sourceLine(Check check, CheckText text) {
  final SourceRef src = check.source;
  final String opening = _openingClause(src.reference);
  if (src.edition.isEmpty || opening.isEmpty || !text.name.contains(opening.split(' ').first)) {
    return src.label;
  }
  final String rest = src.reference
      .substring(opening.length)
      .replaceFirst(RegExp(r'^[\s,]+'), '')
      .trim();
  return <String>[
    src.edition,
    if (rest.isNotEmpty) rest,
    // The page is isolated where it sits, not the line it sits in: a hyphen
    // between two digits is neutral, so in an Arabic paragraph "6-7" printed
    // "7-6" the moment the Latin clause that used to anchor it left the line.
    // The mark belongs to the number, so the number reads the same in any
    // sentence that later puts it somewhere else.
    if (src.page.isNotEmpty) pageRef(src.page),
  ].join('  ·  ');
}

/// The row's number against what it was held to.
///
/// A row that computed nothing has no number, and the value cell said so by
/// printing the verdict word in the number's place: a review row read
/// "660  /  مراجعة", a number and a word in one cell, with the verdict printed
/// again at the top of the same card. The cell now says there is no number to
/// compare, and the limit the row will be held to follows it, so the sentence
/// is the row's own and not a verdict read twice.
String _valueLine(CheckText text) {
  if (text.hasValue) return '${text.value}  /  ${text.limit}';
  final String none = tr('no number to compare');
  return text.limit == kNoCell ? none : '$none  ·  ${tr('limit')}: ${text.limit}';
}

class CheckTile extends StatefulWidget {
  const CheckTile({super.key, required this.row, this.groupCount = 1});

  final ElementCheck row;

  /// How many rows this tile stands for. One means the tile is the row.
  final int groupCount;

  @override
  State<CheckTile> createState() => _CheckTileState();
}

class _CheckTileState extends State<CheckTile> {
  /// Whether the row's assumptions are showing. Closed on every row: seven of
  /// them printed in full opened the row on a paragraph, and the line that says
  /// what is missing sat under all of it.
  bool _assumptionsOpen = false;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final ElementCheck row = widget.row;
    final Check check = row.check;
    final CheckText text = CheckText.of(check);
    final Color colour = switch (check.verdict) {
      CheckVerdict.fail => t.rose,
      CheckVerdict.notComputed => t.warn,
      CheckVerdict.review => t.amber,
      CheckVerdict.pass => t.muted,
      _ => t.faint,
    };
    final List<String> assumptions = check.assumptions;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // The mark is drawn, not typed. The seven glyphs the model
              // carries are missing from both faces the app ships, and an Arabic
              // phone printed a box where the verdict should be - the one place
              // a reader looks first. An icon has no font to be missing from.
              Icon(_markIcon(check.verdict), size: 16, color: colour),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  // One word when the element and the check are the same word:
                  // the columns group's key is `Columns`, and its rows printed
                  // it as the check's name too, so the tile read
                  // «الأعمدة · الأعمدة».
                  widget.groupCount > 1
                      ? '${text.name} \u00b7 ${trf('{0} groups', <String>['${widget.groupCount}'])}'
                      : row.elementLabel(trf) == text.name
                      ? text.name
                      : '${row.elementLabel(trf)} \u00b7 ${text.name}',
                  style: ts(context, size: 13, weight: FontWeight.w600, color: t.text),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                text.verdict,
                style: ts(context, size: 10.5, weight: FontWeight.w700, color: colour),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // The pair is Latin: a number, a slash, a number, and a unit after
          // each. Left in the Arabic paragraph it prints «kNm / 120.556 kNm
          // 83.04» - the value and the limit swap places, and a check whose
          // numbers are the wrong way round reads as a check that failed.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              _valueLine(text),
              style: ts(context, size: 12, color: t.text),
            ),
          ),
          // What is missing comes first, directly under the number it is
          // missing for: it is the one line that tells the reader what to do,
          // and it used to sit under a paragraph of assumptions.
          if (text.fillIn.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(text.fillIn, style: ts(context, size: 11, color: t.warn, height: 1.35)),
          ],
          // The same door the required-inputs card prints. A row that says
          // "not computed: the horizontal load" and stops has told the reader
          // what is wrong and left him to find the page; this is the page.
          if (inputPlaceFor(check.needsInput) != null) ...<Widget>[
            const SizedBox(height: 2),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => context.app
                    .openInputPlace(inputPlaceFor(check.needsInput)!),
                style: TextButton.styleFrom(
                  foregroundColor: t.blue,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(tr('Enter'),
                    style: ts(context,
                        size: 12, weight: FontWeight.w700, color: t.blue)),
              ),
            ),
          ],
          if (text.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(text.note, style: ts(context, size: 11, color: t.muted, height: 1.35)),
          ],
          if (assumptions.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            InkWell(
              onTap: () => setState(() => _assumptionsOpen = !_assumptionsOpen),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    _assumptionsOpen
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 16,
                    color: t.faint,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    trf('assumptions ({0})', <String>['${assumptions.length}']),
                    style: ts(context, size: 11, color: t.faint),
                  ),
                ],
              ),
            ),
            if (_assumptionsOpen)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final String a in assumptions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '\u2022 $a',
                          style: ts(context, size: 11, color: t.faint, height: 1.35),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 4),
          Text(_sourceLine(check, text),
              style: ts(context, size: 10.5, color: t.faint)),
        ],
      ),
    );
  }
}
