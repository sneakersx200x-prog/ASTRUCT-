// The joints' numbers, in a table under the drawing.
//
// The drawing writes a joint's moment beside the joint when the sheet has room
// and leaves the numbers off when it does not - a number is never moved away
// from its joint to make room. Either way every number lives here, with the
// member it came from, and the members' own ends below them: nothing the
// drawing had to leave out is lost.
library;

import 'package:flutter/material.dart';

import '../engine/design/frame/frame_envelope.dart';
import '../engine/design/frame/moment_display.dart';
import '../engine/design/frame/frame_solver.dart';
import '../l10n/l10n.dart';
import '../painters/frame_section_painter.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

class FrameJointTable extends StatelessWidget {
  const FrameJointTable({
    super.key,
    required this.frame,
    required this.envelope,
  });

  final Frame frame;
  final FrameEnvelope? envelope;

  static String _m(double v) =>
      (v.abs() < 0.005 ? 0.0 : v).toStringAsFixed(2);

  /// A member's end moment as the drawing shows it: through the one
  /// convention, so a table row and a number beside a joint agree.
  static double displayOf(
    int member,
    Frame frame,
    FrameEnvelope? envelope, {
    required bool atJ,
  }) {
    final FrameMemberEnvelope? e = envelope?.of(member);
    if (e == null) return 0;
    return displayMoment(
      atJ ? e.endMomentJKNm : e.endMomentIKNm,
      atJ: atJ,
    );
  }

  /// The moments the members themselves carry at [node], in their own
  /// convention, and their sum.
  ///
  /// The table's own numbers are the drawing's: at a `j` end the sign is
  /// turned, so one member's two ends read as one moment. That is right for
  /// reading a member and wrong for checking a joint, because those numbers do
  /// not add up. A rigid joint's members do add up - to zero - and printing
  /// their own values and their sum is what lets a reader close the joint
  /// himself instead of taking it on trust.
  static (List<(int, bool, double)>, double) localEndsAt(
    Frame frame,
    FrameEnvelope? envelope,
    int node,
  ) {
    final List<(int, bool, double)> ends = <(int, bool, double)>[];
    var sum = 0.0;
    if (envelope == null) return (ends, sum);
    for (int i = 0; i < frame.members.length; i++) {
      final FrameMember m = frame.members[i];
      final FrameMemberEnvelope? e = envelope.of(i);
      if (e == null) continue;
      if (m.i == node) {
        ends.add((i, false, e.endMomentIKNm));
        sum += e.endMomentIKNm;
      }
      if (m.j == node) {
        ends.add((i, true, e.endMomentJKNm));
        sum += e.endMomentJKNm;
      }
    }
    return (ends, sum);
  }

