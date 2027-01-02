// The grid, on the page that owns the project's shared numbers.
//
// The spans and the storey count were written once, when the project was made,
// and never again: an engineer who opened his own project could not add a floor
// or change a bay. That is the difference between a program a building is
// designed in and one that displays a building somebody else entered.
//
// One writer per key. The four values are written here and read from `model` by
// every page that designs on them, the way the three member sizes are. And a
// change that would put something outside the new outline is named before it is
// written: a wall that no longer fits is a wall the reader has to decide about,
// not one the app deletes while his back is turned.

import 'package:flutter/material.dart';

import '../../engine/input/project/project.dart';
import '../../engine/input/project/seismic_inputs.dart';
import '../../engine/input/project/seismic_project.dart';
import '../../l10n/l10n.dart';
import '../../plan_editor/plan_source.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import '../../engine/input/tools/number_input.dart';

/// What a change to the grid displaces, named.
///
/// Pure, and separate from the page: the list is the thing a test can hold, and
/// a warning nobody can test is a warning that stops being true.
List<String> gridChangeImpacts(
  Project? p, {
  required List<double> xSpans,
  required List<double> ySpans,
  required int floors,
}) {
  final List<String> out = <String>[];
  if (p == null) return out;
  final double width = xSpans.fold<double>(0, (double a, double b) => a + b);
  final double depth = ySpans.fold<double>(0, (double a, double b) => a + b);
  for (final PlanWall w in planSourceOf(p).walls) {
    final bool outside = <Offset>[w.a, w.b].any((Offset o) =>
        o.dx < -1e-6 ||
        o.dy < -1e-6 ||
        o.dx > width + 1e-6 ||
        o.dy > depth + 1e-6);
    if (outside) {
      out.add(trf('wall {0} stands outside the new grid', <String>[w.id]));
    }
  }
  final int was = p.maybeNumber('model', 'floors')?.round() ?? 0;
  for (int i = floors; i < was; i++) {
    out.add(trf('floor {0} is removed', <String>['${i + 1}']));
  }

  // A removed floor that carries a seismic load is the dangerous one. The
  // chain would go on designing a building with a storey nobody can see: the
  // base shear and every force above it are computed from these numbers, and a
  // load left behind on a floor that is gone is a result for another building.
  final Object? raw = p.modules[kSeismicModule]?[kSeismicInputKey];
  final SeismicInput? seismic = raw is String ? decodeSeismicInput(raw) : null;
  if (seismic != null) {
    for (int i = floors; i < seismic.storeys.length; i++) {
      final SeismicStorey st = seismic.storeys[i];
      if (st.deadKN.abs() + st.liveKN.abs() <= 1e-9) continue;
      out.add(trf(
        'floor {0} carries a seismic load: {1} kN dead and {2} kN live',
        <String>['${i + 1}', '${st.deadKN}', '${st.liveKN}'],
      ));
    }
  }

  // Furniture on a removed floor leaves the plan with the floor. Nothing
  // computes it, so nothing complains - which is why it has to be named here.
  for (final Map<String, dynamic> r in itemRows(p)) {
    final Object? level = r['level'];
    final int at = level is num ? level.round() : 0;
    if (at < floors) continue;
    final Object? kind = r['kind'] ?? r['id'];
    out.add(trf('{0} on floor {1} leaves the plan',
        <String>['${kind ?? 'item'}', '${at + 1}']));
  }
  return out;
}

/// A typed list of bays: "5, 5, 5" or "5 5 5". Null when any entry is not a
/// positive number, because a bay of zero is not a bay.
List<double>? parseSpans(String raw) {
  final List<double> out = <double>[];
  for (final String part in raw.split(RegExp(r'[,،;؛\s]+'))) {
    final String s = part.trim();
    if (s.isEmpty) continue;
    final double? v = parseFieldNumber(s);
    if (v == null || v <= 0) return null;
    out.add(v);
  }
  return out.isEmpty ? null : out;
}

String _spansText(List<double> v) =>
    v.map((double d) => d == d.roundToDouble() ? '${d.round()}' : '$d').join(', ');

/// Writes the grid into the project: the four keys, once.
///
/// The heights are the floors page's numbers, not this page's: what is written
/// here is the length of the list, and a storey the engineer set a height for
/// keeps it. Only a storey that did not exist yet takes the last one's height -
/// a floor nobody has set a height for is not a floor of 0 m.
///
/// Separate from the page so the rule can be held by a test: a page that writes
/// over a typed height is a defect no screenshot shows.
void writeGrid(
  Project p, {
  required List<double> xSpans,
  required List<double> ySpans,
  required int floors,
}) {
  p.setValue('model', 'xSpans', xSpans);
  p.setValue('model', 'ySpans', ySpans);
  p.setValue('model', 'floors', floors);
  final List<double> heights = p.numbers('model', 'storeyHeights', const <double>[]);
  final double last = heights.isNotEmpty
      ? heights.last
      : (p.maybeNumber('model', 'storeyHeightM') ?? 3.0);
  p.setValue('model', 'storeyHeights', <double>[
    for (int i = 0; i < floors; i++) i < heights.length ? heights[i] : last,
  ]);
}

