import 'package:flutter/material.dart';

import '../../engine/design/frame/frame_joint_checks.dart';
import '../../engine/design/frame/frame_solver.dart';
import '../../engine/design/frame/portal_frame_engine.dart';
import '../../engine/design/frame/frame_joints_result.dart';
import '../../engine/design/seismic/seismic_engine.dart' show DuctilityLevel;
import '../../engine/input/project/project.dart';
import '../../engine/input/project/seismic_project.dart'
    show kSeismicModule, kSeismicInputKey, ductilityOf, seismicInputWithDuctility;
import '../../l10n/l10n.dart';
import '../../painters/frame_section_painter.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/check_row.dart';
import '../../widgets/section_card.dart';
import '../../engine/input/tools/number_input.dart';

/// One bay, one storey, one joint poured in one piece.
///
/// The app designs a beam and a column side by side, and neither page says what
/// happens where they meet. This one does: the frame is solved by the same
/// direct-stiffness solver the building's line frames use, the two members are
/// designed by the app's own beam and column engines, and the joint is clause
/// 6-6 read off printed pages 6-64 to 6-68.
///
/// The page prints every row of 6-8-2-3-2 with its own two numbers, in the
/// state the clause puts it in. It is not a verdict with a list under it: a row
/// the clause did not ask and a row whose input is missing are both printed,
/// because a reader who cannot see the row cannot see that it was not answered.
class PortalFrameScreen extends StatefulWidget {
  const PortalFrameScreen({super.key, this.initial});

  /// Given in a test, so a render is a stated frame.
  final PortalFrameInput? initial;

  @override
  State<PortalFrameScreen> createState() => _PortalFrameScreenState();
}

class _PortalFrameScreenState extends State<PortalFrameScreen> {
  late PortalFrameInput _input;

  final Map<String, TextEditingController> _fields =
      <String, TextEditingController>{};

  TextEditingController _c(String key, String start) => _fields.putIfAbsent(
    key,
    () => TextEditingController(text: start),
  );

  @override
  void initState() {
    super.initState();
    _input = widget.initial ?? _defaults();
    _fill();
  }

  /// The project module the frame's numbers live in.
  ///
  /// They are the frame's and not the building's, which is why they are their
  /// own module and not read from the model. That is not a reason to lose them:
  /// held in the controllers alone they were gone the moment he left the page,
  /// and the frame he had entered opened again on the app's suggestions.
  static const String _module = 'portalFrame';