  /// What the sum row says, and whether it is a complaint.
  ///
  /// A rigid joint closes on its members alone: their ends add up to zero, and
  /// a sum that does not is a joint somebody has to look at. A support does not
  /// close that way - the base of a column carries its moment into the
  /// foundation, and the members alone can never sum to zero there. Flagging
  /// that row taught the reader that the flag fires on a correct frame, and a
  /// flag that fires on a correct frame is a flag nobody reads when it is
  /// right.
  ///
  /// The reaction's moment is not printed beside it: the ends are the
  /// envelope's extremes over every case, and a reaction belongs to one case,
  /// so adding one to the other would be arithmetic on two different states.
  /// The row says `+ R` instead: this plus the reaction is the joint.
  static ({String text, bool flagged}) sumRow(double sum, bool supported) {
    final bool closed = sum.abs() < 0.005;
    final String shown = _m(sum);
    if (closed) return (text: shown, flagged: false);
    if (supported) return (text: '$shown  + R', flagged: false);
    return (text: '$shown  !', flagged: true);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<FrameJointMoment> joints = frameJointMoments(frame, envelope);
    if (joints.isEmpty) return const SizedBox.shrink();

    Widget line(List<Widget> cells) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(children: cells),
    );
    // Every cell is laid out left to right: a number and its unit in an
    // Arabic paragraph reorder, and '3.12 kN·m' reads 'kN·m 3.12'.
    // The columns share the width the card gives them. A fixed pixel width for
    // the joint's coordinates was wide enough at 411 and too narrow at 320,
    // where the moment ran into the coordinates and the row read '4.33 kN·m
    // (0.0, 0.0) m' as one number.
    Widget cell(String text, {int flex = 3, Color? color}) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: Text(
              text,
              textDirection: TextDirection.ltr,
              style: ts(context, size: 10.5, tnum: true, color: color),
            ),
          ),
        );

    // One table, not two: a joint's number and the ends that met there are the
    // same question read twice, and a second table under the first read as a
    // separate report. Each joint's own rows come first, with the number the
    // drawing writes beside it, and the member ends that met at that joint sit
    // in the same line - member, end, and the moment at that end.
    // The members' own values, not the drawing's: the sum under them has to be
    // the sum of the numbers printed above it, or the row invites exactly the
    // arithmetic that does not close. The joint's own number stays the
    // drawing's - it is the one beside the joint on the sheet.
    final List<(FrameJointMoment, List<(int, bool, double)>, double)> groups =
        <(FrameJointMoment, List<(int, bool, double)>, double)>[];
    for (final FrameJointMoment jm in joints) {
      final (List<(int, bool, double)> ends, double sum) =
          localEndsAt(frame, envelope, jm.node);
      groups.add((jm, ends, sum));
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            tr('The joints: one moment each, and the member it came from'),
            style: ts(context, size: 10.5, color: t.muted),
          ),
          Text(
            tr('The joint\'s number is the drawing\'s; the members\' ends are '
                'each member\'s own sign, and the sum under them is over those.'),
            style: ts(context, size: 9.5, color: t.faint),
          ),
          const SizedBox(height: 4),
          line(<Widget>[
            cell(tr('joint'), flex: 4, color: t.faint),
            cell('${tr('moment')} kN·m', color: t.faint),
            cell(tr('member'), flex: 2, color: t.faint),
            cell(tr('end'), flex: 2, color: t.faint),
            cell('${tr('end moment')} kN·m', color: t.faint),
          ]),
          for (final (FrameJointMoment jm, List<(int, bool, double)> ends,
                  double sum) in groups) ...<Widget>[
            line(<Widget>[
              cell('(${frame.nodes[jm.node].x.toStringAsFixed(1)}, '
                  '${frame.nodes[jm.node].y.toStringAsFixed(1)}) m',
                  flex: 4),
              cell(_m(jm.valueKNm)),
              cell(tr(jm.source == FrameLabelSource.beam ? 'beam' : 'column'),
                  flex: 2, color: t.faint),
              cell('', flex: 2),
              cell('', color: t.faint),
            ]),
            for (final (int i, bool atJ, double v) in ends)
              line(<Widget>[
                cell('', flex: 4),
                cell('', color: t.faint),
                cell('${i + 1}', flex: 2, color: t.faint),
                cell(atJ ? 'j' : 'i', flex: 2, color: t.faint),
                cell(_m(v), color: t.faint),
              ]),
            // What the members really carry there, and what they add up to.
            // A rigid joint's members sum to zero; a joint that does not close
            // says so in the reader's own arithmetic, not in a footnote.
            () {
              final bool supported = frame.nodes[jm.node].fixX ||
                  frame.nodes[jm.node].fixY;
              final ({String text, bool flagged}) row =
                  sumRow(sum, supported);
              return line(<Widget>[
                cell(tr('sum'), flex: 4, color: t.faint),
                cell('', color: t.faint),
                cell('${ends.length}', flex: 2, color: t.faint),
                cell('', flex: 2),
                cell(row.text, color: row.flagged ? t.orange : t.faint),
              ]);
            }(),
          ],
        ],
      ),
    );
  }
}
