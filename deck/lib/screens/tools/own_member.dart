// The member the engineer enters, solved by the same kernel the reference cases
// are held to.
//
// The tab used to be a demonstration: three cases, three sets of numbers, and
// no place to put a member of your own. The calculation was finished and the
// input was missing, which is the one half of a feature a reader can see is
// absent the moment he opens the page.
//
// The contract this panel obeys, in the kernel's own terms:
//
//  * one call. A beam is the special case of a model - two nodes, one member,
//    a support at each end - and it goes through `solveKernel` like a frame
//    would. There is no second path for a beam, and a page that had one would
//    be a second engine.
//  * the sign is turned over once. The reader types what he sees: a load
//    downward, a moment counter-clockwise. The negation happens here, at the
//    boundary, in `_model`, and nowhere else - a screen that negates in two
//    places is a screen whose two halves disagree about which is positive.
//  * nothing is invented. The numbers on the page are `KResult`'s own, read at
//    a named station on a named face. A quantity the kernel will not produce is
//    not printed as zero; it is absent.
//  * two states are answered without asking: a model with no load, whose
//    kernel answer is a table of zeros and which is not an answer at all, and a
//    model with no support, which the kernel refuses as R03 and which the page
//    reports with the count rather than the code.
import 'package:flutter/material.dart';

import '../../engine/design/analysis/stiffness_kernel.dart';
import '../../engine/input/tools/number_input.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import 'kernel_number.dart';

/// How an end of the member is held.
enum _Support { pinned, roller, fixed }

/// One printed number: the name the reader audits it by, and the value with its
/// unit.
///
/// The name is the kernel's reading, not a description: `M_A_internal` says the
/// end and the face, `M_left_of_x_3` says the station and the side it was read
/// on. A row called "moment" would be the same word for three different numbers
/// on this page.
/// Two rows are sentences and not symbols.
///
/// The rest of this card prints the names an engineer reads in a text: R_A,
/// M_max_sagging, x_of_M_max. These two say something a symbol cannot - that
/// the station was not typed and the midspan was used, and that the deflection
/// is the downward one - and printing the identifier instead put
/// `x_defaulted_to_midspan` on the screen in both languages.
String _rowName(String id) => switch (id) {
      'x_defaulted_to_midspan' => tr('x, defaulted to midspan'),
      'v_max_downward' => tr('v max, downward'),
      _ => id,
    };

class _Line {
  const _Line(this.name, this.value, this.unit);

  final String name;
  final double value;
  final String unit;

  /// The value as printed. A number the machine leaves behind - a pinned end
  /// carries -7.105e-15 of moment, which is zero - prints as the zero it is:
  /// an exponent in a column of moments reads as a finding, and this is the
  /// same 1e-9 floor the reference card already states.
  String get text =>
      '${kernelNumber(value.abs() < 1e-9 ? 0 : value)} $unit';
}

class _Group {
  const _Group(this.titleKey, this.lines);

  final String titleKey;
  final List<_Line> lines;
}

/// What the page has to say about one set of inputs: the numbers, or the reason
/// there are none.
class _Solve {
  const _Solve.ok(this.groups)
      : refusalKey = null,
        count = null,
        noLoad = false;

  const _Solve.noLoad()
      : groups = const <_Group>[],
        refusalKey = null,
        count = null,
        noLoad = true;

  const _Solve.refused(this.refusalKey, this.count)
      : groups = const <_Group>[],
        noLoad = false;

  final List<_Group> groups;
  final String? refusalKey;

  /// The count `m + r - 2j` for the refusal that asks for it, written out with
  /// the numbers it was made from.
  final String? count;
  final bool noLoad;
}

class OwnMemberPanel extends StatefulWidget {
  const OwnMemberPanel({super.key});

  @override
  State<OwnMemberPanel> createState() => _OwnMemberPanelState();
}

class _OwnMemberPanelState extends State<OwnMemberPanel> {
  // The fields, held in controllers so a half-typed number is not lost between
  // frames. A field left empty is a load that is not on the member, which is
  // how the no-load state is reached without a switch saying "no load".
  late final Map<String, TextEditingController> _c = <String, TextEditingController>{
    'span': TextEditingController(text: '6'),
    'width': TextEditingController(text: '250'),
    'depth': TextEditingController(text: '600'),
    'e': TextEditingController(text: '30000'),
    'q': TextEditingController(text: '10'),
    'p': TextEditingController(),
    'pa': TextEditingController(),
    'm': TextEditingController(),
    'ma': TextEditingController(),
    'x': TextEditingController(),
  };

