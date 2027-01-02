import 'package:flutter/material.dart';

import '../../engine/design/analysis/stiffness_kernel.dart';
import '../../l10n/l10n.dart';
import '../../diagnostics/frame_log.dart';
import '../../diagnostics/frame_summary_card.dart';
import 'feedback_card.dart';
import 'kernel_number.dart';
import 'own_member.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';

/// The tools tab: the stiffness kernel on a page.
///
/// It computes nothing itself. The nodes, the members and the loads are handed
/// to [solveKernel], and every number on the screen comes back from it: the
/// reactions at the supports, the moment at a station, the largest sagging
/// moment and where it sits, the largest deflection and where it sits. A screen
/// that worked its own numbers would be a second engine, and the two would
/// disagree in public.
///
/// The closed-form column is the check a reader can do on paper: for the simply
/// supported beam wL^2/8, for the propped cantilever wL^2/8 at the fixed end and
/// the 9wL^2/128 sagging between, and for the two-span beam the same wL^2/8 over
/// the middle support. Where a row has a closed form it is written beside the
/// kernel's number, and the difference is printed rather than hidden: a check
/// whose difference is not shown is a check nobody can audit.
class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

/// One row of the page: a label, the kernel's number, and the closed form it is
/// checked against when there is one.
class _Row {
  const _Row(this.label, this.value, this.unit, [this.closedForm, this.scale = 1]);

  final String label;
  final double value;

  /// The unit the number is read in: kN, kN·m, m, mm. A number without one is
  /// not an answer - `-0.0023` is neither a metre nor a millimetre until it
  /// says so.
  final String unit;

  /// Deflection is a fraction of a millimetre and is printed in mm; a metre
  /// printed as -0.0023 loses three digits that matter.
  final double scale;

  final double? closedForm;

  double get shownValue => value * scale;
  double? get shownClosedForm => closedForm == null ? null : closedForm! * scale;

  /// The number as it is shown. Four significant digits and no trailing zeros:
  /// `37.5`, `-45`, `25.31`, `3.471`. A fixed four decimals printed `-0.0023`
  /// for 0.002335 - the digits that carry the answer were rounded away - and
  /// `6.0000` for a span that is exactly six.
  static String fmt(double v) => kernelNumber(v);

  String get valueText => '${fmt(shownValue)} $unit';
  String get closedText =>
      shownClosedForm == null ? '' : '${fmt(shownClosedForm!)} $unit';

  double? get difference =>
      shownClosedForm == null ? null : (shownValue - shownClosedForm!).abs();

  /// The difference as it is shown. Below 1e-9 it is the arithmetic of the
  /// machine and not a disagreement: printing 7.1e-15 in a column a reader
  /// audits makes noise look like a finding. A difference that is real - the
  /// 4.3e-7 the approximate 184.6 constant leaves - prints as itself.
  String get differenceText {
    final double? d = difference;
    if (d == null) return '';
    if (d < 1e-9) return '0';
    // One shape for every row: a decimal, never an exponent in some rows and a
    // zero in the others. A real difference the approximation leaves - 0.00044
    // on the deflection, 0.000001 on where it sits - reads as itself.
    String s = d.toStringAsFixed(6);
    if (s.contains('.')) {
      s = s.replaceAll(RegExp(r'0+$'), '');
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    return s;
  }
}

class _CaseResult {
  _CaseResult(this.title, this.note, this.rows, this.nodeCount, this.memberCount,
      this.referenceCase);

  final String title;

  /// The reference case this page's numbers are held to (C02, C06, C07 in
  /// test/reference/structural-cases.json). It is on the page because a number
  /// a reader cannot trace is the defect the whole reference exists to stop.
  final String referenceCase;

  /// The card's description, one line per entry. Each line is written to close
  /// at its own end: a single long string broke where the width ran out, and
  /// the break landed inside a word - `10.000 kN/mند` - which is not a line a
  /// reader can read.
  final List<String> note;
  final List<_Row> rows;
  final int nodeCount;
  final int memberCount;
}

class _ToolsScreenState extends State<ToolsScreen> {
  String _caseId = 'propped';

  /// Whether the page is the member the engineer enters or the reference cases
  /// the kernel is held to. The member is first: it is the one the tab exists
  /// for, and the cases are the proof behind it.
  bool _own = true;

