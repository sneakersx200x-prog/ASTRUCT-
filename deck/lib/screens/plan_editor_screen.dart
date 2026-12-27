// The drawing page: the canvas, and the rows it writes.
//
// The canvas is the page. It takes the whole screen because he draws on a phone
// and a table that holds half of it is half a drawing. The rows are a sheet at
// the bottom: closed, it is one bar; open, it is the walls and the openings with
// their numbers, and a number typed there moves the line on the drawing above it.
//
// The sheet and the canvas are two views of one thing. A wall drawn on the
// canvas is a row in the project the moment he lifts his finger; a number typed
// in the sheet is the same row; neither of them keeps a copy of the other. The
// page reads the project every time it draws, so there is nothing to keep in
// step.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/input/project/project.dart';
import '../l10n/l10n.dart';
import '../plan_editor/plan_canvas.dart';
import '../plan_editor/plan_geometry.dart';
import '../plan_editor/plan_source.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

class PlanEditorScreen extends StatefulWidget {
  const PlanEditorScreen({super.key});

  @override
  State<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

class _PlanEditorScreenState extends State<PlanEditorScreen> {
  final GlobalKey<PlanCanvasState> _canvas = GlobalKey<PlanCanvasState>();
  final Map<String, TextEditingController> _fields = <String, TextEditingController>{};
  Timer? _debounce;
  bool _sheetOpen = false;

  /// The rows as they were before each edit, newest last. Undo puts one back.
  /// A snapshot of the rows and not of the drawing: the rows are the building,
  /// so a wall undone is the wall, its openings and its steel undone together.
  final List<List<Map<String, dynamic>>> _history = <List<Map<String, dynamic>>>[];

  /// The rows before the keystroke that is being typed now, kept until the
  /// debounce fires so a word typed is one undo, not eight.
  List<Map<String, dynamic>>? _typedFrom;

  /// The wall he held his finger on: the one the delete button would remove.
  String? _selected;

  /// Bumped whenever the sheet opens or closes, so the drawing is fitted to the
  /// space it has now: a wall that was on screen before the sheet opened must not
  /// end up under it.
  int _refit = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    for (final TextEditingController c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// The wall height a new wall starts at: the storey the project holds, in
  /// millimetres. A wall drawn with a made-up height is a wall whose design was
  /// never asked for, so this is read from the project and not from the app.
  double get _storeyMm {
    final Project? p = context.app.project;
    final List<double> heights = p?.numbers('model', 'storeyHeights', const <double>[]) ?? const <double>[];
    if (heights.isNotEmpty) return heights.first * 1000;
    final double? one = p?.maybeNumber('model', 'storeyHeightM');
    if (one != null && one > 0) return one * 1000;
    return 3000;
  }

  List<Map<String, dynamic>> _snapshot(List<Map<String, dynamic>> rows) =>
      <Map<String, dynamic>>[for (final Map<String, dynamic> r in rows) Map<String, dynamic>.from(r)];

  void _remember(List<Map<String, dynamic>> rows) {
    _history.add(_snapshot(rows));
    if (_history.length > 30) _history.removeAt(0);
  }

  /// Put the rows back the way they were before the last edit.
  void _undo() {
    if (_history.isEmpty) return;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = _history.removeLast();
    app.writeValue(kWallModule, kWallRowsKey, rows);
    setState(() {});
  }

  void _drawWall(Offset a, Offset b) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = wallRows(p);
    _remember(rows);
    app.writeValue(
      kWallModule,
      kWallRowsKey,
      withWallRow(
        rows,
        wallRow(id: nextWallId(rows), a: a, b: b, heightMm: _storeyMm),
      ),
    );
    // The row is in the project now; the drawing reads it now. Waiting for the
    // save to finish before showing it would leave a wall he drew invisible for
    // as long as the phone takes to write the file - and a drag started in that
    // gap would draw a second wall on top of it.
    setState(() {});
  }