class GridEditor extends StatefulWidget {
  const GridEditor({super.key, required this.project, this.save});

  final Project? project;
  final Future<SaveResult> Function(Project)? save;

  @override
  State<GridEditor> createState() => _GridEditorState();
}

class _GridEditorState extends State<GridEditor> {
  late final TextEditingController _x;
  late final TextEditingController _y;
  late final TextEditingController _f;
  String? _error;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _x = TextEditingController();
    _y = TextEditingController();
    _f = TextEditingController();
    _readFromProject();
  }

  /// The three fields follow the project, like the rest of the editor's reads.
  ///
  /// They were seeded once here and the rest of the page read live: a project
  /// that changed while the editor was open left the fields on the old numbers
  /// and the page on the new ones. Same fault as the custom-grade field on the
  /// project data page, same fix.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readFromProject();
  }

  @override
  void didUpdateWidget(covariant GridEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _readFromProject();
  }

  void _readFromProject() {
    final Project? p = widget.project;
    final String x =
        _spansText(p?.numbers('model', 'xSpans', const <double>[]) ?? const <double>[]);
    final String y =
        _spansText(p?.numbers('model', 'ySpans', const <double>[]) ?? const <double>[]);
    final String f = '${p?.maybeNumber('model', 'floors')?.round() ?? ''}';
    if (x != _x.text) _x.text = x;
    if (y != _y.text) _y.text = y;
    if (f != _f.text) _f.text = f;
  }

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    _f.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final Project? p = widget.project;
    if (p == null) return;
    final List<double>? x = parseSpans(_x.text);
    final List<double>? y = parseSpans(_y.text);
    final int? f = int.tryParse(_f.text.trim());
    if (x == null || y == null || f == null || f < 1) {
      setState(() {
        _error = tr('the bays are numbers greater than zero, and the floors at least one');
        _saved = false;
      });
      return;
    }

    final List<String> impacts =
        gridChangeImpacts(p, xSpans: x, ySpans: y, floors: f);
    if (impacts.isNotEmpty && mounted) {
      final bool go = await showDialog<bool>(
            context: context,
            builder: (BuildContext c) => AlertDialog(
              title: Text(tr('This change leaves work outside the building')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final String s in impacts.take(12))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $s'),
                    ),
                  if (impacts.length > 12)
                    Text(trf('and {0} more', <String>['${impacts.length - 12}'])),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(c).pop(false),
                  child: Text(tr('Cancel')),
                ),
                TextButton(
                  onPressed: () => Navigator.of(c).pop(true),
                  child: Text(tr('Change the grid')),
                ),
              ],
            ),
          ) ??
          false;
      if (!go) return;
    }

    writeGrid(p, xSpans: x, ySpans: y, floors: f);

    AppScope.of(context).noteValueWritten();
    final Future<SaveResult> Function(Project)? given = widget.save;
    if (given != null) {
      await given(p);
    } else {
      await context.app.saveProject(p);
    }
    if (!mounted) return;
    setState(() {
      _error = null;
      _saved = true;
    });
  }

  Widget _field(Key key, String label, TextEditingController c, String hint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        key: key,
        controller: c,
        keyboardType: TextInputType.text,
        textDirection: TextDirection.ltr,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? p = widget.project;
    return SectionCard(
      title: tr('Grid and floors'),
      subtitle: tr('the bays and the storeys every element is designed on'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (p == null)
            Text(
              tr('No project open: there is no grid to change'),
              style: ts(context, size: 12, color: t.warn, height: 1.4),
            )
          else ...<Widget>[
            _field(const ValueKey<String>('grid-x-spans'), tr('Bays in X, metres'),
                _x, '5, 5, 5'),
            _field(const ValueKey<String>('grid-y-spans'), tr('Bays in Y, metres'),
                _y, '6, 6'),
            _field(const ValueKey<String>('grid-floors'), tr('Floors'), _f, '5'),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!,
                    style: ts(context, size: 12, color: t.warn, height: 1.4)),
              ),
            if (_saved)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(tr('the grid is written to the project'),
                    style: ts(context, size: 12, color: t.green, height: 1.4)),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton(
                key: const ValueKey<String>('grid-apply'),
                onPressed: _apply,
                child: Text(tr('Write the grid')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