  _Support _a = _Support.pinned;
  _Support _b = _Support.roller;

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _v(String key) => parseNumber(_c[key]!.text);


  bool _fixedX(_Support s) => s != _Support.roller;
  bool _fixedR(_Support s) => s == _Support.fixed;

  /// The model, from the fields. The one place the sign is turned over: every
  /// load below is entered downward-positive and is passed to the kernel
  /// negative, because the kernel's y is up.
  ///
  /// The section is entered in millimetres, the way a section is drawn, and the
  /// kernel takes metres, so the two conversions happen here beside the sign
  /// and not at the call site of each number.
  ({KModel model, double span, int restraints, bool loaded})? _model() {
    final double? span = _v('span');
    final double? width = _v('width');
    final double? depth = _v('depth');
    final double? e = _v('e');
    if (span == null || span <= 0) return null;
    if (width == null || width <= 0 || depth == null || depth <= 0) return null;
    if (e == null || e <= 0) return null;

    final double b = width / 1000; // mm -> m
    final double h = depth / 1000;
    final double area = b * h;
    final double inertia = b * h * h * h / 12;

    final KModel model = KModel();
    final int a = model.addNode(0, 0,
        fixX: _fixedX(_a), fixY: true, fixR: _fixedR(_a));
    final int bNode = model.addNode(span, 0,
        fixX: _fixedX(_b), fixY: true, fixR: _fixedR(_b));
    model.addMember(a, bNode, e * 1000, area, inertia);

    bool loaded = false;
    final double? q = _v('q');
    if (q != null && q != 0) {
      model.addUdl(0, 0, span, -q);
      loaded = true;
    }
    // A position outside the member is refused rather than clamped: clamping
    // moves the load to the end and prints the answer as if it had been entered
    // there, which is the model quietly becoming a different model.
    final double? paTyped = _v('pa');
    if (paTyped != null && (paTyped < 0 || paTyped > span)) return null;
    final double? maTyped = _v('ma');
    if (maTyped != null && (maTyped < 0 || maTyped > span)) return null;
    final double? p = _v('p');
    if (p != null && p != 0) {
      model.addPoint(0, paTyped ?? span / 2, -p);
      loaded = true;
    }
    final double? m = _v('m');
    if (m != null && m != 0) {
      // A moment is entered counter-clockwise positive, which is the kernel's
      // own convention, so it is passed as it stands.
      model.addCouple(0, maTyped ?? span / 2, m);
      loaded = true;
    }

    final int restraints =
        (_fixedX(_a) ? 1 : 0) + 1 + (_fixedR(_a) ? 1 : 0) +
        (_fixedX(_b) ? 1 : 0) + 1 + (_fixedR(_b) ? 1 : 0);
    return (model: model, span: span, restraints: restraints, loaded: loaded);
  }

  /// The sentence for a refusal, by its code.
  ///
  /// The code stays out of the reader's way: R03 is the kernel's name for a
  /// mechanism, and a page that printed it would be answering in the code's
  /// language instead of the engineer's.
  String _refusal(String code) => switch (code) {
        'R02' => 'A member of zero length',
        'R03' => 'Not enough support: the model is a mechanism',
        'R05' => 'A moment at a pinned node',
        'R06' => 'A load outside the member',
        'R07' => 'Two supports at one point',
        'R10' => 'A negative stiffness or area',
        _ => 'The kernel refused the model',
      };