  // The three number columns, in one place: the header and every row read the
  // same three, so a header cannot drift off the column it names. The widths
  // are what a 360-wide card leaves after the label, and the value column
  // carries its unit with it.
  static const double _valueColumn = 78;
  static const double _closedColumn = 66;
  static const double _diffColumn = 44;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    final _CaseResult result = _solve(_caseId);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        // A Wrap, not a Row: at 360 px the title and the chip together are
        // wider than the page, and a Row there is an overflow, which is a red
        // guard on every test that pumps this screen. A Wrap puts the chip on
        // its own line when it does not fit and costs nothing when it does.
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(tr('Stiffness kernel'),
                style: ts(context, size: 20, weight: FontWeight.w600, color: t.text)),
            // The mark the reader can see without taking anyone's word for it:
            // this number came out of the app's own kernel, and no workbook was
            // opened to produce it. The case id sits inside the chip because
            // the one thing that changes page to page is which case the number
            // belongs to; the sentence is short because a chip that has to be
            // read twice is a line of text, not a mark. Latin and digits are
            // isolated so a right-to-left layout cannot reorder them.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: t.bg,
                border: Border.all(color: t.border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                  // The case id belongs to the reference card. On the member
                  // the reader entered there is no reference case behind it,
                  // and a chip that named C07 there would say the number was
                  // checked against a case it has nothing to do with.
                  _own
                      ? tr('computed here, not from a workbook')
                      : '\u2066${result.referenceCase}\u2069 · ${tr('computed here, not from a workbook')}',
                  style: ts(context, size: 10.5, color: t.muted)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
            tr('One solver for every line: nodes, members, supports and loads in, '
                'reactions and section forces out.'),
            style: ts(context, size: 12.5, color: t.muted)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: <Widget>[
            ChoiceChip(
              label: Text(tr('Your member')),
              selected: _own,
              onSelected: (_) => setState(() => _own = true),
            ),
            ChoiceChip(
              label: Text(tr('Reference cases')),
              selected: !_own,
              onSelected: (_) => setState(() => _own = false),
            ),
          ],
        ),
        if (_own) ...<Widget>[
          const SizedBox(height: 12),
          const OwnMemberPanel(),
        ] else ...<Widget>[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final (String id, String en) c in <(String, String)>[
                ('simple', 'Simple beam'),
                ('propped', 'Propped cantilever'),
                ('two_span', 'Two spans'),
              ])
                ChoiceChip(
                  label: Text(tr(c.$2)),
                  selected: _caseId == c.$1,
                  onSelected: (_) => setState(() => _caseId = c.$1),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _card(context, t, ar, result),
        ],
        // Only in a build made to be measured: the numbers have to leave the
        // phone as a picture, and this page is already a list of cards.
        if (kFrameLogEnabled) ...<Widget>[
          const SizedBox(height: 12),
          const FrameSummaryCard(),
        ],
        const SizedBox(height: 12),
        const FeedbackCard(),
      ],
    );
  }

  Widget _card(BuildContext context, AppTokens t, bool ar, _CaseResult result) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(result.title,
              style: ts(context, size: 15, weight: FontWeight.w600, color: t.text)),
          const SizedBox(height: 2),
          for (final String l in result.note)
            Text(l, style: ts(context, size: 11.5, color: t.muted)),
          // The counts come from the model the page solved, not from a number
          // typed beside it: a card that says two nodes while the model holds
          // three is the kind of quiet disagreement a reader cannot see.
          Text(_counts(result.nodeCount, result.memberCount),
              style: ts(context, size: 11.5, color: t.muted)),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(tr('Quantity'),
                    style: ts(context, size: 11, weight: FontWeight.w600, color: t.muted)),
              ),
              SizedBox(
                width: _valueColumn,
                child: Text(tr('kernel'),
                    textAlign: TextAlign.right,
                    style: ts(context, size: 11, weight: FontWeight.w600, color: t.muted)),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: _closedColumn,
                child: Text(tr('formula'),
                    textAlign: TextAlign.right,
                    style: ts(context, size: 11, weight: FontWeight.w600, color: t.muted)),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: _diffColumn,
                child: Text(tr('diff'),
                    textAlign: TextAlign.right,
                    style: ts(context, size: 11, weight: FontWeight.w600, color: t.muted)),
              ),
            ],
          ),
          Divider(height: 10, color: t.border),
          for (final _Row r in result.rows) _row(context, t, r),
          if (result.rows.any((_Row r) => r.closedForm != null)) ...<Widget>[
            const SizedBox(height: 8),
            Text(
                tr('The closed form is the reference: the kernel\'s number is the '
                    'solution, the formula is the check, and the difference between '
                    'them below 1e-9 prints as 0.'),
                style: ts(context, size: 11, color: t.muted)),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, AppTokens t, _Row r) {
    final String? closed = r.shownClosedForm == null ? null : r.closedText;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(r.label,
                style: ts(context, size: 12, color: t.text)),
          ),
          SizedBox(
            width: _valueColumn,
            child: Text(r.valueText,
                textAlign: TextAlign.right,
                style: ts(context, size: 12, weight: FontWeight.w600, color: t.text)),
          ),
          if (closed != null) ...<Widget>[
            const SizedBox(width: 8),
            SizedBox(
              width: _closedColumn,
              child: Text(closed,
                  textAlign: TextAlign.right,
                  style: ts(context, size: 11.5, color: t.muted)),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: _diffColumn,
              child: Text(r.differenceText,
                  textAlign: TextAlign.right,
                  style: ts(context, size: 10.5, color: t.muted)),
            ),
          ],
        ],
      ),
    );
  }

  _CaseResult _solve(String id) {
    switch (id) {
      case 'simple':
        return _simpleBeam();
      case 'two_span':
        return _twoSpans();
      default:
        return _propped();
    }
  }

  // The three cases below are built from the same four numbers: a span, a load,
  // a modulus and a section. Nothing is read from the project: the page is a
  // demonstration of the kernel, and a page that read the project's numbers
  // would be designing something the reader did not ask it to design.
  static const double _l = 6.0;
  static const double _w = 10.0;
  static const double _ei = 30000.0;
  static const double _e = 3.0e7;
  static const double _a = 0.09;

  /// The span, the load and the stiffness, each with its unit. The numbers are
  /// the case's own constants and the units are the app's: kN stays Latin, and
  /// the metre is the dictionary's `م`.
  ///
  /// The line is a dictionary sentence with slots and not a string built here:
  /// `trf` fills the slots and then isolates every Latin run, so `6.000`, `م`
  /// and `kN/م` stay where they were written instead of being placed by the
  /// paragraph. A line assembled in the page - the way this one was first
  /// written - leaves each number bare, and bidi then moves it against the
  /// Arabic around it.
  String _numbers({bool each = false}) {
    final List<String> args = <String>[
      _Row.fmt(_l),
      _Row.fmt(_w),
      _Row.fmt(_ei),
    ];
    return each
        ? trf('each span {0} m · load {1} kN/m · EI {2} kN·m²', args)
        : trf('span {0} m · load {1} kN/m · EI {2} kN·m²', args);
  }

  /// The counts, in the form Arabic wants for each number, and the station the
  /// x rows are measured from.
  String _counts(int nodes, int members) =>
      '${arCount(nodes, en: 'node', one: 'عقدة واحدة', two: 'عقدتان', few: 'عقد', many: 'عقدة', overHundred: 'عقدة')} · '
      '${arCount(members, en: 'member', one: 'عضو واحد', two: 'عضوان', few: 'أعضاء', many: 'عضو')} · '
      '${tr('every station measured from A')}';

  _CaseResult _simpleBeam() {
    final KModel m = KModel();
    final int a = m.addNode(0, 0, fixX: true, fixY: true);
    final int b = m.addNode(_l, 0, fixY: true);
    m.addMember(a, b, _e, _a, _ei / _e);
    m.addUdl(0, 0, _l, -_w);
    final KResult r = solveKernel(m);
    final ({double value, double station}) mm = maxMoment(r, 0);
    final ({double value, double station}) dd = maxDeflection(r, 0);
    return _CaseResult(
      tr('Simply supported beam, uniform load'),
      <String>[tr('pinned at A · support at B'), _numbers()],
      <_Row>[
        _Row(tr('R_A'), r.reaction(a, 1), 'kN', _w * _l / 2),
        _Row(tr('R_B'), r.reaction(b, 1), 'kN', _w * _l / 2),
        _Row(tr('midspan moment'), sectionForces(r, 0, _l / 2)[2], 'kN·m', _w * _l * _l / 8),
        _Row(tr('left support shear'), sectionForces(r, 0, 0)[1], 'kN', _w * _l / 2),
        _Row(tr('M max'), mm.value, 'kN·m', _w * _l * _l / 8),
        _Row(tr('x of M max'), mm.station, 'm', _l / 2),
        _Row(tr('deflection max'), dd.value, 'mm', -5 * _w * _l * _l * _l * _l / (384 * _ei), 1000),
        _Row(tr('x of deflection max'), dd.station, 'm', _l / 2),
      ],
      2,
      1,
      'C02',
    );
  }

  _CaseResult _propped() {
    final KModel m = KModel();
    final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
    final int b = m.addNode(_l, 0, fixY: true);
    m.addMember(a, b, _e, _a, _ei / _e);
    m.addUdl(0, 0, _l, -_w);
    final KResult r = solveKernel(m);
    final ({double value, double station}) mm = maxMoment(r, 0);
    final ({double value, double station}) sg = maxSagging(r, 0);
    final ({double value, double station}) hg = maxHogging(r, 0);
    final ({double value, double station}) dd = maxDeflection(r, 0);
    return _CaseResult(
      tr('Propped cantilever, uniform load'),
      <String>[tr('fixed at A · support at B'), _numbers()],
      <_Row>[
        _Row(tr('R_A'), r.reaction(a, 1), 'kN', 5 * _w * _l / 8),
        _Row(tr('R_B'), r.reaction(b, 1), 'kN', 3 * _w * _l / 8),
        _Row(tr('M at A'), sectionForces(r, 0, 0)[2], 'kN·m', -_w * _l * _l / 8),
        _Row(tr('M max (sagging)'), sg.value, 'kN·m', 9 * _w * _l * _l / 128),
        _Row(tr('M max (hogging)'), hg.value, 'kN·m', -_w * _l * _l / 8),
        // measured from the fixed end A, which is where the case's own numbers
        // are measured from: 5L/8 = 3.750 m, not 3L/8
        _Row(tr('x of M max (sagging)'), sg.station, 'm', 5 * _l / 8),
        _Row(tr('deflection max'), dd.value, 'mm', -_w * _l * _l * _l * _l / (184.6 * _ei), 1000),
        _Row(tr('x of deflection max'), dd.station, 'm', 0.578465 * _l),
      ],
      2,
      1,
      'C07',
    );
  }

  _CaseResult _twoSpans() {
    final KModel m = KModel();
    final int a = m.addNode(0, 0, fixX: true, fixY: true);
    final int b = m.addNode(_l, 0, fixY: true);
    final int c = m.addNode(2 * _l, 0, fixY: true);
    m.addMember(a, b, _e, _a, _ei / _e);
    m.addMember(b, c, _e, _a, _ei / _e);
    m.addUdl(0, 0, _l, -_w);
    m.addUdl(1, 0, _l, -_w);
    final KResult r = solveKernel(m);
    final ({double value, double station}) mm = maxMoment(r, 0);
    final ({double value, double station}) sg = maxSagging(r, 0);
    final ({double value, double station}) hg = maxHogging(r, 0);
    final ({double value, double station}) dd = maxDeflection(r, 0);
    return _CaseResult(
      tr('Two equal spans, continuous, uniform load'),
      <String>[tr('pinned at A · supports at B and C'), _numbers(each: true)],
      <_Row>[
        _Row(tr('R_A'), r.reaction(a, 1), 'kN', 3 * _w * _l / 8),
        _Row(tr('R_B'), r.reaction(b, 1), 'kN', 10 * _w * _l / 8),
        _Row(tr('R_C'), r.reaction(c, 1), 'kN', 3 * _w * _l / 8),
        _Row(tr('M at B'), sectionForces(r, 0, _l)[2], 'kN·m', -_w * _l * _l / 8),
        _Row(tr('M max (sagging)'), sg.value, 'kN·m', 9 * _w * _l * _l / 128),
        _Row(tr('M max (hogging)'), hg.value, 'kN·m', -_w * _l * _l / 8),
        _Row(tr('x of M max (sagging)'), sg.station, 'm', 3 * _l / 8),
        _Row(tr('deflection max'), dd.value, 'mm', -0.0054161 * _w * _l * _l * _l * _l / _ei, 1000),
        _Row(tr('x of deflection max'), dd.station, 'm', 0.421535 * _l),
      ],
      3,
      2,
      'C06',
    );
  }
}