  /// Delete the wall he selected.
  ///
  /// It asks first: a wall taken by mistake is a row, its openings and its steel
  /// gone in one press. The openings are not deleted with it - they stay in the
  /// project and say which wall went, the same rule the openings screen applies.
  Future<void> _deleteSelected() async {
    final String? id = _selected;
    if (id == null) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: Text(tr('Delete this wall?')),
        content: Text(tr('The row goes, and its openings stay in the project marked as hanging. Undo puts the row back.')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('Delete'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = wallRows(p);
    _remember(rows);
    app.writeValue(kWallModule, kWallRowsKey, withoutWallRow(rows, id));
    setState(() => _selected = null);
  }

  /// An end dragged on the canvas. The wall keeps its name and its openings: the
  /// row moves, and everything that names the row moves with it.
  void _moveEnd(String id, bool start, Offset to) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = wallRows(p);
    final int i = rows.indexWhere((Map<String, dynamic> r) => '${r['id']}' == id);
    if (i < 0) return;
    final Map<String, dynamic> row = Map<String, dynamic>.from(rows[i]);
    if (start) {
      row['x0'] = to.dx;
      row['y0'] = to.dy;
    } else {
      row['x1'] = to.dx;
      row['y1'] = to.dy;
    }
    _remember(rows);
    rows[i] = row;
    app.writeValue(kWallModule, kWallRowsKey, rows);
    setState(() {});
  }

  /// One number changed in the sheet. It is written to the row it belongs to and
  /// nowhere else: the drawing reads the row on the next frame, so the line moves
  /// because the row moved, not because the screen told it to.
  void _write(String rowId, String key, String text, {required bool opening}) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final double? v = double.tryParse(text.trim().replaceAll('٫', '.'));
    if (v == null) return;
    final List<Map<String, dynamic>> rows = opening ? openingRows(p) : wallRows(p);
    final List<Map<String, dynamic>> next = <Map<String, dynamic>>[
      for (final Map<String, dynamic> r in rows)
        if ('${r['id']}' == rowId) <String, dynamic>{...r, key: v} else r,
    ];
    _typedFrom ??= _snapshot(rows);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      final List<Map<String, dynamic>>? from = _typedFrom;
      _typedFrom = null;
      if (from != null) _remember(from);
      app.writeValue(kWallModule, opening ? kOpeningRowsKey : kWallRowsKey, next);
      if (mounted) setState(() {});
    });
  }

  /// Why a row is not on the drawing, in the language the page is read in.
  String _reason(PlanHanging h) => switch (h.kind) {
    HangKind.notNumber => tr('not a number'),
    HangKind.noLength => tr('no length'),
    HangKind.wallGone => trf('its wall was deleted ({0})', <String>[h.detail]),
    HangKind.outsideWall => trf('outside the wall ({0} m)', <String>[h.detail]),
  };

  String _fmt(Object? v) {
    final double? d = v is num ? v.toDouble() : double.tryParse('$v');
    if (d == null) return '';
    if ((d - d.roundToDouble()).abs() < 1e-9) return d.toStringAsFixed(0);
    return d.toStringAsFixed(2);
  }

  TextEditingController _controller(String key, String text) =>
      _fields.putIfAbsent(key, () => TextEditingController(text: text));

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? p = context.app.project;
    final PlanSource src = planSourceOf(p);

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(t, src),
            // The canvas, as big as the page allows. Nothing shares its space.
            Expanded(
              child: PlanCanvas(
                key: _canvas,
                source: src,
                onWallDrawn: _drawWall,
                onWallEndMoved: _moveEnd,
                selectedId: _selected,
                onWallSelected: (String id) => setState(() => _selected = id),
                label: ts(context, size: 12),
                refitToken: _refit,
              ),
            ),
            _sheet(t, src),
          ],
        ),
      ),
    );
  }

  Widget _header(AppTokens t, PlanSource src) {
    final String count = src.walls.isEmpty
        ? tr('no walls yet: tap twice to draw one')
        : trf('{0} walls · {1} openings', <String>['${src.walls.length}', '${src.openings.length}']);
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.architecture, size: 18, color: t.blue),
          const SizedBox(width: 8),
          Text(tr('Plan drawing'), style: ts(context, size: 14, weight: FontWeight.w700)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              count,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(context, size: 11, color: t.muted),
            ),
          ),
          if (_selected != null)
            IconButton(
              tooltip: tr('Delete the selected wall'),
              onPressed: _deleteSelected,
              icon: Icon(Icons.delete_outline, size: 18, color: t.rose),
            ),
          IconButton(
            tooltip: tr('Undo'),
            onPressed: _history.isEmpty ? null : _undo,
            icon: const Icon(Icons.undo, size: 18),
          ),
          TextButton.icon(
            onPressed: () => _canvas.currentState?.done(),
            icon: const Icon(Icons.check, size: 16),
            label: Text(tr('DONE'), style: ts(context, size: 12, weight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _sheet(AppTokens t, PlanSource src) {
    final int rows = src.walls.length + src.openings.length + src.hanging.length;
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          InkWell(
            onTap: () {
              setState(() {
                _sheetOpen = !_sheetOpen;
                _refit++;
              });
              // The wall he is working on is what the sheet must not cover: the
              // drawing is re-fitted, and the selected wall is put in the middle
              // of what is left of the canvas.
              final String? id = _selected;
              if (_sheetOpen && id != null) {
                final PlanSource src = planSourceOf(context.app.project);
                for (final PlanWall w in src.walls) {
                  if (w.id != id) continue;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    _canvas.currentState?.focusOn(w.mid);
                  });
                }
              }
            },
            child: SizedBox(
              height: 42,
              child: Row(
                children: <Widget>[
                  const SizedBox(width: 12),
                  Icon(_sheetOpen ? Icons.expand_more : Icons.expand_less, size: 20, color: t.muted),
                  const SizedBox(width: 8),
                  Text(
                    trf('rows ({0})', <String>['$rows']),
                    style: ts(context, size: 12, weight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(tr('walls and openings'), style: ts(context, size: 11, color: t.muted)),
                  const SizedBox(width: 12),
                ],
              ),
            ),
          ),
          if (_sheetOpen)
            SizedBox(
              height: math.min(MediaQuery.sizeOf(context).height * 0.42, 340),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: <Widget>[
                  if (src.walls.isNotEmpty) _section(t, tr('Walls')),
                  for (final PlanWall w in src.walls) _wallRow(t, w),
                  if (src.openings.isNotEmpty) _section(t, tr('Openings')),
                  for (final PlanOpening o in src.openings) _openingRow(t, o),
                  if (src.hanging.isNotEmpty) _section(t, tr('not drawn')),
                  for (final PlanHanging h in src.hanging)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '${h.id}: ${_reason(h)}',
                        style: ts(context, size: 11, color: t.rose),
                      ),
                    ),
                  if (rows == 0)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        tr('draw a wall on the canvas and its row appears here'),
                        style: ts(context, size: 12, color: t.muted),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _section(AppTokens t, String title) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 4),
    child: Text(
      title.toUpperCase(),
      style: ts(context, size: 10, weight: FontWeight.w700, color: t.muted, spacing: 0.6),
    ),
  );

  Widget _wallRow(AppTokens t, PlanWall w) {
    final Map<String, dynamic> row = <String, dynamic>{
      'x0': w.a.dx,
      'y0': w.a.dy,
      'x1': w.b.dx,
      'y1': w.b.dy,
      't': (w.thicknessM * 1000).round(),
      'h': (w.heightM * 1000).round(),
    };
    return _rowCard(
      t,
      title: w.id,
      subtitle: '${lengthText(w.lengthM)} m${w.designed ? '' : ' · ${tr('drawn, not designed')}'}',
      fields: <(String, String)>[
        ('x0', tr('X0 (m)')),
        ('y0', tr('Y0 (m)')),
        ('x1', tr('X1 (m)')),
        ('y1', tr('Y1 (m)')),
        ('t', tr('t (mm)')),
        ('h', tr('h (mm)')),
      ],
      row: row,
      id: w.id,
      opening: false,
    );
  }

  Widget _openingRow(AppTokens t, PlanOpening o) {
    final Map<String, dynamic> row = <String, dynamic>{
      'from': o.fromM,
      'width': o.widthM,
      'height': o.heightM,
      'sill': o.sillM,
    };
    return _rowCard(
      t,
      title: o.id,
      subtitle: '${o.wallId} · ${tr('in the wall')}',
      fields: <(String, String)>[
        ('from', tr('from (m)')),
        ('width', tr('width (m)')),
        ('height', tr('height (m)')),
        ('sill', tr('sill (m)')),
      ],
      row: row,
      id: o.id,
      opening: true,
    );
  }

  Widget _rowCard(
    AppTokens t, {
    required String title,
    required String subtitle,
    required List<(String, String)> fields,
    required Map<String, dynamic> row,
    required String id,
    required bool opening,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(title, style: ts(context, size: 12, weight: FontWeight.w700)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context, size: 10, color: t.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final (String key, String label) in fields)
                SizedBox(
                  width: 78,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(label, style: ts(context, size: 9, color: t.faint)),
                      SizedBox(
                        height: 30,
                        child: TextField(
                          controller: _controller('$id:$key', _fmt(row[key])),
                          style: ts(context, size: 12, tnum: true),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                            filled: true,
                            fillColor: t.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(6),
                              borderSide: BorderSide(color: t.border),
                            ),
                          ),
                          onChanged: (String v) => _write(id, key, v, opening: opening),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
