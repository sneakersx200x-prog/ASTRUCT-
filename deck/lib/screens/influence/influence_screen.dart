// The internal forces (N, Q, M) and the influence lines, for a beam and for a
// truss, on one page.
//
// The engines were written and nothing opened them: `influenceLines` swept a
// unit load across a span, `solveBeam` gave the diagrams, `solveTruss` gave the
// member forces, `trainSweep` moved a train of axles, and the painter and the
// report that draw them were reachable from their own tests only. This page is
// the wire between them: the reader sets the supports, the load's shape and
// where it stands, and the drawing and the numbers are the engines' answer.
//
// Two rules the page obeys, because they are this tree's and not this page's:
//
//  * No engine runs in a builder that can run more than once for one change.
//    The page is rebuilt on every frame of a drag, so the three runs are held
//    against the inputs they were made from: the influence sweep against the
//    geometry, the solve against the load, the truss against its own shape. A
//    value that does not change between two builds is read once and held.
//  * No sentence is built in the engine. `trainSweep` returns the method's key
//    and its slots, and the sentence is assembled here, in the reader's
//    language, at print time.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/design/frame/beam_model.dart';
import '../../engine/design/frame/beam_solver.dart';
import '../../engine/design/frame/influence_line.dart';
import '../../engine/design/frame/load_train.dart';
import '../../engine/design/frame/truss_model.dart';
import '../../engine/design/frame/truss_solver.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/tools/number_input.dart';
import '../../l10n/l10n.dart';
import '../../painters/influence_sheet_painter.dart';
import '../../painters/internal_force_painter.dart';
import '../../report/influence_report.dart';
import '../../report/slab_export_button.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// The internal forces and the influence lines of one member.
class InfluenceScreen extends StatefulWidget {
  const InfluenceScreen({
    super.key,
    this.initialSpan,
    this.initialSection,
    this.initialLoadM,
  });

  /// The span the page opens on, in metres. Given in a test, so a render is a
  /// stated member and not whatever the last default was.
  final double? initialSpan;
  final double? initialSection;

  /// Where the load stands when the page opens, in metres. Given in a test, so a
  /// picture can be the picture of the worst case rather than of the default.
  final double? initialLoadM;

  @override
  State<InfluenceScreen> createState() => _InfluenceScreenState();
}

class _InfluenceScreenState extends State<InfluenceScreen> {
  // ---- inputs, held in controllers so a half-typed number is not lost ----
  late final Map<String, TextEditingController> _c = <String, TextEditingController>{
    'span': TextEditingController(text: _n(widget.initialSpan ?? 6)),
    'spans': TextEditingController(text: '1'),
    'section': TextEditingController(text: _n(widget.initialSection ?? 3)),
    'load': TextEditingController(
      text: _n(widget.initialLoadM ?? (widget.initialSpan ?? 6) / 3),
    ),
    'magnitude': TextEditingController(text: '10'),
    'width': TextEditingController(text: '2'),
    'axles': TextEditingController(text: '2'),
    'spacing': TextEditingController(text: '2'),
    'axleLoad': TextEditingController(text: '50'),
    'panels': TextEditingController(text: '2'),
    'panel': TextEditingController(text: '4'),
    'height': TextEditingController(text: '2'),
  };

  /// The project module the page's inputs live in.
  ///
  /// The page kept twelve numbers and five choices in memory only, and nothing
  /// said so: a member typed and closed was gone, and the reader had no way to
  /// know before he typed it again. `own_member` prints that sentence in amber;
  /// this page printed nothing. The numbers are the project's now, written as
  /// they are typed, and the page opens on them.
  static const String _module = 'influence';

  /// The project this page last read its fields from. The identity, not a flag,
  /// so a page opened before the project exists loads when it arrives and a page
  /// whose project is replaced loads the new one - and a page rebuilt by its own
  /// write does not reload the field he is typing in.
  Project? _loadedFor;

  /// Which member is on the page: the continuous beam, or the truss.
  bool _truss = false;