  _Solve _solve() {
    final ({KModel model, double span, int restraints, bool loaded})? built = _model();
    if (built == null) {
      return const _Solve.refused(
          'the span, the section and every load position have to sit inside the member before it exists', null);
    }
    final KModel model = built.model;
    final double span = built.span;

    // A beam with no load is still a beam: its reactions, its moments and its
    // deflection are zero, and that is an answer. It is checked before the
    // solve because a model that is also a mechanism would otherwise be
    // reported as one - and "the geometry does not hold together" is a
    // different sentence from "nothing is on it", about a model that has no
    // load to hold together.
    if (!built.loaded) return const _Solve.noLoad();

    final KResult result;
    try {
      result = solveKernel(model);
    } on StiffnessReject catch (r) {
      // The plane frame's own count, with the numbers this model is made of:
      // 3m + r - 3j, three degrees at every node. A two-node beam with a pin
      // and a roller is 3 + 3 - 6 = 0, which is determinate; with a roller at
      // each end it is 3 + 2 - 6 = -1, which is the mechanism the kernel
      // refused. The count says why the matrix was singular, which the code
      // alone does not - and it says it with the arithmetic beside it, so a
      // reader can check the sum on the page.
      final int members = model.members.length;
      final int nodes = model.nodes.length;
      final int count = 3 * members + built.restraints - 3 * nodes;
      return _Solve.refused(
        _refusal(r.code),
        r.code == 'R03'
            ? '3m + r - 3j = ${3 * members} + ${built.restraints} - ${3 * nodes} = $count'
            : null,
      );
    }

    final KMemberState st = result.members.first;
    // A station outside the member has no section to read. Clamping it printed
    // the numbers at the end under the station the engineer typed.
    final double? xTyped = _v('x');
    if (xTyped != null && (xTyped < 0 || xTyped > span)) {
      return _Solve.refused(
          'The station is outside the member: it runs 0 to ${kernelNumber(span)} m', null);
    }
    final double x = xTyped ?? span / 2;
    final KSection left = sectionAt(result, 0, x, side: SectionSide.left);
    final KSection right = sectionAt(result, 0, x, side: SectionSide.right);
    final ({double value, double station}) maxM = maxMoment(result, 0);
    final ({double value, double station}) maxV = maxDeflection(result, 0);
    final KSection a = sectionAt(result, 0, 0, side: SectionSide.left);
    final KSection b = sectionAt(result, 0, st.length, side: SectionSide.right);
    final String sx = kernelNumber(x);

    return _Solve.ok(<_Group>[
      _Group('Reactions', <_Line>[
        if (_fixedX(_a)) _Line('R_A_x', result.reaction(0, 0), 'kN'),
        _Line('R_A_y', result.reaction(0, 1), 'kN'),
        if (_fixedR(_a)) _Line('M_A_reaction', result.reaction(0, 2), 'kN·m'),
        if (_fixedX(_b)) _Line('R_B_x', result.reaction(1, 0), 'kN'),
        _Line('R_B_y', result.reaction(1, 1), 'kN'),
        if (_fixedR(_b)) _Line('M_B_reaction', result.reaction(1, 2), 'kN·m'),
      ]),
      _Group('Internal forces at the member ends', <_Line>[
        _Line('N_A_internal', a.n, 'kN'),
        _Line('V_A_internal', a.v, 'kN'),
        _Line('M_A_internal', a.m, 'kN·m'),
        _Line('N_B_internal', b.n, 'kN'),
        _Line('V_B_internal', b.v, 'kN'),
        _Line('M_B_internal', b.m, 'kN·m'),
      ]),
      _Group('At the station', <_Line>[
        if (xTyped == null) _Line(_rowName('x_defaulted_to_midspan'), span / 2, 'm'),
        _Line('N_left_of_x_$sx', left.n, 'kN'),
        _Line('V_left_of_x_$sx', left.v, 'kN'),
        _Line('M_left_of_x_$sx', left.m, 'kN·m'),
        _Line('N_right_of_x_$sx', right.n, 'kN'),
        _Line('V_right_of_x_$sx', right.v, 'kN'),
        _Line('M_right_of_x_$sx', right.m, 'kN·m'),
        _Line('v_at_x_$sx', deflectionAt(result, 0, x) * 1000, 'mm'),
      ]),
      _Group('The governing values', <_Line>[
        // the face is in the name: a governing moment called "M_max" could be
        // sagging or hogging, and the reader cannot tell which from the number
        _Line(maxM.value >= 0 ? 'M_max_sagging' : 'M_max_hogging', maxM.value, 'kN·m'),
        _Line('x_of_M_max', maxM.station, 'm'),
        _Line(_rowName('v_max_downward'), maxV.value * 1000, 'mm'),
        _Line('x_of_v_max', maxV.station, 'm'),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final _Solve answer = _solve();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _inputs(context, t),
        const SizedBox(height: 12),
        _answer(context, t, answer),
      ],
    );
  }

  Widget _inputs(BuildContext context, AppTokens t) {
    return SectionCard(
      title: tr('The member you enter'),
      subtitle: tr('the span, the section and the two supports; every number '
          'under it is the kernel\'s answer, not a drawing of it'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _field('span', tr('Span'), 'm'),
          _field('width', tr('Section width'), 'mm'),
          _field('depth', tr('Section depth'), 'mm'),
          _field('e', tr('Modulus of elasticity'), 'MPa'),
          _supportChips(t, 'A', _a, (_Support s) => _a = s),
          _supportChips(t, 'B', _b, (_Support s) => _b = s),
          const SizedBox(height: 8),
          Text(tr('The load on the member'),
              style: ts(context, size: 13, weight: FontWeight.w600, color: t.text)),
          const SizedBox(height: 2),
          Text(tr('leave a field empty and its load is not on the member'),
              style: ts(context, size: 11, color: t.faint)),
          const SizedBox(height: 6),
          _field('q', tr('Uniform load'), 'kN/m'),
          _field('p', tr('Point load'), 'kN'),
          _field('pa', tr('Its position from the left end'), 'm'),
          _field('m', tr('Applied moment, counter-clockwise positive'), 'kN·m'),
          _field('ma', tr('Its position from the left end'), 'm'),
          const SizedBox(height: 4),
          _field('x', tr('The station the section is read at'), 'm'),
          const SizedBox(height: 4),
          Text(
            tr('every load is entered downward-positive; the sign is turned '
                'over once, where the model is built'),
            style: ts(context, size: 10.5, color: t.faint, height: 1.35),
          ),
          const SizedBox(height: 6),
          // Said out loud, and not left for him to find out: ten numbers
          // typed and then lost is the quietest way to lose a reader.
          Text(
            tr('the member you enter is not saved in the project: close the '
                'app and you type it again'),
            style: ts(context, size: 11, color: t.amber, height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _field(String key, String label, String unit) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(label, style: ts(context, size: 12.5, color: context.tokens.muted)),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 104,
            child: TextField(
              key: ValueKey<String>('own-member-$key'),
              controller: _c[key],
              // A number and its unit read left to right whatever the page's
              // direction is. Inside an Arabic row the field laid its own text
              // out right to left and the suffix landed on the wrong side of
              // the number: «m6» for a span of six metres.
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: ts(context, size: 13),
              decoration: InputDecoration(
                isDense: true,
                suffixText: ltrIsolate(unit),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  Widget _supportChips(
      AppTokens t, String end, _Support current, void Function(_Support) pick) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('${tr('Support')} $end',
              style: ts(context, size: 12.5, color: t.muted)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final _Support s in _Support.values)
                ChoiceChip(
                  label: Text(switch (s) {
                    _Support.pinned => tr('Pinned'),
                    _Support.roller => tr('Roller'),
                    _Support.fixed => tr('Fixed'),
                  }),
                  selected: s == current,
                  onSelected: (_) => setState(() => pick(s)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _answer(BuildContext context, AppTokens t, _Solve answer) {
    if (answer.noLoad) {
      return SectionCard(
        title: tr('The answer'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr('No load on the model, so there is nothing to analyse'),
                style: ts(context, size: 13, weight: FontWeight.w600, color: t.text)),
            const SizedBox(height: 4),
            Text(tr('the geometry above stands; the numbers wait for a load'),
                style: ts(context, size: 11.5, color: t.muted, height: 1.35)),
          ],
        ),
      );
    }
    if (answer.refusalKey != null) {
      return SectionCard(
        title: tr('The answer'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr(answer.refusalKey!),
                style: ts(context, size: 13, weight: FontWeight.w600, color: t.amber)),
            if (answer.count != null) ...<Widget>[
              const SizedBox(height: 6),
              // The label and the count on two lines, not on one: at 360 the
              // pair is wider than the card, and a Row there wraps the label
              // into a column of single words beside a number it never reaches.
              Text(tr('the count the kernel refuses on'),
                  style: ts(context, size: 11.5, color: t.muted)),
              const SizedBox(height: 2),
              Text(ltrIsolate(answer.count!),
                  style: ts(context, size: 12.5, weight: FontWeight.w600, color: t.text)),
            ],
          ],
        ),
      );
    }

    return SectionCard(
      title: tr('The answer'),
      subtitle: tr('the kernel\'s numbers, each one named with its end and the '
          'face it was read on'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final _Group g in answer.groups) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: Text(tr(g.titleKey),
                  style: ts(context, size: 12, weight: FontWeight.w600, color: t.text)),
            ),
            for (final _Line l in g.lines) _line(context, t, l),
          ],
          const SizedBox(height: 8),
          Text(
            tr('the internal moment is sagging positive and the reaction '
                'moment is the one the support applies to the member'),
            style: ts(context, size: 10.5, color: t.faint, height: 1.35),
          ),
          const SizedBox(height: 4),
          Text(
            tr('there is no closed form beside these rows: this is the member '
                'you entered, and the check on it is the reference cases'),
            style: ts(context, size: 10.5, color: t.faint, height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, AppTokens t, _Line l) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(ltrIsolate(l.name),
                style: ts(context, size: 12, color: t.muted)),
          ),
          const SizedBox(width: 8),
          Text(ltrIsolate(l.text),
              style: ts(context, size: 12.5, weight: FontWeight.w600, color: t.text)),
        ],
      ),
    );
  }
}