  /// The project the fields were filled from, not a bool that closed on the
  /// first frame. The gate used to shut before the project was even looked at,
  /// so a page opened before a project existed never read one: it kept the
  /// app's own frame numbers for the rest of its life, and a frame entered in
  /// the project opened again on the suggestions. Same shape as
  /// `footings_screen`: the identity is the gate, and null does not close it.
  Project? _loadedFromProject;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Project? p = context.app.project;
    if (p == null || identical(_loadedFromProject, p)) return;
    _loadedFromProject = p;
    for (final String k in _fields.keys) {
      final double? v = p.maybeNumber(_module, k);
      if (v != null) _fields[k]!.text = _num(v);
    }
  }

  /// One field, written into the open project through the app's one store. An
  /// emptied field is cleared, not read as zero.
  void _persist(String key, String raw) {
    final double? v = parseFieldNumber(raw.trim().replaceAll(',', '.'));
    context.app.writeValue(_module, key, v);
  }

  /// The stiffness set the analysis uses: 1 for the clause's cracked set, 2 for
  /// the uncracked one. Absent is the cracked set - not a default, the clause's
  /// own requirement, since a building being designed is cracked under service
  /// load. The chip is the only writer of `frame/stiffness`.
  int get _stiffness =>
      context.app.project?.maybeNumber('frame', 'stiffness')?.round() ?? 1;

  Future<void> _setStiffness(int v) async {
    await context.app.writeValue('frame', 'stiffness', v.toDouble());
    if (mounted) setState(() {});
  }

  /// The numbers the page opens on. Every one of them is an input on this page:
  /// the frame is not the building, so nothing here is read from the project.
  PortalFrameInput _defaults() => const PortalFrameInput(
    fcu: 30,
    fy: 420,
  );

  void _fill() {
    final PortalFrameInput i = _input;
    _c('span', _num(i.spanM));
    _c('height', _num(i.heightM));
    _c('beamB', _num(i.beamWidthMm));
    _c('beamH', _num(i.beamDepthMm));
    _c('colB', _num(i.columnWidthMm));
    _c('colC2', _num(i.columnDepthMm));
    _c('fcu', _num(i.fcu));
    _c('fy', _num(i.fy));
    _c('cover', _num(i.coverMm));
    _c('dead', _num(i.deadKNm));
    _c('live', _num(i.liveKNm));
    _c('faceBars', '${i.columnFaceBars}');
    _c('sideBars', '${i.columnSideBars}');
    _c('columnBar', _num(i.columnBarMm));
    _c('topBar', _num(i.topBarMm));
    _c('bottomBar', _num(i.bottomBarMm));
    _c('stirrup', _num(i.stirrupMm));
    _c('stirrupSpacing', i.columnStirrupSpacingMm == null
        ? ''
        : _num(i.columnStirrupSpacingMm!));
    // A question the clause asks and the model has no answer to: asked, never
    // assumed zero, because a zero offset passes the check.
    _c('axisOffset', i.beamAxisOffsetMm == null ? '' : _num(i.beamAxisOffsetMm!));
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  @override
  void dispose() {
    for (final TextEditingController c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _n(String key) => parseNumber(_fields[key]?.text);

  PortalFrameInput get _read {
    final PortalFrameInput i = _input;
    return PortalFrameInput(
      spanM: _n('span') ?? i.spanM,
      heightM: _n('height') ?? i.heightM,
      beamWidthMm: _n('beamB') ?? i.beamWidthMm,
      beamDepthMm: _n('beamH') ?? i.beamDepthMm,
      columnWidthMm: _n('colB') ?? i.columnWidthMm,
      columnDepthMm: _n('colC2') ?? i.columnDepthMm,
      fcu: _n('fcu') ?? i.fcu,
      fy: _n('fy') ?? i.fy,
      coverMm: _n('cover') ?? i.coverMm,
      deadKNm: _n('dead') ?? i.deadKNm,
      liveKNm: _n('live') ?? i.liveKNm,
      base: i.base,
      jointType: i.jointType,
      confinement: i.confinement,
      columnContinuous: i.columnContinuous,
      columnFaceBars: int.tryParse(_fields['faceBars']?.text.trim() ?? '') ??
          i.columnFaceBars,
      columnSideBars: int.tryParse(_fields['sideBars']?.text.trim() ?? '') ??
          i.columnSideBars,
      columnBarMm: _n('columnBar') ?? i.columnBarMm,
      topBarMm: _n('topBar') ?? i.topBarMm,
      bottomBarMm: _n('bottomBar') ?? i.bottomBarMm,
      stirrupMm: _n('stirrup') ?? i.stirrupMm,
      ductility: ductilityOf(context.app.project),
      columnStirrupSpacingMm: _n('stirrupSpacing'),
      beamAxisOffsetMm: _n('axisOffset'),
    );
  }

  void _set(PortalFrameInput next) => setState(() => _input = next);

  /// Writes the declared grade into the seismic input, where it lives.
  ///
  /// The chip used to change a copy held in this page's state: the grade the
  /// engineer declared was gone the moment he left the page, and the seismic
  /// page's own answer was never read here. The frame is a reader of the
  /// seismic input, not a second owner of it - and a reader that keeps a copy
  /// is how the copy outlives the truth.
  Future<void> _setDuctility(DuctilityLevel? g) async {
    final Project? p = context.app.project;
    if (p == null) return;
    await context.app.writeValue(
      kSeismicModule,
      kSeismicInputKey,
      seismicInputWithDuctility(p, g),
    );
    if (mounted) setState(() {});
  }

  /// The revision this page last wrote a joint result for.
  ///
  /// Writing a result bumps the project's revision, so an unguarded write in
  /// `build` would write again on the next build, and again: one stamp is
  /// remembered here and the write happens once per revision.
  String? _storedFor;

  void _rememberJoints(BuildContext context, List<FrameJointCheck> rows) {
    final Project? project = context.app.project;
    if (project == null) return;
    if (FrameJointsResult.read(project) != null) return;
    final String revision = project.modified.toIso8601String();
    if (_storedFor == revision) return;
    _storedFor = revision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FrameJointsResult.of(rows).saveTo(project);
      context.app.saveProject(project);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool arabic = isArabic;
    final PortalFrameInput input = _read;
    final PortalFrameDesign d = designPortalFrame(input);
    // The verdict is the declared grade's, and the rows are every clause's:
    // the page prints all nine the three clauses build, and the clause that
    // governs is the one the verdict reads.
    final List<FrameJointCheck> rows = allJointChecks(input);
    // The rows the board reads. Stored once per project revision, after the
    // frame: the page is where a frame is designed, and a board that designed
    // one every time it opened is the defect this evening was spent removing.
    _rememberJoints(context, rows);
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _card(
            context,
            title: tr('FRAME'),
            subtitle: tr('ONE BAY / ONE STOREY / MONOLITHIC JOINT'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _verdict(context, d, rows, arabic),
                const SizedBox(height: 12),
                _pair(context, tr('Bay L'), _f('span', tr('Span length'))),
                _pair(context, tr('Height h'), _f('height', tr('Frame height'))),
                _pair(context, tr('Beam b'), _f('beamB', tr('Beam width'))),
                _pair(context, tr('Beam h'), _f('beamH', tr('Beam depth'))),
                _pair(context, tr('Column b'), _f('colB', tr('Column width'))),
                _pair(context, tr('Column c2'), _f('colC2', tr('Column depth'))),
                _pair(context, tr('f_cu'), _f('fcu', tr('Concrete grade f_cu'))),
                _pair(context, tr('f_y'), _f('fy', tr('Steel grade f_y'))),
                _pair(context, tr('Cover'), _f('cover', tr('Cover'))),
                _pair(context, tr('Dead'), _f('dead', tr('Dead load'))),
                _pair(context, tr('Live'), _f('live', tr('Live load'))),
                _pair(context, tr('Bars per face'), _f('faceBars', tr('Bars per face'))),
                _pair(context, tr('Bars per side'), _f('sideBars', tr('Bars per side'))),
                _pair(context, tr('Column bar'), _f('columnBar', tr('Column bar'))),
                _pair(context, tr('Beam top bar'), _f('topBar', tr('Beam top bar'))),
                _pair(context, tr('Beam bottom bar'), _f('bottomBar', tr('Beam bottom bar'))),
                _pair(context, tr('Stirrup'), _f('stirrup', tr('Stirrup'))),
                // The row already names the field, and the field is 120 wide:
                // the same sentence again inside the box was cut to
                // "محور الكمرة لمركز ..." - a label the reader cannot finish is
                // not a label. The box carries the unit, the row carries the
                // name, and neither repeats the other.
                _pair(
                  context,
                  tr('Column stirrup spacing'),
                  _f('stirrupSpacing', 'mm'),
                ),
                _pair(
                  context,
                  tr('Beam axis to the column centre'),
                  _f('axisOffset', 'mm'),
                ),
                const SizedBox(height: 8),
                _chips<PortalBase>(
                  context,
                  tr('Base'),
                  PortalBase.values,
                  input.base,
                  (PortalBase b) => b == PortalBase.fixed
                      ? tr('Fixed')
                      : tr('Pinned'),
                  (PortalBase b) => _set(input.copyWith(base: b)),
                ),
                _chips<PortalJointType>(
                  context,
                  tr('Type'),
                  PortalJointType.values,
                  input.jointType,
                  (PortalJointType t) => '${tr('Type')} (${t.number})',
                  (PortalJointType t) => _set(input.copyWith(jointType: t)),
                ),
                _chips<PortalConfinement>(
                  context,
                  tr('Confined faces'),
                  PortalConfinement.values,
                  input.confinement,
                  (PortalConfinement c) => switch (c) {
                    PortalConfinement.fourFaces => tr('Four'),
                    PortalConfinement.threeFaces => tr('Three'),
                    PortalConfinement.other => tr('Other'),
                  },
                  (PortalConfinement c) => _set(input.copyWith(confinement: c)),
                ),
                _chips<bool>(
                  context,
                  tr('Column runs on'),
                  const <bool>[true, false],
                  input.columnContinuous,
                  (bool v) => v ? tr('yes') : tr('no'),
                  (bool v) => _set(input.copyWith(columnContinuous: v)),
                ),
                // The grade is a question the clause asks of the frame, and
                // "not stated" is one of its answers: 6-8-2-3-2 is the adequate
                // grade's clause, and a frame nobody declared is not that
                // frame. Not asked is not a pass.
                _chips<DuctilityLevel?>(
                  context,
                  tr('Ductility, 6-8-2-1'),
                  const <DuctilityLevel?>[
                    DuctilityLevel.adequate,
                    DuctilityLevel.limited,
                    null,
                  ],
                  input.ductility,
                  (DuctilityLevel? g) => switch (g) {
                    DuctilityLevel.adequate => tr('Adequate'),
                    DuctilityLevel.limited => tr('Limited'),
                    _ => tr('Not stated'),
                  },
                  (DuctilityLevel? g) => _setDuctility(g),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            context,
            title: tr('The analysis'),
            subtitle: tr('THE FRAME, SOLVED'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _row(context, tr('Beam hogging, at the face'),
                    '${_k(d.analysis.beamEndMomentAtFaceKNm)} kN·m'),
                _row(context, tr('Beam sagging, midspan'),
                    '${_k(d.analysis.beamMidspanMomentKNm)} kN·m'),
                _row(context, tr('Column moment, top'),
                    '${_k(d.analysis.columnTopMomentKNm)} kN·m'),
                _row(context, tr('Column moment, base'),
                    '${_k(d.analysis.columnBaseMomentKNm)} kN·m'),
                _row(context, tr('Column shear, Q_uCol'),
                    '${_k(d.analysis.columnShearKN)} kN'),
                _row(context, tr('Column axial'),
                    '${_k(d.analysis.columnAxialKN)} kN'),
                // The frame is solved under gravity alone: the beam carries
                // dead plus live and no lateral case is applied anywhere in
                // this module. On a symmetric frame under a symmetric load the
                // sway is zero because nothing pushes it, not because the
                // frame was measured and found stiff. A row printing "0.0 mm"
                // is a measurement that was never taken, and a check that
                // cannot fail is worse than no check.
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    tr('The frame is solved under gravity alone: no lateral '
                        'load is applied, so the sway and the widening of the '
                        'bay are not measured. A zero here would be the absence '
                        'of a measurement printed as one.'),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('Cracked stiffness'),
            // No clause number here. The number this line used to carry,
            // 6-4-3-1, is read on p.6-42 as the minimum load eccentricity -
            // 0.05 of the column's dimension or 20 mm - and has nothing to do
            // with cracking. A wrong address is worse than none: it closes the
            // search, where a blank leaves it open.
            subtitle: tr('the analysis takes cracking into account, '
                'and a building being designed is cracked under service load'),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                ChoiceChip(
                  label: Text(tr('Cracked')),
                  selected: _stiffness != 2,
                  onSelected: (_) => _setStiffness(1),
                ),
                ChoiceChip(
                  label: Text(tr('Uncracked')),
                  selected: _stiffness == 2,
                  onSelected: (_) => _setStiffness(2),
                ),
              ],
            ),
          ),
          SectionCard(
            // The frame the numbers above came from, drawn by the painter the
            // frame's own sheet uses: the same Frame, the same sections, the
            // same envelope, so the picture and the rows cannot disagree. It
            // moves with every field on this page, because the frame is solved
            // again from them on every build.
            title: tr('DRAWING'),
            subtitle: tr('The frame as a section: each member with its own b×h, '
                'the joints cast, and the extreme moment written on the member '
                'that carries it'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  height: 300,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: FrameSectionPainter(
                      t: context.tokens,
                      frame: d.analysis.frame,
                      sections: <(double, double)>[
                        for (int i = 0;
                            i < d.analysis.frame.members.length;
                            i++)
                          _sectionOf(d.analysis.frame, i, input),
                      ],
                      labelStyle: ts(context, size: 9.5),
                      envelope: d.analysis.envelope,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr('Members: b×h in mm. Dimensions: m. End moments: kN·m. '
                      'Supports: fixed or pinned as chosen above.'),
                  style: ts(context,
                      size: 10.5, color: context.tokens.faint),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            context,
            title: tr('The joint'),
            subtitle: tr('CODE, p.6-66'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _row(context, tr('Q_ujh'), '${_k(d.joint.qUjhKN)} kN'),
                _row(context, tr('Q_ujmax'), '${_k(d.joint.qUjmaxKN)} kN'),
                _row(context, tr('b_j'), '${_k(d.joint.bjMm)} mm'),
                _row(context, tr('A_j = b_j c2'), '${_k(d.joint.ajMm2)} mm²'),
                // The clause that introduces k_j is on p.6-66, and the table
                // that prints its values is on p.6-67: read on the page, the
                // footer of PDF 257 is 6-66 and of PDF 258 is 6-67, and جدول
                // (6-15) is the first thing on 6-67. A row that named neither
                // page left a reader to assume the number above it was the
                // clause's own.
                _row(context, tr('k_j, table 6-15 on p.6-67'),
                    d.joint.kj.toStringAsFixed(3)),
                _row(
                  context,
                  tr('Confinement, 0.75 of the joint face'),
                  d.joint.confinementRatio.toStringAsFixed(2),
                ),
                const SizedBox(height: 6),
                Text(
                  d.joint.passes
                      ? tr('Met')
                      : tr('Eq [6-58] fails: the clause\'s answer is to enlarge '
                          'the joint, not to add steel.'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            context,
            title: tr('THE HOOPS IN THE JOINT'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _row(context, tr('Hoop diameter'), '${_k(d.hoops.diaMm)} mm'),
                _row(context, tr('Hoop spacing'), '${_k(d.hoops.spacingMm)} mm'),
                _row(context, tr('Legs per hoop'), '${d.hoops.legs}'),
                _row(context, tr('Hoops across the joint'), '${d.hoops.count}'),
                _row(context, tr('Joint depth tied'), '${_k(d.hoops.depthMm)} mm'),
                const SizedBox(height: 6),
                Text(tr(d.hoops.spacingSource),
                    style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            context,
            title: tr('Anchorage'),
            subtitle: tr('CODE, p.4-50 and 6-8-2-3-2 on p.6-87'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The clause first, because it is the one that governs: the
                // column's dimension along the beam against 20 phi of the bar
                // running through the joint.
                _row(
                    context,
                    tr('Column along the beam, 20 phi of the bar'),
                    '${_k(d.input.columnDepthMm)} / '
                        '${_k(d.continuity.columnForBarNeededMm)} mm '
                        '${d.continuity.columnMeetsBarRule ? tr('Met') : tr('Short')}'),
                const SizedBox(height: 6),
                // Then the app's own demand, and it says so. The verdict does
                // not read it: no clause on the 2025 print asks for the beam's
                // full development length through the column.
                Text(
                  tr('The rows below are the app\'s own demand, not a clause: '
                      'no clause asks for the full L_d through the joint.'),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                _row(context, tr('Beam bar L_d, eta 1.30'),
                    '${_k(d.continuity.beamTopLdMm)} mm'),
                _row(context, tr('After A_s req / A_s prov'),
                    '${_k(d.continuity.beamTopLdReducedMm)} mm'),
                _row(context, tr('With a 90 degree hook'),
                    '${_k(d.continuity.beamTopLdHookedMm)} mm'),
                _row(context, tr('Offered through the joint'),
                    '${_k(d.continuity.beamTopAvailableMm)} mm'),
                _row(context, tr('Column bar L_d'),
                    '${_k(d.continuity.columnBarLdMm)} mm'),
                _row(context, tr('Cover, 2 phi minimum'),
                    d.continuity.coverOk ? tr('Met') : tr('Short')),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            // Every row the engine builds for this frame, not the failures:
            // the count in the corner is the list's own length, and a row that
            // is not asked still takes a line.
            //
            // The heading is the clauses of the rows under it, not one of
            // them. A limited-ductility frame puts rows of 6-8-2-1 here, and a
            // heading that named 6-8-2-3-2 alone claimed a clause those rows
            // never read - the same defect this screen's citations are being
            // cleared of, one heading up. The words that say what the clauses
            // are about sit under it: three clause numbers and a sentence do
            // not fit one line of a 360 mm page, and a heading that overflows
            // is not read at all.
            title: tr('THE COLUMN AT THE JOINT'),
            subtitle: frameChecksCardTitle(rows),
            trailing: Text('${rows.length}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final FrameJointCheck c in rows)
                  CheckRow(
                    name: '${c.clause} · ${c.page} · (${c.item})',
                    value: c.valueLine,
                    verdict: _stateWord(c.state),
                    verdictColor:
                        c.state == FrameJointCheckState.failed
                            ? Theme.of(context).colorScheme.error
                            : null,
                    note: '${c.textIn(arabic: arabic)} — '
                        '${c.noteIn(arabic: arabic)}',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _stateWord(FrameJointCheckState s) => switch (s) {
    FrameJointCheckState.passed => tr('pass'),
    FrameJointCheckState.failed => tr('fail'),
    FrameJointCheckState.advisory => tr('preferred'),
    FrameJointCheckState.notAsked => tr('not asked'),
    FrameJointCheckState.notComputed => tr('not computed'),
  };

  Widget _card(
    BuildContext context, {
    required String title,
    String? subtitle,
    required Widget child,
  }) => SectionCard(title: title, subtitle: subtitle, child: child);

  Widget _verdict(
    BuildContext context,
    PortalFrameDesign d,
    List<FrameJointCheck> rows,
    bool arabic,
  ) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final Color tone = switch (d.verdict) {
      'FAIL' => cs.error,
      'REVIEW' => cs.tertiary,
      _ => cs.primary,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          tr(d.verdict),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(color: tone),
        ),
        const SizedBox(height: 4),
        // The engine's reason is written in English, because an engine file
        // carries no Arabic sentence. On the Arabic page the sentence under the
        // verdict is the first failing row's own note, which is Arabic and
        // names the numbers; the English page gets the engine's line.
        if (arabic)
          ...<Widget>[
            for (final FrameJointCheck c in rows)
              if (c.state == FrameJointCheckState.failed)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${c.clause} (${c.item}): ${c.noteIn(arabic: true)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
          ]
        else
          Text(d.reason, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  Widget _pair(BuildContext context, String label, Widget field) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: <Widget>[
        Expanded(child: Text(label)),
        SizedBox(width: 120, child: field),
      ],
    ),
  );

  Widget _f(String key, String label) => TextField(
    key: ValueKey<String>('pf-$key'),
    controller: _c(key, ''),
    decoration: InputDecoration(labelText: label),
    onChanged: (String v) {
      setState(() {});
      _persist(key, v);
    },
  );

  Widget _row(BuildContext context, String name, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: <Widget>[
        Expanded(child: Text(ltrLine(name))),
        // A value is not always one word: '500 / 320 mm met' is a number, a
        // number and a verdict, and an unbounded Text put it 41 pixels past the
        // edge of a 360 mm page instead of wrapping it.
        Flexible(
          child: Text('\u2068$value\u2069',
              style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );

  Widget _chips<T>(
    BuildContext context,
    String label,
    List<T> values,
    T current,
    String Function(T) word,
    void Function(T) onPick,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final T v in values)
              ChoiceChip(
                label: Text(word(v)),
                selected: v == current,
                onSelected: (_) => onPick(v),
              ),
          ],
        ),
      ],
    ),
  );

  static String _k(double v) => v.toStringAsFixed(1);

  /// The b and h of one member, in the frame's own member order: a column is
  /// its b x c2, the beam its own b x h. Read from the frame's own geometry,
  /// so a member added to the solve is drawn with a section rather than a
  /// default one.
  static (double, double) _sectionOf(
    Frame frame,
    int i,
    PortalFrameInput input,
  ) {
    final FrameMember m = frame.members[i];
    final FrameNode a = frame.nodes[m.i];
    final FrameNode b = frame.nodes[m.j];
    final bool vertical = (b.y - a.y).abs() > (b.x - a.x).abs();
    return vertical
        ? (input.columnWidthMm / 1000, input.columnDepthMm / 1000)
        : (input.beamWidthMm / 1000, input.beamDepthMm / 1000);
  }
}

/// The heading over a list of clause checks: the clauses the rows actually
/// carry, in the order they first appear, and the section's own words after
/// them.
///
/// A list can hold rows of more than one clause - the joint card holds the two
/// geometry rows of 6-8-2-1 beside the column rows of 6-8-2-3-2 - and a title
/// that named only one of them would be a citation the rows do not support.
/// A clause with no row is not named: the title is read off the rows, so it
/// cannot drift from them.
String frameChecksCardTitle(List<FrameJointCheck> rows) {
  final List<String> clauses = <String>[];
  for (final FrameJointCheck c in rows) {
    if (!clauses.contains(c.clause)) clauses.add(c.clause);
  }
  return clauses.join(' + ');
}