  SupportKind _left = SupportKind.pin;
  SupportKind _right = SupportKind.roller;
  LoadKind _shape = LoadKind.point;
  TrussStyle _style = TrussStyle.pratt;

  /// The influence line the train is swept along, by the engine's own label.
  String? _line;

  /// The truss member whose influence line is drawn.
  String? _member;

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  double _v(String key, double fallback) =>
      parseFieldNumber(_c[key]!.text.trim().replaceAll(',', '.')) ?? fallback;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Project? p = context.app.project;
    if (p == null || identical(_loadedFor, p)) return;
    _loadedFor = p;
    for (final MapEntry<String, TextEditingController> e in _c.entries) {
      final double? v = p.maybeNumber(_module, e.key);
      if (v != null) e.value.text = _n(v);
    }
    _truss = p.maybeBool(_module, 'truss') ?? _truss;
    _left = _storedChoice(p, 'left', SupportKind.values, _left);
    _right = _storedChoice(p, 'right', SupportKind.values, _right);
    _shape = _storedChoice(p, 'shape', LoadKind.values, _shape);
    _style = _storedChoice(p, 'style', TrussStyle.values, _style);
  }

  /// A choice the project holds, by the name it was written under. An unknown
  /// name - an enum renamed, or a file written by an older build - leaves the
  /// page on the choice it opened with rather than on a wrong one.
  static T _storedChoice<T extends Enum>(Project p, String key, List<T> values, T fallback) {
    final Object? v = p.modules[_module]?[key];
    if (v is! String) return fallback;
    for (final T value in values) {
      if (value.name == v) return value;
    }
    return fallback;
  }

  /// Writes the numbers he typed into the project, one key at a time.
  ///
  /// One key, not the whole page: the other eleven boxes hold the page's own
  /// starting numbers, and a number the app chose must not be written into the
  /// project as a number he entered - the rule the slab fields carry a
  /// `default` mark for. A box he never touched keeps falling back to the page's
  /// default the way it did before anything was stored.
  void _writeFields(Iterable<String> keys) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    for (final String key in keys) {
      final TextEditingController? c = _c[key];
      if (c == null) continue;
      final double? v = parseFieldNumber(c.text.trim().replaceAll(',', '.'));
      if (v == null) {
        // An emptied box is cleared, not written as a zero: a span of 0 m is not
        // a span nobody entered.
        p.clear(_module, key);
      } else {
        p.setValue(_module, key, v);
      }
    }
    app.noteValueWritten();
    app.saveProject(p);
  }

  /// The five choices, written together: they are what the numbers mean.
  ///
  /// A span of six metres under a pinned beam and the same span under a fixed
  /// one are two members, so a page that restored the numbers and forgot the
  /// supports would open on an answer to a question nobody asked.
  void _writeChoices() {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    p.setValue(_module, 'truss', _truss);
    p.setValue(_module, 'left', _left.name);
    p.setValue(_module, 'right', _right.name);
    p.setValue(_module, 'shape', _shape.name);
    p.setValue(_module, 'style', _style.name);
    app.noteValueWritten();
    app.saveProject(p);
  }

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ---- the caches. One entry each, keyed on the inputs it was made from ----

  int _setKey = -1;
  InfluenceSet? _set;

  int _solveKey = -1;
  BeamSolution? _solution;
  BeamDiagram? _diagram;

  int _trussKey = -1;
  TrussSolution? _trussSolution;

  int _memberKey = -1;
  MemberInfluence? _memberLine;

  int _trainKey = -1;
  ({
    List<double> positions,
    List<double> values,
    double maxValue,
    double maxAtM,
    double minValue,
    double minAtM,
    double trainLengthM,
    String methodKey,
    List<String> methodArgs,
  })? _train;

  /// The beam the page is showing, from the fields. No engine runs here: this is
  /// the input, and it is cheap.
  BeamModel _beam() {
    final int spans = _v('spans', 1).round().clamp(1, 4).toInt();
    final double span = math.max(_v('span', 6), 0.5);
    final double length = spans * span;
    final double at = _v('load', length / 3).clamp(0.0, length).toDouble();
    final double p = _v('magnitude', 10);
    final double w = math.max(_v('width', 2), 0.1);
    final List<BeamLoad> loads = switch (_shape) {
      LoadKind.point => <BeamLoad>[BeamLoad.point(at, p)],
      LoadKind.moment => <BeamLoad>[BeamLoad.couple(at, p)],
      LoadKind.distributed => <BeamLoad>[
        BeamLoad.uniform(
          math.max(0, math.min(at - w / 2, length - w)),
          math.min(length, math.max(at + w / 2, w)),
          p,
        ),
      ],
    };
    return BeamModel(
      spans: List<double>.filled(spans, span),
      supports: <SupportKind?>[
        _left,
        for (var i = 1; i < spans; i++) SupportKind.roller,
        _right,
      ],
      loads: loads,
      label: 'B1',
    );
  }

  /// The truss, from the fields, with the unit-and-design load on the bottom
  /// chord joint nearest the slider.
  TrussModel _trussModel(double loadKN) {
    final int panels = _v('panels', 2).round().clamp(2, 6).toInt();
    final double panel = math.max(_v('panel', 4), 1);
    final double height = math.max(_v('height', 2), 0.5);
    final TrussModel base = panelTruss(
      panels: panels,
      panel: panel,
      height: height,
      style: _style,
      label: 'T1',
    );
    final double at = _v('load', panel).clamp(0.0, panels * panel).toDouble();
    var joint = 0;
    var best = double.infinity;
    for (var i = 0; i <= panels; i++) {
      final double d = (base.joints[i].x - at).abs();
      if (d < best) {
        best = d;
        joint = i;
      }
    }
    return TrussModel(
      joints: base.joints,
      members: base.members,
      supports: base.supports,
      loads: <int, (double, double)>{joint: (0.0, -loadKN)},
      label: 'T1',
    );
  }

  String get _lang => isArabic ? 'ar' : 'en';

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final BeamModel beam = _beam();
    final double length = beam.length;
    final double section = _v('section', length / 2).clamp(0.001, length - 0.001).toDouble();
    final double magnitude = _v('magnitude', 10);
    final double loadAt = _v('load', length / 3).clamp(0.0, length).toDouble();

    // ---- the influence sweep: geometry only, so it survives a drag ----
    final int setKey = Object.hash(
      length,
      beam.spans.length,
      _left,
      _right,
      section,
    );
    if (setKey != _setKey) {
      _setKey = setKey;
      _set = influenceLines(beam, sections: <double>[section]);
    }
    final InfluenceSet set = _set ??
        InfluenceSet(
          sections: <double>[section],
          reactions: const <InfluenceLine>[],
          shears: const <InfluenceLine>[],
          moments: const <InfluenceLine>[],
          stable: false,
        );

    // ---- the solve: the load moved, so this is the run a drag pays for. One
    // beam solve and one sampled diagram, on a model with a handful of nodes.
    final int solveKey = Object.hash(setKey, _shape, loadAt, magnitude,
        _v('width', 2));
    if (solveKey != _solveKey) {
      _solveKey = solveKey;
      final BeamSolution s = solveBeam(beam, extraNodes: <double>[section]);
      _solution = s;
      _diagram = s.ok ? s.diagram(perSpan: 40) : null;
    }
    final BeamSolution? solution = _solution;
    final BeamDiagram? diagram = _diagram;

    // ---- the lines on offer, and the one the train runs along ----
    final List<InfluenceLine> lines = <InfluenceLine>[
      ...set.reactions,
      ...set.shears,
      ...set.moments,
    ];
    final InfluenceLine? chosen = lines.isEmpty
        ? null
        : (lines.firstWhere((InfluenceLine l) => l.label == _line,
            orElse: () => lines.last));

    // ---- the truss: its own cache, because its shape is its own ----
    final TrussModel trussModel = _trussModel(magnitude);
    final int trussKey = Object.hash(_style, trussModel.joints.length,
        trussModel.joints.last.x, trussModel.joints.last.y, loadAt, magnitude);
    if (trussKey != _trussKey) {
      _trussKey = trussKey;
      _trussSolution = solveTruss(trussModel);
    }
    final TrussSolution? trussSolution = _trussSolution;

    final List<String> memberLabels =
        <String>[for (final TrussMember m in trussModel.members) m.label];
    final String memberLabel = _member != null && memberLabels.contains(_member)
        ? _member!
        : memberLabels.first;
    final int memberKey = Object.hash(trussKey, memberLabel);
    if (memberKey != _memberKey) {
      _memberKey = memberKey;
      _memberLine = memberInfluenceLine(trussModel, memberLabel);
    }
    final MemberInfluence? memberLine = _memberLine;

    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _memberCard(t, beam, length),
          const SizedBox(height: 12),
          _inputsCard(t, beam, length, section, loadAt),
          const SizedBox(height: 12),
          _drawingCard(t, beam, solution, diagram, loadAt),
          const SizedBox(height: 12),
          if (!_truss) ...<Widget>[
            _influenceCard(t, beam, set, section, chosen, length, loadAt, magnitude),
            const SizedBox(height: 12),
            _numbersCard(t, beam, solution, diagram, chosen, loadAt, magnitude),
          ] else ...<Widget>[
            _trussCard(t, trussModel, trussSolution, memberLine, memberLabel, loadAt),
            const SizedBox(height: 12),
            _trussNumbersCard(t, trussSolution, memberLine, memberLabel),
          ],
          const SizedBox(height: 12),
          _reportCard(app, beam, set, section),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ cards

  Widget _memberCard(AppTokens t, BeamModel beam, double length) {
    return SectionCard(
      title: tr('Internal forces and influence lines'),
      subtitle: tr('the member, the load on it, and the line a moving unit load '
          'draws'),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          ChoiceChip(
            label: Text(tr('Beam')),
            selected: !_truss,
            onSelected: (_) => setState(() {
              _truss = false;
              _writeChoices();
            }),
          ),
          ChoiceChip(
            label: Text(tr('Truss')),
            selected: _truss,
            onSelected: (_) => setState(() {
              _truss = true;
              _writeChoices();
            }),
          ),
        ],
      ),
    );
  }

  Widget _field(AppTokens t, String key, String label, {String? unit}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(label, style: ts(context, size: 12.5, color: t.muted)),
          ),
          SizedBox(
            width: 96,
            child: TextField(
              key: ValueKey<String>('influence-$key'),
              controller: _c[key],
              textAlign: TextAlign.end,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: ts(context, size: 13),
              decoration: InputDecoration(
                isDense: true,
                suffixText: unit,
                border: const OutlineInputBorder(),
              ),
              // No button: the number is the input, and the drawing is the
              // answer. A page that waits for "calculate" is a page that made
              // the reader ask twice. Written as it is typed, so the member the
              // page designs is the member the project holds.
              onChanged: (_) {
                setState(() {});
                _writeFields(<String>[key]);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _chips<T>(String title, List<T> values, T current, String Function(T) label,
      void Function(T) pick) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: ts(context, size: 12.5, color: context.tokens.muted)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final T v in values)
                ChoiceChip(
                  label: Text(label(v)),
                  selected: v == current,
                  onSelected: (_) => setState(() => pick(v)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _supportWord(SupportKind k) => switch (k) {
        SupportKind.pin => tr('Pinned'),
        SupportKind.roller => tr('Roller'),
        SupportKind.fixed => tr('Fixed'),
      };

  String _shapeWord(LoadKind k) => switch (k) {
        LoadKind.point => tr('Point load'),
        LoadKind.distributed => tr('Distributed load'),
        LoadKind.moment => tr('Applied moment'),
      };

  Widget _inputsCard(AppTokens t, BeamModel beam, double length, double section,
      double loadAt) {
    return SectionCard(
      title: _truss ? tr('The truss') : tr('The beam and the load'),
      subtitle: tr('change a support, the shape of the load or where it stands, '
          'and the drawing follows without a button'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (!_truss) ...<Widget>[
            _chips<int>(tr('Spans'), const <int>[1, 2, 3],
                _v('spans', 1).round().clamp(1, 3).toInt(), (int n) => '$n', (int n) {
              _c['spans']!.text = '$n';
              // The section and the load are kept inside the beam they are on:
              // a position past the end is a load on nothing.
              final double len = n * _v('span', 6);
              _c['section']!.text = _n(math.min(_v('section', len / 2), len - 0.1));
              _c['load']!.text = _n(math.min(_v('load', len / 3), len));
              _writeFields(<String>['spans']);
            }),
            _field(t, 'span', tr('Span length'), unit: 'm'),
            _chips<SupportKind>(tr('Left support'), SupportKind.values, _left,
                _supportWord, (SupportKind k) {
              _left = k;
              _writeChoices();
            }),
            _chips<SupportKind>(tr('Right support'), SupportKind.values, _right,
                _supportWord, (SupportKind k) {
              _right = k;
              _writeChoices();
            }),
            _field(t, 'section', tr('The section, from the left end'), unit: 'm'),
            _chips<LoadKind>(tr('The shape of the load'), LoadKind.values, _shape,
                _shapeWord, (LoadKind k) {
              _shape = k;
              _writeChoices();
            }),
            if (_shape == LoadKind.distributed)
              _field(t, 'width', tr('The load length'), unit: 'm'),
            _field(
              t,
              'magnitude',
              switch (_shape) {
                LoadKind.point => tr('The load'),
                LoadKind.distributed => tr('The intensity'),
                LoadKind.moment => tr('The moment'),
              },
              unit: switch (_shape) {
                LoadKind.point => 'kN',
                LoadKind.distributed => 'kN/m',
                LoadKind.moment => 'kN·m',
              },
            ),
          ] else ...<Widget>[
            _chips<TrussStyle>(tr('The shape of the truss'), TrussStyle.values,
                _style, (TrussStyle s) => switch (s) {
                  TrussStyle.warren => tr('Warren'),
                  TrussStyle.pratt => tr('Pratt'),
                  TrussStyle.howe => tr('Howe'),
                }, (TrussStyle s) {
              _style = s;
              _writeChoices();
            }),
            _field(t, 'panels', tr('Panels'), unit: ''),
            _field(t, 'panel', tr('Panel length'), unit: 'm'),
            _field(t, 'height', tr('Truss height'), unit: 'm'),
            _field(t, 'magnitude', tr('The load'), unit: 'kN'),
          ],
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              // A label and a number in a row that owns the width: on a 360
              // phone the sentence ran past the edge and took the number with
              // it. The text takes what is left and wraps inside it.
              Expanded(
                child: Text(
                  '${tr('Where the load stands')} · ${_n(loadAt)} m',
                  style: ts(context, size: 12.5, color: t.muted),
                ),
              ),
            ],
          ),
          Slider(
            value: loadAt.clamp(0.0, math.max(length, 0.001)).toDouble(),
            max: math.max(length, 0.001),
            divisions: math.max<int>(1, (length * 10).round()),
            label: '${_n(loadAt)} m',
            // The drag is the interaction: every frame of it re-solves the beam
            // and redraws, and the cache above is what keeps that cheap.
            onChanged: (double v) => setState(() => _c['load']!.text = _n(v)),
            // Written where the drag ends, not on every frame of it: a drag is
            // one number he chose, and a save per frame is a save per frame.
            onChangeEnd: (double v) => _writeFields(<String>['load']),
          ),
        ],
      ),
    );
  }

  Widget _drawingCard(AppTokens t, BeamModel beam, BeamSolution? solution,
      BeamDiagram? diagram, double loadAt) {
    final String loadText = switch (_shape) {
      LoadKind.point => '${_n(_v('magnitude', 10))} kN',
      LoadKind.distributed => '${_n(_v('magnitude', 10))} kN/m',
      LoadKind.moment => '${_n(_v('magnitude', 10))} kN·m',
    };
    return SectionCard(
      title: tr('The member and its diagrams'),
      subtitle: tr('the load where it stands, and the shear and the moment it '
          'produces, with the governing values written on them'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (solution == null || diagram == null || !solution.ok)
            Text(
              // The engine's refusal, in its own words: a page that hides why
              // it drew nothing sends the reader to the wrong field.
              solution == null
                  ? tr('the member is not stable yet')
                  : tr(solution.errorKey ?? 'the member is not stable yet'),
              style: ts(context, size: 12.5, color: t.amber),
            )
          else
            SizedBox(
              height: 330,
              child: CustomPaint(
                size: Size.infinite,
                painter: BeamForcePainter(
                  t: t,
                  model: beam,
                  solution: solution,
                  diagram: diagram,
                  loadText: loadText,
                  beamTitle: tr('The beam'),
                  shearTitle: tr('Shear Q'),
                  momentTitle: tr('Moment M'),
                  labelStyle: ts(context, size: 9),
                ),
              ),
            ),
          const SizedBox(height: 6),
          // The axial line is a sentence, not a label on a drawing: it wraps,
          // it runs in the reader's direction, and it cannot be clipped by the
          // panel it happens to sit in.
          Text(
            tr('N = 0: the beam carries vertical loads only, so it has no axial '
                'force. The engine reports the zero by construction, not by a '
                'calculation it did not do.'),
            style: ts(context, size: 11, color: t.muted, height: 1.35),
          ),
          const SizedBox(height: 4),
          Text(
            tr('Supports: pin, roller or fixed as chosen above. Shear: kN, '
                'positive upward on the left face. Moment: kN·m, sagging '
                'positive, drawn on the tension side.'),
            style: ts(context, size: 10.5, color: t.faint),
          ),
        ],
      ),
    );
  }

  Widget _influenceCard(AppTokens t, BeamModel beam, InfluenceSet set,
      double section, InfluenceLine? chosen, double length, double loadAt,
      double magnitude) {
    if (!set.stable || set.reactions.isEmpty) {
      return SectionCard(
        title: tr('The influence lines'),
        child: Text(
          set.errorKey == null
              ? tr('the influence lines need a stable member')
              : tr(set.errorKey!),
          style: ts(context, size: 12.5, color: t.amber),
        ),
      );
    }
    return SectionCard(
      title: tr('The influence lines'),
      subtitle: tr('every line of this beam on one sheet, with the values they '
          'were drawn from underneath'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 430,
            child: CustomPaint(
              size: Size.infinite,
              painter: InfluenceSheetPainter(
                t: t,
                model: beam,
                set: set,
                title: tr('Influence lines, one unit load travelling the span'),
                tableTitle: tr('The values the lines were drawn from'),
                tableHeadings: <String>[tr('line'), tr('value'), tr('unit')],
                labelStyle: ts(context, size: 9),
                ordinateUnit: 'm',
                sectionX: section,
                // The side, in two words: the panel above already names the
                // line, and a label that repeats it wraps into the next row.
                rightOfSectionLabel: tr('right of the section'),
                leftOfSectionLabel: tr('left of the section'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr('An influence line belongs to the member and the section, not to '
                'the load: moving the load does not move the line, it reads a '
                'different ordinate on it. The line changes when the supports, '
                'the spans or the section change.'),
            style: ts(context, size: 10.5, color: t.faint),
          ),
          if (chosen != null) ...<Widget>[
            const SizedBox(height: 10),
            _chips<String>(tr('The line the train runs along'),
                <String>[for (final InfluenceLine l in <InfluenceLine>[...set.reactions, ...set.shears, ...set.moments]) l.label],
                chosen.label, (String s) => s, (String s) => _line = s),
            _trainRows(t, set, chosen, length, loadAt, magnitude),
          ],
        ],
      ),
    );
  }

  Widget _trainRows(AppTokens t, InfluenceSet set, InfluenceLine chosen,
      double length, double loadAt, double magnitude) {
    final int axles = _v('axles', 2).round().clamp(1, 8).toInt();
    final double spacing = math.max(_v('spacing', 2), 0.1);
    final double axleKN = math.max(_v('axleLoad', 50), 0.1);
    final int key = Object.hash(_setKey, chosen.label, axles, spacing, axleKN);
    if (key != _trainKey) {
      _trainKey = key;
      _train = trainSweep(
        il: chosen,
        spanM: length,
        axles: axles,
        spacingM: spacing,
        axleKN: axleKN,
      );
    }
    final train = _train;
    if (train == null) return const SizedBox.shrink();
    final double here = trainResponseAt(
      il: chosen,
      axles: axles,
      spacingM: spacing,
      axleKN: axleKN,
      firstAxleAtM: loadAt,
    );
    // The sentence the engine used to build itself: its key, its slots, and the
    // reader's language at print time.
    final String method = trf(train.methodKey, train.methodArgs);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _field(t, 'axles', tr('Axles in the train'), unit: ''),
        _field(t, 'spacing', tr('Axle spacing'), unit: 'm'),
        _field(t, 'axleLoad', tr('Load per axle'), unit: 'kN'),
        const SizedBox(height: 4),
        // Two rows, each naming one number and where the train stands when it
        // happens. The pair on one line said "100.0 kN · 50.0 kN" with nothing
        // to say which was which, and read as the two axle loads.
        _row(
          t,
          tr('The train\'s largest response'),
          '${forceNumber(train.maxValue)} kN · ${tr('first axle at')} '
              '${forceNumber(train.maxAtM)} m',
        ),
        if (train.minValue < -1e-9)
          _row(
            t,
            tr('The train\'s smallest response'),
            '${forceNumber(train.minValue)} kN · ${tr('first axle at')} '
                '${forceNumber(train.minAtM)} m',
          ),
        _row(t, tr('The response at the load position'),
            '${forceNumber(here)} kN'),
        const SizedBox(height: 4),
        Text(method, style: ts(context, size: 10.5, color: t.faint)),
      ],
    );
  }

  Widget _row(AppTokens t, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Text(label, style: ts(context, size: 12.5, color: t.muted)),
          ),
          const SizedBox(width: 8),
          // The value wraps in its own column: on a 360-wide phone a pair of
          // numbers ran to the edge and the words after them were cut, which
          // read as a number that had been truncated.
          Flexible(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: ts(context, size: 12.5, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _numbersCard(AppTokens t, BeamModel beam, BeamSolution? solution,
      BeamDiagram? diagram, InfluenceLine? chosen, double loadAt, double magnitude) {
    if (solution == null || diagram == null || !solution.ok) {
      return const SizedBox.shrink();
    }
    final List<String> reactions = <String>[
      for (var i = 0; i < solution.reactions.length; i++)
        'R${String.fromCharCode(65 + i)} = ${forceNumber(solution.reactions[i])} kN',
    ];
    return SectionCard(
      title: tr('The numbers the drawings were made from'),
      subtitle: tr('the engine\'s own, printed rather than measured off the '
          'picture'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final String r in reactions) _row(t, tr('Reaction'), r),
          _row(t, tr('Shear, worst each way'),
              '${forceNumber(diagram.maxQ)} kN · ${forceNumber(diagram.minQ)} kN'),
          _row(t, tr('Moment, worst each way'),
              '${forceNumber(diagram.maxM)} kN·m · ${forceNumber(diagram.minM)} kN·m'),
          _row(t, tr('The sagging moment happens at'),
              '${forceNumber(diagram.xAtMaxM)} m'),
          _row(t, tr('The hogging moment happens at'),
              '${forceNumber(diagram.xAtMinM)} m'),
          if (chosen != null) ...<Widget>[
            _row(t, tr('The line peaks at'),
                '${forceNumber(chosen.maxValue)} at ${forceNumber(chosen.xAtMaxValue)} m'),
            _row(t, tr('The line bottoms at'),
                '${forceNumber(chosen.minValue)} at ${forceNumber(chosen.xAtMinValue)} m'),
            _row(t, tr('The ordinate at the load position'),
                forceNumber(chosen.at(loadAt))),
            _row(t, tr('The member carries, from that one load'),
                '${forceNumber(chosen.at(loadAt) * magnitude)} kN'),
          ],
        ],
      ),
    );
  }

  Widget _trussCard(AppTokens t, TrussModel model, TrussSolution? solution,
      MemberInfluence? line, String memberLabel, double loadAt) {
    if (solution == null || !solution.ok) {
      return SectionCard(
        title: tr('The truss'),
        child: Text(
          solution == null
              ? tr('the truss is not stable yet')
              : tr(solution.errorKey ?? 'the truss is not stable yet'),
          style: ts(context, size: 12.5, color: t.amber),
        ),
      );
    }
    return SectionCard(
      title: tr('The truss and its member forces'),
      subtitle: tr('the axial force on every member, tension and compression, '
          'and the influence line of the member you choose'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 250,
            child: CustomPaint(
              size: Size.infinite,
              painter: TrussForcePainter(
                t: t,
                model: model,
                solution: solution,
                loadText: '${_n(_v('magnitude', 10))} kN',
                title: tr('Member forces N, kN'),
                selectedMember: memberLabel,
                tensionWord: tr('tension'),
                compressionWord: tr('compression'),
                labelStyle: ts(context, size: 9),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _chips<String>(tr('The member whose line is drawn'),
              <String>[for (final TrussMember m in model.members) m.label],
              memberLabel, (String s) => s, (String s) => _member = s),
          if (line != null) ...<Widget>[
            SizedBox(
              height: 190,
              child: CustomPaint(
                size: Size.infinite,
                painter: MemberInfluencePainter(
                  t: t,
                  line: InfluenceLine(line.label, line.positions, line.values),
                  spanM: model.joints.isEmpty
                      ? 1.0
                      : model.joints
                          .map((TrussJoint j) => j.x)
                          .reduce(math.max),
                  unitLoadAtM: loadAt,
                  title: tr('Influence line of this member'),
                  labelStyle: ts(context, size: 9),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _trussNumbersCard(AppTokens t, TrussSolution? solution,
      MemberInfluence? line, String memberLabel) {
    if (solution == null || !solution.ok) return const SizedBox.shrink();
    final int index = solution.model.members
        .indexWhere((TrussMember m) => m.label == memberLabel);
    final double n = index >= 0 && index < solution.memberForces.length
        ? solution.memberForces[index]
        : 0;
    return SectionCard(
      title: tr('The numbers the drawings were made from'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _row(t, tr('Member {0} carries').replaceAll('{0}', memberLabel),
              '${forceNumber(n)} kN'),
          _row(t, tr('The joint equilibrium check leaves'),
              '${forceNumber(solution.worstJointResidual)} kN'),
          if (line != null) ...<Widget>[
            _row(t, tr('Its line peaks at'),
                '${forceNumber(line.maxValue)} at ${forceNumber(line.positions[line.values.indexOf(line.maxValue)])} m'),
          ],
        ],
      ),
    );
  }

  Widget _reportCard(AppState app, BeamModel beam, InfluenceSet set, double section) {
    final project = app.project;
    return SectionCard(
      title: tr('The sheet'),
      subtitle: tr('the influence lines as a page: the drawing and the table it '
          'was drawn from, on one paper'),
      child: SlabExportButton(
        member: 'Influence lines',
        projectName: project?.name ?? '',
        enabled: project != null && set.stable,
        label: tr('The influence sheet'),
        build: () => influenceSheetDocument(
          lang: _lang,
          project: project!,
          model: beam,
          set: set,
          sectionX: section,
          member: beam.label.isEmpty ? null : beam.label,
        ),
      ),
    );
  }
}
