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

import '../engine/design/model/member_keys.dart';
import 'dart:async';
import '../engine/input/dimensions.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../dxf/column_plan_dxf.dart';
import '../engine/design/column/column_engine.dart';
import '../engine/design/loads/beam_loads.dart';
import '../engine/design/schedule/bar_schedules.dart';
import '../engine/input/tools/bar_schedule.dart';
import '../engine/design/column/columns_config_of.dart';
import '../engine/design/model/building_model.dart';
import '../engine/input/project/project.dart';
import '../engine/input/project/project_inputs.dart';
import '../painters/column_section_painter.dart';
import '../widgets/beam_section_drawing.dart';
import '../l10n/l10n.dart';
import '../plan_editor/member_sections.dart';
import '../plan_editor/plan_canvas.dart';
import '../plan_editor/plan_geometry.dart';
import '../plan_editor/plan_source.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/bidi_text.dart';
import '../engine/input/tools/number_input.dart';

/// A number off a row, and 0 for anything that is not one. A row is JSON that a
/// person or an older version of the app wrote, so it can hold a string, a null
/// or nothing at all; a missing coordinate must not crash the page that reads it.
double _num(Object? v) {
  if (v is num) {
    final double d = v.toDouble();
    return d.isFinite ? d : 0;
  }
  if (v is String) return parseFinite(v) ?? 0;
  return 0;
}

class PlanEditorScreen extends StatefulWidget {
  const PlanEditorScreen({super.key});

  /// A throw in a test, so the page's guard is proven to catch and say so.
  /// A guard nobody has seen fire is a guard nobody has tested.
  @visibleForTesting
  static void Function()? debugThrowOnBuild;

  @override
  State<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

/// The first frame of a stack that names a file of this app, as
/// `file:line`. The whole trace goes to the bar only when nothing matches.
String planFaultFrame(StackTrace s) {
  final RegExp where = RegExp(r'([^()\s]+\.dart:\d+(?::\d+)?)');
  for (final String line in s.toString().split('\n')) {
    if (line.contains('dart:async') || line.contains('dart:ui')) continue;
    final RegExpMatch? m = where.firstMatch(line);
    if (m != null) return m.group(1)!;
  }
  return s.toString().split('\n').first;
}

String planFaultText(String where, Object e, StackTrace s) =>
    '$where: $e  (${planFaultFrame(s)})';

class _PlanEditorScreenState extends State<PlanEditorScreen> {
  final GlobalKey<PlanCanvasState> _canvas = GlobalKey<PlanCanvasState>();

  /// The last thing that went wrong on this page, in the words of the throw.
  ///
  /// The page went silent on his phone: the preview drew, the finger lifted,
  /// and nothing was said - no wall, no message, no second try. A page that
  /// fails without a word costs him the drawing and costs us the reason, so a
  /// throw here lands in a red bar over the sheet with the file and line it
  /// came from, and stays until he closes it.
  String? _fault;

  /// True once the grid was taken from the drawing, so the sheet says so: a
  /// page that fills in an input he never typed has to say it out loud.
  bool _gridFromPlan = false;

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

  /// The desk or chair he held his finger on.
  String? _selectedItem;

  /// The column tool: out, a tap on a crossing says whether a column stands
  /// there. The project keeps the answer, so the plan, the 3D and the engine
  /// all read one list.
  /// A copy of the selected wall is in the hand, and the next tap on the sheet
  /// says where it goes. One copy per pick: a mode that stays on after the copy
  /// is a mode he has to find his way out of.
  bool _copying = false;
  String? _copySource;

  /// The eraser is in the hand. One tap on a wall or a piece deletes it, the
  /// way AutoCAD's erase works: no select first, no dialog. Undo is on the bar
  /// and every erase is remembered, so a wrong tap costs one press.
  bool _erasing = false;

  bool _columnTool = false;

  /// The library tool in the hand: a door, a window, or a piece of furniture.
  /// The tap places it, the way the column tool places a column, and the tool
  /// stays in the hand so the next tap places the next one.
  String? _openingTool;
  String? _itemTool;

  /// The beam tool: out, a tap on a span says whether it carries a beam. The
  /// project keeps the answer in `model.beams`, so the plan, the 3D and the
  /// quantities read one list.
  bool _beamTool = false;

  /// The structural member he held his finger on, named the way the 3D names
  /// it: `col:i,j`, `beam:x:i,j`, `beam:y:i,j`. The plan and the 3D make the
  /// same key from the model, so neither has to know what the other selected.
  String? _selectedMember;

  /// The column design the open member's section is drawn from. Null until a
  /// member is opened, and null when the project does not hold the grades: a
  /// section drawn on a default grade is a section nobody designed.
  ColumnsDesign? _memberDesign;

  /// What each column carries, kN, by the model's own key `col:i,j`, filled
  /// from the same design the member card reads. Empty until a design runs.
  final Map<String, double> _columnLoads = <String, double>{};

  /// Why the drawing has no reactions, in words: the grades the design needs,
  /// or the beam the frame is short of. Null when there is nothing to explain.
  String? _columnLoadsNote;

  /// The model the kept design was run on. A different instance is a different
  /// building, and the design is run again.
  BuildingModel? _designModel;

  /// The building's column design, run once for the whole page.
  ///
  /// It is one solve, kept: the card that opens a column reads its section from
  /// it, the plan writes each column's reaction from it, and a page that ran it
  /// twice would show a drawing and a card that came from two different
  /// designs. Null when the project does not hold the grades - a design on a
  /// default grade is a design nobody asked for, and the drawing then says the
  /// reactions are not computed rather than writing a zero.
  ColumnsDesign? _designOf(AppState app, BuildingModel? m) {
    // The design is kept against the model it was run on. A beam taken off the
    // drawing makes a new model, and a design kept from the one before it would
    // leave the old reactions on the sheet - numbers that belong to a building
    // the engineer has just changed.
    if (_memberDesign != null && identical(_designModel, m)) return _memberDesign;
    _columnLoads.clear();
    _columnLoadsNote = null;
    _memberDesign = null;
    _designModel = m;
    if (m == null || app.project == null) return null;
    final ProjectInputs inputs = ProjectInputs(
      project: app.project,
      beamWidthMm: (m.beamWidthM > 0 ? m.beamWidthM : 0.25) * 1000,
      columnLeastDimensionMm: (m.columnSideM > 0 ? m.columnSideM : 0.3) * 1000,
    );
    final MaterialsReadiness grades = materialsReadiness(inputs);
    final ColumnsConfig c = columnsConfigOf(
      model: m,
      project: app.project,
      fcu: grades.fcu,
      fy: grades.fy,
    );
    if (c.missing.isNotEmpty) {
      _columnLoadsNote = tr(
        'column reactions need a column design, and the project holds no grades',
      );
      return null;
    }
    // The design the state owns, not one built here. This line ran the column
    // engine on the UI thread for every member: 5 s on a project whose grades
    // are present, in a frame, for reactions the app had already designed. The
    // state designs once per model revision and off the main isolate, and this
    // reads the design the columns page shows. While it is in flight there are
    // no reactions to read, and the note says so in the app's own sentence.
    final ColumnsDesign? d = app.columnsDesignFor(c);
    if (d == null) {
      _columnLoadsNote = tr(
        'the columns are being designed; the page fills itself when the run finishes',
      );
      return null;
    }
    _memberDesign = d;
    for (final ColumnLocation l in d.locations) {
      _columnLoads[columnKeyOf(l.xIndex, l.yIndex)] = l.reactionKN;
    }
    // A column the frame never reached has no reaction, and the reason is the
    // frame: the beam that would have carried the load into it is not there.
    if (d.unanalysed.isNotEmpty) {
      _columnLoadsNote = tr(
        'the frame is missing a beam, and a column reaction needs a whole frame',
      );
    }
    return d;
  }

  /// The beam design of the line whose span is open, kept so the card does not
  /// re-solve the line on every frame.
  final Map<String, BeamLineDesign> _lineDesigns = <String, BeamLineDesign>{};

  /// Whether a wall being drawn is held square to the one it starts from.
  ///
  /// On by default, because a plan is made of right angles and a wall that is
  /// 1.5 degrees off square is a mistake nobody can see. Off, the wall follows
  /// the finger and the angle is what it is - a balcony, a stair, a site that is
  /// not a rectangle. Without this switch there was no way to draw an angle at
  /// all: the snap took every wall to 0/90/180/270 and the angle the chip
  /// printed was always one of four.
  /// The snaps, each one its own switch. A snap that cannot be turned off is a
  /// prison: every one of them is on the menu with its state in the tick, and
  /// the canvas is handed exactly what the menu shows.
  SnapSettings _snaps = const SnapSettings();

  /// The pen is up: the sheet's badge says so, and the bar's own line stops
  /// saying it. Two copies of one instruction on a 360 px phone are two
  /// unreadable copies, and the badge is the one on the sheet he is drawing on.
  bool _penArmed = false;

  /// The sections strip: a legend, so it is off until he asks for it. On the
  /// drawing it covered grid line 4 and the 5.00 span beside it.
  bool _showSections = false;

  /// A drag that draws is running: the empty sheet's line steps aside.
  bool _drawing = false;

  /// The hand: a drag moves the sheet and nothing is drawn. Not saved with the
  /// project and not kept across a page open - a mode he cannot see the state of
  /// is a page that "stopped drawing".
  bool _hand = false;

  /// True while the measuring tool is out.
  bool _measuring = false;

  /// True while the angle tool is out: two taps, two walls, and the angle
  /// between them. The two tools are exclusive - both take the tap, and a tap
  /// that means two things means nothing.
  bool _angleMode = false;

  /// True while the trim tool is out: the held wall is the boundary, and the
  /// next tap names the wall to cut back to it.
  bool _trimming = false;

  /// True while the extend tool is out: the same boundary, and the next tap
  /// names the wall to grow until it reaches it.
  bool _extending = false;

  /// The distance typed in the offset dialog. It lives here and not inside the
  /// dialog because the dialog is gone before its closing animation ends, and a
  /// controller disposed while its field is still on screen is a field reading a
  /// dead object.
  final TextEditingController _offsetDistance = TextEditingController(text: '0.20');

  /// The library: what a new piece of furniture is, in metres. A door and a
  /// window are not in this list - they are openings cut in a wall, and the only
  /// thing that makes them is a row in `walls`/`openings`.
  /// Kind, the prefix of its name, and its two sides in metres: across the
  /// front, and along it. Nothing here is structural and nothing here is
  /// counted: a piece of furniture carries no load, makes no quantity and is
  /// checked by nothing. A rug is not in the list - it is neither a structural
  /// nor an architectural element, and it fills the plan with ink that means
  /// nothing.
  static const Map<String, (String, double, double)> _furniture =
      <String, (String, double, double)>{
        'desk': ('D', 1.4, 0.7),
        'chair': ('C', 0.5, 0.5),
        'bed': ('B', 1.6, 2.0),
        'sofa': ('S', 2.0, 0.9),
        'wardrobe': ('WR', 1.2, 0.6),
        'table': ('T', 1.6, 0.9),
        'counter': ('CN', 2.4, 0.6),
        'sink': ('K', 0.8, 0.6),
        'wc': ('WC', 0.4, 0.7),
        'bathtub': ('BT', 1.7, 0.75),
      };

  /// The dictionary key of a kind: `wc` is not a word any translator should see
  /// shouted, and the key table is where a word belongs. It lives in
  /// `plan_source.dart` because the canvas prints the same word the sheet does.

  /// Bumped whenever the sheet opens or closes, so the drawing is fitted to the
  /// space it has now: a wall that was on screen before the sheet opened must not
  /// end up under it.

  @override
  void dispose() {
    _debounce?.cancel();
    for (final TextEditingController c in _fields.values) {
      c.dispose();
    }
    _offsetDistance.dispose();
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

  /// One entry per edit, each holding how to put that edit back.
  ///
  /// It is a stack of the undo itself rather than a stack of wall rows: an
  /// opening, a piece of furniture and a column each live under a different
  /// module and key, and an undo that always wrote the walls back put a row of
  /// furniture into the walls the first time a chair was deleted.
  final List<void Function()> _undoes = <void Function()>[];

  void _remember(
    List<Map<String, dynamic>> rows, {
    String module = kWallModule,
    String key = kWallRowsKey,
  }) {
    final List<Map<String, dynamic>> copy = _snapshot(rows);
    _undoes.add(() {
      context.app.writeValue(module, key, copy);
    });
    if (_undoes.length > 30) _undoes.removeAt(0);
  }

  /// A structural edit, undone by putting back what the project held before it.
  void _rememberStructure(String key, Object? before) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    _undoes.add(() {
      if (before == null) {
        // The key was not in the project at all, and putting it back as an
        // empty list would be a different building: no columns is not the same
        // as every crossing, and no spans removed is not the same as a list.
        p.clear('model', key);
        app.valueRevision.value++;
        app.saveProject();
      } else {
        app.writeValue('model', key, before);
      }
    });
    if (_undoes.length > 30) _undoes.removeAt(0);
  }

  /// Put the project back the way it was before the last edit.
  void _undo() {
    if (_undoes.isEmpty) return;
    final void Function() put = _undoes.removeLast();
    // The closure writes the project and returns nothing: an undo that handed
    // setState a Future would be the page saying it is done before it is.
    setState(() {
      put();
    });
  }

  void _drawWall(Offset a, Offset b) {
    try {
      _drawWallNow(a, b);
    } catch (e, s) {
      _faulted('drawWall', e, s);
    }
  }

  /// The grid the drawing would give, and what that would do to the grid the
  /// model already has - worked out without writing anything.
  ///
  /// The lines the drawing gives are its own: an axis-aligned wall runs between
  /// two x lines and sits on a y line, or the other way round. A line the model
  /// has and the drawing does not is **kept**: a line he removed from the plan
  /// may be a line the design still stands on, and deleting a grid line
  /// silently is deleting work.
  ({List<double> xs, List<double> ys, List<double> keptX, List<double> keptY}) _gridPlan(Project p) {
    final Set<double> dx = <double>{};
    final Set<double> dy = <double>{};
    for (final Map<String, dynamic> r in wallRows(p)) {
      double? n(String k) => r[k] is num ? finiteNum(r[k] as num) : parseFinite('${r[k]}');
      final double? x0 = n('x0'), x1 = n('x1'), y0 = n('y0'), y1 = n('y1');
      if (x0 == null || x1 == null || y0 == null || y1 == null) continue;
      if ((y1 - y0).abs() < 0.001) {
        dx.add(x0);
        dx.add(x1);
        dy.add(y0);
      } else if ((x1 - x0).abs() < 0.001) {
        dy.add(y0);
        dy.add(y1);
        dx.add(x0);
      }
    }
    final List<double> xs = dx.toList()..sort();
    final List<double> ys = dy.toList()..sort();
    final List<double> mx = _modelLines(p, 'xSpans', 'gridOriginX');
    final List<double> my = _modelLines(p, 'ySpans', 'gridOriginY');
    bool near(List<double> l, double v) => l.any((double e) => (e - v).abs() < 0.02);
    return (
      xs: <double>[...xs, for (final double v in mx) if (!near(xs, v)) v]..sort(),
      ys: <double>[...ys, for (final double v in my) if (!near(ys, v)) v]..sort(),
      keptX: <double>[for (final double v in mx) if (!near(xs, v)) v],
      keptY: <double>[for (final double v in my) if (!near(ys, v)) v],
    );
  }

  /// The grid lines the model already holds, as absolute positions.
  List<double> _modelLines(Project p, String spansKey, String originKey) {
    final List<double> spans = p.numbers('model', spansKey, const <double>[]);
    if (spans.isEmpty) return <double>[];
    final double origin = p.maybeNumber('plan', originKey) ?? 0;
    final List<double> out = <double>[origin];
    double at = origin;
    for (final double s in spans) {
      at += s;
      out.add(at);
    }
    return out;
  }

  /// The grid from the drawing, on his word: it says what it will do first.
  Future<void> _generateGridFromDrawing() async {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final ({List<double> xs, List<double> ys, List<double> keptX, List<double> keptY}) plan =
        _gridPlan(p);
    if (plan.xs.length < 2 || plan.ys.length < 2) {
      setState(() => _fault = tr('the drawing has no grid in it yet: draw two walls that cross'));
      return;
    }
    final int crossings = plan.xs.length * plan.ys.length;
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: Text(tr('Generate the grid from the drawing')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(trf('the drawing gives {0} lines one way and {1} the other, and {2} crossings',
                <String>['${plan.xs.length}', '${plan.ys.length}', '$crossings'])),
            if (plan.keptX.isNotEmpty || plan.keptY.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Text(tr('these lines are in the model and not in the drawing, and they stay'),
                  style: TextStyle(color: Theme.of(c).colorScheme.error)),
              Text(<String>[
                for (final double v in plan.keptX) 'X ${lengthText(v)}',
                for (final double v in plan.keptY) 'Y ${lengthText(v)}',
              ].join(' · ')),
            ],
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Cancel'))),
          OutlinedButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('Generate'))),
        ],
      ),
    );
    if (go != true) return;
    app.writeValue('model', 'xSpans', _spansOf(plan.xs.toSet()));
    app.writeValue('model', 'ySpans', _spansOf(plan.ys.toSet()));
    app.writeValue('plan', 'gridOriginX', plan.xs.first);
    app.writeValue('plan', 'gridOriginY', plan.ys.first);
    setState(() => _gridFromPlan = true);
  }

  /// The distances between the lines he drew, in order. A gap of nothing is not
  /// a span: two walls on the same line are one line.
  List<double> _spansOf(Set<double> at) {
    final List<double> lines = at.toList()..sort();
    final List<double> spans = <double>[];
    for (int i = 1; i < lines.length; i++) {
      final double d = lines[i] - lines[i - 1];
      if (d > 0.05) spans.add(double.parse(d.toStringAsFixed(3)));
    }
    return spans;
  }

  void _drawWallNow(Offset a, Offset b) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) {
      // A wall with no project to put it in: the sheet still draws, so this
      // used to return without a word and look like a page that cannot draw.
      setState(() => _fault = tr('No project open'));
      return;
    }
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
    //
    // The grid is NOT taken from the drawing here. It used to be, on every
    // wall, and that is a model changing under him while he draws: the grid is
    // generated when he asks for it, on a screen that says what it will do.
    setState(() {});
  }

  /// A door or a window: an opening in the wall he selected, in the middle of it.
  ///
  /// It is a row in `walls`/`openings` and nothing else, so the wall carries it:
  /// move the wall and the door moves, shorten it past the door and the door
  /// falls outside and says so - the same rule the openings screen applies.
  void _addOpening({required double widthM, required double heightM, required double sillM, required String kind}) {
    final String? wallId = _selected;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    if (wallId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('hold a wall first: a door is cut in a wall'))),
      );
      return;
    }
    final PlanSource src = planSourceOf(p);
    PlanWall? wall;
    for (final PlanWall w in src.walls) {
      if (w.id == wallId) wall = w;
    }
    final PlanWall? found = wall;
    if (wall == null) return;
    if (wall.lengthM < widthM) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(trf('the wall is {0} m and the opening is {1} m', <String>[lengthText(wall.lengthM), lengthText(widthM)]))),
      );
      return;
    }
    final List<Map<String, dynamic>> rows = openingRows(p);
    final String id = 'O${rows.length + 1}';
    final double from = (wall.lengthM - widthM) / 2;
    _remember(wallRows(p), key: kOpeningRowsKey);
    app.writeValue(
      kWallModule,
      kOpeningRowsKey,
      <Map<String, dynamic>>[
        ...rows,
        <String, dynamic>{
          'id': id,
          'wallId': wallId,
          'from': from,
          'width': widthM,
          'height': heightM,
          'sill': sillM,
          'kind': kind,
        },
      ],
    );
    setState(() {});
  }

  /// A desk or a chair, at the middle of what he is looking at. It is a row in
  /// `plan`/`items`, and no engine reads that key: furniture carries no load and
  /// is counted in nothing.
  /// A door or a window, cut where he tapped the wall.
  ///
  /// The tap already says which wall and where along it, so the tool needs
  /// nothing held first: the opening lands under the finger, clamped so it
  /// fits between the wall's two ends, and the row is the one the walls screen
  /// prints and the 3D cuts.
  void _placeOpening(String wallId, double alongM) {
    final String kind = _openingTool ?? 'door';
    final double widthM = kind == 'window' ? 1.2 : 0.9;
    final double heightM = kind == 'window' ? 1.4 : 2.1;
    final double sillM = kind == 'window' ? 0.9 : 0;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    PlanWall? wall;
    for (final PlanWall w in planSourceOf(p).walls) {
      if (w.id == wallId) wall = w;
    }
    if (wall == null) return;
    final double len = wall.lengthM;
    if (len < widthM) {
      setState(() => _fault = trf('the wall is {0} m and the opening is {1} m',
          <String>[lengthText(len), lengthText(widthM)]));
      return;
    }
    final List<Map<String, dynamic>> rows = openingRows(p);
    final double from = (alongM - widthM / 2).clamp(0.0, len - widthM);
    _remember(wallRows(p), key: kOpeningRowsKey);
    app.writeValue(
      kWallModule,
      kOpeningRowsKey,
      <Map<String, dynamic>>[
        ...rows,
        <String, dynamic>{
          'id': 'O${rows.length + 1}',
          'wallId': wallId,
          'from': double.parse(from.toStringAsFixed(3)),
          'width': widthM,
          'height': heightM,
          'sill': sillM,
          'kind': kind,
        },
      ],
    );
    setState(() {});
  }

  /// Furniture stands against a wall, not inside it.
  ///
  /// A tap that lands in a wall's body puts the piece on the face he touched it
  /// from, by its own half-depth along the wall's normal: a chair against a wall
  /// is a room, the same chair 30 cm inside the wall is a mistake. The overlap
  /// guard is left exactly as it is - a piece dragged into the wall by hand
  /// still goes red, because that is the mistake the guard is there for.
  Offset _againstWall(Offset at, double wM, double dM) {
    final Project? p = context.app.project;
    if (p == null) return at;
    for (final PlanWall w in planSourceOf(p).walls) {
      final double len = w.lengthM;
      if (len < 1e-9) continue;
      final Offset dir = (w.b - w.a) / len;
      final Offset nrm = Offset(-dir.dy, dir.dx);
      final double half = w.thicknessM / 2;
      final Offset d = at - w.a;
      final double along = (d.dx * dir.dx + d.dy * dir.dy).clamp(0.0, len);
      final double across = d.dx * nrm.dx + d.dy * nrm.dy;
      // How far the piece reaches along the wall's normal, in its own frame: a
      // chair facing a horizontal wall stands on its depth, the same chair
      // against a side wall on its width.
      final double ext = nrm.dx.abs() * wM / 2 + nrm.dy.abs() * dM / 2;
      if (across.abs() >= half + ext) continue;
      if (along < -ext || along > len + ext) continue;
      final double side = across.abs() < 1e-6 ? 1 : across.sign;
      return w.a + dir * along + nrm * (side * (half + ext));
    }
    return at;
  }

  /// A distance he measured between two points is written to the project, so it
  /// is still on the sheet after the tool goes away and after the project is
  /// closed and opened. A reading that dies with the tool is not a measurement
  /// he can show anyone.
  void _measureDone(Offset a, Offset b) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = measureRows(p);
    _remember(rows, module: kPlanModule, key: kMeasureRowsKey);
    app.writeValue(
      kPlanModule,
      kMeasureRowsKey,
      <Map<String, dynamic>>[
        ...rows,
        <String, dynamic>{
          'id': 'M${rows.length + 1}',
          'ax': double.parse(a.dx.toStringAsFixed(3)),
          'ay': double.parse(a.dy.toStringAsFixed(3)),
          'bx': double.parse(b.dx.toStringAsFixed(3)),
          'by': double.parse(b.dy.toStringAsFixed(3)),
        },
      ],
    );
    setState(() {});
  }

  /// The eraser took a door or a window: its row goes, and the wall it was cut
  /// in stays whole. A hole is a thing on the sheet, so the eraser takes it the
  /// way it takes a chair.
  void _eraseOpening(String id) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = openingRows(p);
    if (!rows.any((Map<String, dynamic> r) => '${r['id']}' == id)) return;
    _remember(rows, key: kOpeningRowsKey);
    app.writeValue(kWallModule, kOpeningRowsKey,
        <Map<String, dynamic>>[for (final Map<String, dynamic> r in rows) if ('${r['id']}' != id) r]);
    setState(() {});
  }

  /// A saved measurement goes: the eraser took its line, or a tap on its number
  /// took it. One model for him - the eraser removes what is on the sheet - and
  /// one shortcut, because the number is the thing in his way.
  void _measureErased(int index) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = measureRows(p);
    if (index < 0 || index >= rows.length) return;
    _remember(rows, module: kPlanModule, key: kMeasureRowsKey);
    final List<Map<String, dynamic>> left = <Map<String, dynamic>>[...rows]..removeAt(index);
    app.writeValue(kPlanModule, kMeasureRowsKey, left);
    setState(() {});
  }

  /// A piece of furniture, where he tapped.
  void _placeItem(Offset at) {
    final String? kind = _itemTool;
    if (kind == null) return;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final (String prefix, double w, double d) = _furniture[kind] ?? ('X', 0.6, 0.6);
    final List<Map<String, dynamic>> rows = itemRows(p);
    _remember(rows, module: kPlanModule, key: kItemRowsKey);
    app.writeValue(
      kPlanModule,
      kItemRowsKey,
      withItemRow(rows,
          itemRow(id: nextItemId(rows, prefix), kind: kind, at: _againstWall(at, w, d), wM: w, dM: d)),
    );
    setState(() {});
  }

  void _addItem(String kind) {    final (String prefix, double w, double d) = _furniture[kind] ?? ('X', 0.6, 0.6);
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = itemRows(p);
    final Offset at = _canvas.currentState?.centre ?? Offset.zero;
    app.writeValue(
      kPlanModule,
      kItemRowsKey,
      withItemRow(rows, itemRow(id: nextItemId(rows, prefix), kind: kind, at: at, wM: w, dM: d)),
    );
    setState(() {});
  }

  /// A whole room in one press: four walls, and a door in the wall he walks in
  /// through.
  ///
  /// 4.00 by 3.50 m - a bedroom - centred on what he is looking at. It is four
  /// rows in `walls` the moment it lands, the same rows the walls screen prints
  /// and the 3D builds, so it can be pulled about straight afterwards. A room
  /// with no way in is a room nobody can use, so the door is cut in the first
  /// wall, 0.80 m from its start.
  void _addRoom() {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final Offset at = _canvas.currentState?.centre ?? Offset.zero;
    const double w = 4.00, d = 3.50;
    final Offset o = Offset(at.dx - w / 2, at.dy - d / 2);
    final Offset c2 = o + const Offset(w, 0);
    final Offset c3 = o + const Offset(w, d);
    final Offset c4 = o + const Offset(0, d);
    final List<Map<String, dynamic>> rows = wallRows(p);
    final List<Map<String, dynamic>> made = <Map<String, dynamic>>[];
    for (final (Offset from, Offset to) in <(Offset, Offset)>[
      (o, c2),
      (c2, c3),
      (c3, c4),
      (c4, o),
    ]) {
      made.add(
        wallRow(
          id: nextWallId(<Map<String, dynamic>>[...rows, ...made]),
          a: from,
          b: to,
          heightMm: _storeyMm,
        ),
      );
    }
    _remember(rows);
    app.writeValue(kWallModule, kWallRowsKey, <Map<String, dynamic>>[...rows, ...made]);
    // A room is four walls, and the spans between them are the grid the columns
    // and the beams need - but the grid is generated when he asks for it, not
    // under his hand: a model that changes while he draws is a model nobody can
    // explain afterwards.
    final List<Map<String, dynamic>> openings = openingRows(p);
    app.writeValue(
      kWallModule,
      kOpeningRowsKey,
      <Map<String, dynamic>>[
        ...openings,
        <String, dynamic>{
          'id': 'O${openings.length + 1}',
          'wallId': made.first['id'],
          'from': 0.80,
          'width': 0.90,
          'height': 2.10,
          'sill': 0,
          'kind': 'door',
        },
      ],
    );
    setState(() {});
  }

  /// Turns the selected piece by [deg] degrees. A desk is not always along the
  /// wall it stands beside.
  void _turnItem(double deg) {
    final String? id = _selectedItem;
    final Project? p = context.app.project;
    if (id == null || p == null) return;
    final List<Map<String, dynamic>> rows = itemRows(p);
    final int i = rows.indexWhere((Map<String, dynamic> r) => '${r['id']}' == id);
    if (i < 0) return;
    final Map<String, dynamic> row = Map<String, dynamic>.from(rows[i]);
    final double a = (row['angle'] is num ? (row['angle'] as num).toDouble() : 0) + deg;
    row['angle'] = ((a % 360) + 360) % 360;
    _remember(itemRows(p), module: kPlanModule, key: kItemRowsKey);
    rows[i] = row;
    context.app.writeValue(kPlanModule, kItemRowsKey, rows);
    setState(() {});
  }

  /// A tap while a copy is in the hand: the wall is written where the finger
  /// landed, and the new wall is what the page then holds.
  void _placeCopy(Offset at) {
    final String? source = _copySource;
    final Project? p = context.app.project;
    if (source == null || p == null) {
      setState(() => _copying = false);
      return;
    }
    final List<Map<String, dynamic>> rows = wallRows(p);
    final Map<String, dynamic>? copy = wallCopyRow(rows, source, at);
    if (copy == null) {
      setState(() => _copying = false);
      return;
    }
    _remember(rows);
    context.app.writeValue(kWallModule, kWallRowsKey, withWallRow(rows, copy));
    setState(() {
      _copying = false;
      _copySource = null;
      _selected = '${copy['id']}';
    });
  }

  /// The eraser took a wall: the row goes, and undo puts it back.
  void _eraseWall(String id) {
    final Project? p = context.app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = wallRows(p);
    if (!rows.any((Map<String, dynamic> r) => '${r['id']}' == id)) return;
    _remember(rows);
    context.app.writeValue(kWallModule, kWallRowsKey, withoutWallRow(rows, id));
    setState(() {
      if (_selected == id) _selected = null;
    });
  }

  /// The eraser took a piece of furniture.
  void _eraseItem(String id) {
    final Project? p = context.app.project;
    if (p == null) return;
    _remember(itemRows(p), module: kPlanModule, key: kItemRowsKey);
    context.app.writeValue(kPlanModule, kItemRowsKey, withoutItemRow(itemRows(p), id));
    setState(() {
      if (_selectedItem == id) _selectedItem = null;
    });
  }

  void _deleteItem() {
    final String? id = _selectedItem;
    final Project? p = context.app.project;
    if (id == null || p == null) return;
    _remember(itemRows(p), module: kPlanModule, key: kItemRowsKey);
    context.app.writeValue(kPlanModule, kItemRowsKey, withoutItemRow(itemRows(p), id));
    setState(() => _selectedItem = null);
  }

  void _moveItem(String id, Offset to) {
    final Project? p = context.app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = itemRows(p);
    final int i = rows.indexWhere((Map<String, dynamic> r) => '${r['id']}' == id);
    if (i < 0) return;
    final Map<String, dynamic> row = Map<String, dynamic>.from(rows[i]);
    row['x'] = to.dx;
    row['y'] = to.dy;
    rows[i] = row;
    context.app.writeValue(kPlanModule, kItemRowsKey, rows);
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

  /// Cut a wall back to the held wall.
  ///
  /// The cut is written to the row: the part that goes is gone from the project,
  /// not hidden on the drawing. A wall trimmed only in the view would still be
  /// whole in the quantities, on the sheet and in the DXF - three answers where
  /// there is one wall.
  ///
  /// The piece that goes is the piece he tapped. Nothing is deleted: the row is
  /// the same row with a shorter run, so its name and its openings stay, and an
  /// opening left outside the shorter wall says so the way it already does.
  void _trimToBoundary(String wallId, Offset at) {
    final String? boundaryId = _selected;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null || boundaryId == null) return;
    if (wallId == boundaryId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('this is the wall you are cutting back to: tap the wall that goes'))),
      );
      return;
    }
    final List<Map<String, dynamic>> rows = wallRows(p);
    Map<String, dynamic>? cut, edge;
    for (final Map<String, dynamic> r in rows) {
      if ('${r['id']}' == wallId) cut = r;
      if ('${r['id']}' == boundaryId) edge = r;
    }
    if (cut == null || edge == null) return;
    final ({Offset a, Offset b})? next = trimRunToBoundary(
      a: Offset(_num(cut['x0']), _num(cut['y0'])),
      b: Offset(_num(cut['x1']), _num(cut['y1'])),
      ca: Offset(_num(edge['x0']), _num(edge['y0'])),
      cb: Offset(_num(edge['x1']), _num(edge['y1'])),
      tap: at,
    );
    if (next == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('these two do not cross inside the wall, so there is nothing to cut'))),
      );
      return;
    }
    final Map<String, dynamic> row = Map<String, dynamic>.from(cut);
    row['x0'] = next.a.dx;
    row['y0'] = next.a.dy;
    row['x1'] = next.b.dx;
    row['y1'] = next.b.dy;
    _remember(rows);
    app.writeValue(kWallModule, kWallRowsKey, withWallRow(rows, row));
    setState(() => _trimming = false);
  }

  /// Grow a wall until it reaches the held wall.
  ///
  /// It is trim the other way round, so it refuses the same things and one more:
  /// the length only ever grows at the end he tapped. A wall made longer at the
  /// far end would be a wall he did not touch getting a new length, and a length
  /// nobody asked for is a length nobody checked.
  void _extendToBoundary(String wallId, Offset at) {
    final String? boundaryId = _selected;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null || boundaryId == null) return;
    if (wallId == boundaryId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('this is the wall it grows to: tap the wall that is too short'))),
      );
      return;
    }
    final List<Map<String, dynamic>> rows = wallRows(p);
    Map<String, dynamic>? grow, edge;
    for (final Map<String, dynamic> r in rows) {
      if ('${r['id']}' == wallId) grow = r;
      if ('${r['id']}' == boundaryId) edge = r;
    }
    if (grow == null || edge == null) return;
    final ({Offset a, Offset b})? next = extendRunToBoundary(
      a: Offset(_num(grow['x0']), _num(grow['y0'])),
      b: Offset(_num(grow['x1']), _num(grow['y1'])),
      ca: Offset(_num(edge['x0']), _num(edge['y0'])),
      cb: Offset(_num(edge['x1']), _num(edge['y1'])),
      tap: at,
    );
    if (next == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('it does not reach the held wall even if it grows, so nothing changed'))),
      );
      return;
    }
    final Map<String, dynamic> row = Map<String, dynamic>.from(grow);
    row['x0'] = next.a.dx;
    row['y0'] = next.a.dy;
    row['x1'] = next.b.dx;
    row['y1'] = next.b.dy;
    _remember(rows);
    app.writeValue(kWallModule, kWallRowsKey, withWallRow(rows, row));
    setState(() => _extending = false);
  }

  /// A second wall beside the one he selected, [distanceM] away on one side.
  ///
  /// It is a new row, not a moved one: the wall he has keeps its name, its
  /// openings and its steel, and the wall beside it is a wall the project knows
  /// nothing else about yet. An opening is measured along the wall it was cut
  /// in, so the copy starts empty - a door that appeared in a wall nobody cut it
  /// in would be a door the drawing made up.
  ///
  /// The distance is asked for, not assumed: 200 mm is the usual partition, but
  /// an offset that quietly picked its own distance would be a wall he did not
  /// design.
  Future<void> _offsetSelected() async {
    final String? id = _selected;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('hold a wall first: an offset is drawn beside it'))),
      );
      return;
    }
    final List<Map<String, dynamic>> rows = wallRows(p);
    final int i = rows.indexWhere((Map<String, dynamic> r) => '${r['id']}' == id);
    if (i < 0) return;
    final Map<String, dynamic> from = rows[i];

    final TextEditingController dist = _offsetDistance..text = '0.20';
    final (double, bool)? pick = await showDialog<(double, bool)>(
      context: context,
      builder: (BuildContext c) {
        String? bad;
        return StatefulBuilder(
          builder: (BuildContext c, StateSetter setSheet) {
            (double, bool)? read(bool left) {
              final double? d = parseFinite(dist.text.trim().replaceAll(',', '.'));
              if (d == null || d <= 0) {
                setSheet(() => bad = tr('the distance must be a number above zero'));
                return null;
              }
              return (d, left);
            }

            return AlertDialog(
              title: Text(trf('offset {0} beside itself', <String>[id])),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    controller: dist,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: tr('distance in metres'),
                      errorText: bad,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () {
                      final (double, bool)? v = read(true);
                      if (v != null) Navigator.of(c).pop(v);
                    },
                    child: Text(tr('Offset to the left')),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton(
                    onPressed: () {
                      final (double, bool)? v = read(false);
                      if (v != null) Navigator.of(c).pop(v);
                    },
                    child: Text(tr('Offset to the right')),
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(tr('Cancel'))),
              ],
            );
          },
        );
      },
    );
    if (pick == null || !mounted) return;

    final (Offset a, Offset b) = offsetRun(
      Offset(_num(from['x0']), _num(from['y0'])),
      Offset(_num(from['x1']), _num(from['y1'])),
      pick.$1,
      left: pick.$2,
    );
    _remember(rows);
    app.writeValue(
      kWallModule,
      kWallRowsKey,
      withWallRow(
        rows,
        wallRow(
          id: nextWallId(rows),
          a: a,
          b: b,
          thicknessMm: _num(from['t']) > 0 ? _num(from['t']) : 250,
          heightMm: _num(from['h']) > 0 ? _num(from['h']) : _storeyMm,
          level: _num(from['level']).round(),
        ),
      ),
    );
    setState(() {});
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

  /// A wall dragged by its body: both ends move by the same step, so its
  /// length and its angle are what they were and the row keeps its own numbers.
  void _moveWall(String id, Offset a, Offset b) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> rows = wallRows(p);
    final int i = rows.indexWhere((Map<String, dynamic> r) => '${r['id']}' == id);
    if (i < 0) return;
    final Map<String, dynamic> row = Map<String, dynamic>.from(rows[i]);
    row['x0'] = a.dx;
    row['y0'] = a.dy;
    row['x1'] = b.dx;
    row['y1'] = b.dy;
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
    final double? v = parseFieldNumber(text.trim().replaceAll('٫', '.'));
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
      if (from != null) {
        _remember(from, key: opening ? kOpeningRowsKey : kWallRowsKey);
      }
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

  /// One number of a piece of furniture changed in the sheet. It is written to
  /// the item's own row, and the drawing reads the row on the next frame - the
  /// same way a wall typed in the sheet moves on the canvas.
  void _writeItem(String id, String key, String text) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final double? v = parseFieldNumber(text.trim().replaceAll('٫', '.'));
    if (v == null) return;
    final List<Map<String, dynamic>> rows = itemRows(p);
    final List<Map<String, dynamic>> next = <Map<String, dynamic>>[
      for (final Map<String, dynamic> r in rows)
        if ('${r['id']}' == id) <String, dynamic>{...r, key: v} else r,
    ];
    _typedFrom ??= _snapshot(itemRows(p));
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      final List<Map<String, dynamic>>? from = _typedFrom;
      _typedFrom = null;
      if (from != null) {
        _remember(from, module: kPlanModule, key: kItemRowsKey);
      }
      app.writeValue(kPlanModule, kItemRowsKey, next);
      if (mounted) setState(() {});
    });
  }

  String _fmt(Object? v) {
    final double? d =
        v is num ? (v.toDouble().isFinite ? v.toDouble() : null) : parseFinite('$v');
    if (d == null) return '';
    if ((d - d.roundToDouble()).abs() < 1e-9) return d.toStringAsFixed(0);
    return d.toStringAsFixed(2);
  }

  TextEditingController _controller(String key, String text) =>
      _fields.putIfAbsent(key, () => TextEditingController(text: text));


  void _faulted(String where, Object e, StackTrace s) {
    final String text = planFaultText(where, e, s);
    // ignore: avoid_print
    print('PLAN FAULT $text');
    if (!mounted) return;
    setState(() => _fault = text);
  }

  @override
  Widget build(BuildContext context) {
    try {
      PlanEditorScreen.debugThrowOnBuild?.call();
      return _build(context);
    } catch (e, s) {
      // The build itself threw: the page cannot paint, so it says so where he
      // is looking instead of leaving the last frame standing.
      // ignore: avoid_print
      print('PLAN FAULT build: $e  (${planFaultFrame(s)})');
      return _faultPage(e, s);
    }
  }

  /// The red bar: what failed, where, and a way to close it.
  /// The sheet says the grid came from the drawing. Not red: nothing is wrong,
  /// and an error colour on a thing that worked teaches him to ignore the red.
  Widget _gridBar(AppTokens t) => Container(
        key: const Key('grid-from-plan'),
        width: double.infinity,
        color: t.blue.withValues(alpha: 0.18),
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        child: Row(
          children: <Widget>[
            Icon(Icons.grid_4x4, size: 16, color: t.blue),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tr('the grid was taken from the drawing: edit it on the grid screen'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ts(context, size: 11, color: t.blue),
              ),
            ),
            SizedBox(
              width: 26,
              height: 26,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: Icon(Icons.close, size: 14, color: t.blue),
                onPressed: () => setState(() => _gridFromPlan = false),
              ),
            ),
          ],
        ),
      );

  Widget _faultBar(AppTokens t) => Container(
        key: const Key('fault-bar'),
        width: double.infinity,
        color: t.rose.withValues(alpha: 0.16),
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        child: Row(
          children: <Widget>[
            Icon(Icons.error_outline, size: 16, color: t.rose),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _fault!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: ts(context, size: 11, color: t.rose),
              ),
            ),
            SizedBox(
              width: 26,
              height: 26,
              child: IconButton(
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  minimumSize: const Size(26, 26),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.zero,
                ),
                tooltip: tr('close'),
                onPressed: () => setState(() => _fault = null),
                icon: Icon(Icons.close, size: 15, color: t.muted),
              ),
            ),
          ],
        ),
      );

  Widget _faultPage(Object e, StackTrace s) {
    final AppTokens t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.error_outline, color: t.rose, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr('the drawing page stopped'),
                        style: ts(context, size: 14, weight: FontWeight.w700, color: t.rose),
                      ),
                    ),
                    IconButton(
                      tooltip: tr('close'),
                      onPressed: () => setState(() => _fault = null),
                      icon: Icon(Icons.close, size: 18, color: t.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(planFaultText('build', e, s),
                    style: ts(context, size: 11, color: t.muted)),
                const SizedBox(height: 8),
                Text(s.toString(),
                    style: ts(context, size: 10, color: t.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? p = context.app.project;
    final PlanSource src = planSourceOf(p);
    // The column design, before the drawing is built: the plan writes each
    // column's reaction from it. Run here rather than on the first member tap
    // because the drawing is what shows the numbers, and a sheet that waits for
    // a tap to say what its columns carry is a sheet with no loads on it.
    // One building for this build: the design, the drawing and the sections
    // must be looking at the same object, or a page that says one thing and
    // draws another is a page with two buildings in it.
    final BuildingModel? model = context.app.model;
    _designOf(context.app, model);

    // The section window: the picked element's own drawing, at its own scale.
    // It is a pane of the page and not a card over the drawing - a card that
    // floats covers the plan it is describing, and the plan is what he is
    // reading. Beside it on a wide screen, below it on a phone, and the plan
    // keeps the scale it was drawn at either way.
    final bool widePage = MediaQuery.sizeOf(context).width >= 600;
    final Widget? window =
        _selectedMember == null ? null : _memberCard(t, context.app);
    // Tall enough for a beam: its drawing is a 250x500 section and the four
    // lines of numbers above it. The plan re-fits into what is left, so the
    // window can take the room it needs without hiding anything.
    const double windowHeight = 300;

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        bottom: false,
        // A Stack, so the instruction costs the sheet no height. Laid out in
        // the column it took 40 px off the canvas, and the canvas is the page.
        child: Stack(
          children: <Widget>[
          Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(t, src),
            // What went wrong, over the drawing, in the words of the throw:
            // this page has been silent through a failure once, and silence is
            // the one answer that leaves him with nothing to send back.
            if (_fault != null) _faultBar(t),
            // The canvas, as big as the page allows. Nothing shares its space.
            Expanded(
              child: widePage && window != null
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(child: _canvasPane(t, src, model)),
                        SizedBox(
                          key: const Key('section-window'),
                          width: 320,
                          child: SingleChildScrollView(child: window),
                        ),
                      ],
                    )
                  : _canvasPane(t, src, model),
            ),
            // The section window on a phone: below the plan, never over it.
            if (!widePage && window != null)
              Padding(
                // The rows bar floats over the bottom of the page so opening
                // it does not move the drawing; the window sits above it, not
                // under it, or the bar covers the last line of the section.
                padding: const EdgeInsets.only(bottom: 44),
                child: SizedBox(
                  key: const Key('section-window'),
                  height: windowHeight,
                  child: SingleChildScrollView(child: window),
                ),
              ),
          ],
        ),
          // The sheet floats over the drawing instead of taking half of it.
          // Laid out in the column it left the canvas 373 of its 709 px and the
          // page re-fitted the drawing into what was left - 14.93 px/m became
          // 29.20 - so opening the rows moved the drawing and threw away the
          // zoom nobody asked it to change. Over the drawing, both stay.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _sheet(t, src),
              ],
            ),
          ),
          // The instruction on a sheet with no walls: on the sheet, under the
          // bar, at the page's full width. In the bar it was 48 px tall and 360
          // wide, so the sentence was cut at the top and ran off the right
          // edge - a hint nobody can finish reading is a hint that tells him
          // nothing. Here it has the width and as many lines as it needs, and
          // it does not take a pixel from the drawing.
          // A copy in the hand says so, on the sheet, where his eyes are: a
          // mode with no visible state is a mode he discovers by tapping.
          if (_copying)
            Positioned(
              top: 140,
              left: 12,
              right: 12,
              child: IgnorePointer(
                child: _instruction(t, tr('tap where the copy goes')),
              ),
            ),
          // Nothing at all: a grid with no rows and no words, which is a screen
          // that looks finished while it holds nothing - the one that gets
          // called broken. The line sits in the middle of the drawing and it
          // names the +, because the + is the way in and nothing else on the
          // page says so.
          // Nothing at all means nothing at all: a project that holds a model
          // draws the grid, and the line that tells an empty sheet how to start
          // was printing itself across that grid. It is for the sheet with no
          // drawing on it, which is the sheet with no model and no walls.
          if (src.walls.isEmpty &&
              src.openings.isEmpty &&
              src.items.isEmpty &&
              context.app.model == null &&
              !_drawing)
            Positioned.fill(
              bottom: 42,
              child: IgnorePointer(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      // The hand over the pen is not the pen: the sentence
                      // follows what a drag will do now, not what is stored
                      // under the hand.
                      _penArmed && !_hand
                          ? tr('the pen is down: drag on the sheet to draw a wall')
                          : tr('no rows yet: tap + and pick Wall, then drag on the sheet'),
                      textAlign: TextAlign.center,
                      style: ts(context, size: 13, color: t.muted, height: 1.5),
                    ),
                  ),
                ),
              ),
            ),
          if (src.walls.isEmpty &&
              !_copying &&
              !(src.openings.isEmpty && src.items.isEmpty))
            Positioned(
              // 140, not 54: at 54 the chip sat on the column schedule the
              // sheet draws in its top corner, and a hint that covers a number
              // is a hint that hides the thing the page is for.
              //
              // The pen being down does not take this line away. It used to,
              // and the badge that stayed says how to stop drawing, not how to
              // start: the man who picked the pen up was left with an empty
              // sheet and one sentence about putting it back down. The words
              // change with the pen; the line stays.
              top: 140,
              left: 12,
              right: 12,
              child: IgnorePointer(
                child: _instruction(
                  t,
                  _penArmed && !_hand
                      ? tr('the pen is down: drag on the sheet to draw a wall')
                      : null,
                ),
              ),
            ),
          // The grid note sits over the sheet, above the rows bar, and costs it
          // no height: laid out in the column it moved the drawing the first
          // time a wall was drawn, and a page that shifts under the finger is
          // the thing this page is being fixed for.
          if (_gridFromPlan)
            Positioned(
              bottom: 42,
              left: 0,
              right: 0,
              child: _gridBar(t),
            ),
          ],
        ),
      ),
    );
  }

  /// The pieces the drawing has something to say about, and what it says.
  ///
  /// Two different readings, and they are not the same mistake: a piece *inside*
  /// a wall is wrong, a piece *against* a wall is a room. A piece in a door's
  /// swing is a door that does not open. None of them is moved or deleted: the
  /// drawing says it and he fixes it.
  Set<String> _clashing(PlanSource src) {
    final Set<String> out = <String>{};
    for (final PlanItem it in src.items) {
      for (final PlanWall w in src.walls) {
        if (itemInsideWall(it, w)) out.add(it.id);
        for (final PlanOpening o in src.openings) {
          if (o.wallId == w.id && itemInDoorSwing(it, w, o)) out.add(it.id);
        }
      }
    }
    return out;
  }

  Set<String> _touching(PlanSource src) => <String>{
    for (final PlanItem it in src.items)
      if (src.walls.any((PlanWall w) => itemAgainstWall(it, w)))
        it.id,
  };

  /// The line that tells a man how to draw the first wall: the door that
  /// exists, in the words he reads. It sits under the bar, at the page's full
  /// width, because the bar is 48 px and the sentence is longer than that.
  /// The column sections the design holds, by `col:i,j`. The same map the
  /// canvas is given: the bar only needs to know whether there is a strip to
  /// offer, and a page that offers a strip with nothing in it is a control that
  /// does nothing.
  Map<String, MemberSection> _sectionsOf(PlanSource src) =>
      memberSectionsOf(context.app.model, _memberDesign);

  Widget _instruction(AppTokens t, [String? words]) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
    decoration: BoxDecoration(
      color: t.surfaceAlt,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: t.border),
    ),
    child: Text(
      words ?? tr('to draw a wall: + then Wall, then drag on the sheet'),
      textAlign: TextAlign.start,
      softWrap: true,
      style: ts(context, size: 11.5, color: t.text, height: 1.35),
    ),
  );

  /// The drawing's own counts, in the form the language gives each number.
  ///
  /// Built here and drawn in the rows bar under the drawing: the header is
  /// seven fingertip targets wide on a 360 px phone, and a count that shares
  /// that row is a count that gets shrunk - and a shrunk count is the one he
  /// read as a zero.
  Widget _counts(AppTokens t, PlanSource src) {
    // The counts are two pairs and not one sentence: a number and its word in
    // one right-to-left string come out in whichever order the numerals happen
    // to land, and a count that reads as the other count is worse than no count.
    return src.walls.isEmpty
        ? const SizedBox.shrink()
        : Wrap(
            spacing: 8,
            runSpacing: 0,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _count(
                t,
                src.walls.length,
                en: 'wall',
                enPlural: 'walls',
                one: tr('one wall'),
                two: tr('two walls'),
                few: tr('walls (3-10)'),
                many: tr('walls (11+)'),
              ),
              _count(
                t,
                src.openings.length,
                en: 'opening',
                enPlural: 'openings',
                one: tr('one opening'),
                two: tr('two openings'),
                few: tr('openings (3-10)'),
                many: tr('openings (11+)'),
              ),
              if (src.items.isNotEmpty)
                _count(
                  t,
                  src.items.length,
                  en: 'piece of furniture',
                  enPlural: 'pieces of furniture',
                  one: tr('one piece of furniture'),
                  two: tr('two pieces of furniture'),
                  few: tr('pieces of furniture (3-10)'),
                  many: tr('pieces of furniture (11+)'),
                ),
            ],
          );
  }

  Widget _header(AppTokens t, PlanSource src) {
    // The bar carries seven controls and a count on a phone 360 px wide. The
    // title goes first: the sidebar already says which page this is, and a
    // button that cannot be reached is worse than a heading that is not there.
    final bool wide = MediaQuery.sizeOf(context).width >= 400;
    return Container(
      // 49 and not 48: the bottom border takes a pixel, and a 48 dp target
      // inside a 48 dp box with a border is a 47 dp target.
      height: 49,
      padding: EdgeInsets.symmetric(horizontal: wide ? 12 : 6),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: <Widget>[
          // The mark goes with the title at 360: the bar now carries eight
          // controls and the mark costs it 24 px. A picture of the page is
          // worth less than a tool he cannot reach.
          if (wide) ...<Widget>[
            Icon(Icons.architecture, size: 18, color: t.blue),
            const SizedBox(width: 6),
          ],
          if (wide) ...<Widget>[
            Text(tr('Plan drawing'), style: ts(context, size: 13, weight: FontWeight.w700)),
            const SizedBox(width: 8),
          ],
          // The counts are not on this bar any more: seven fingertip targets
          // and a count do not share 360 px, and the count that has to share is
          // the count that gets shrunk. They live in the rows bar under the
          // drawing, at their own size.
          const Spacer(),
          // What he touches every minute, at a fingertip's size: a 20 dp
          // glyph inside a 48 dp target. Fourteen controls on a 360 px bar is
          // what made the counts shrink to nothing and left three of the most
          // used buttons at 20 dp - a target a thumb misses and reads as a dead
          // control.
          _barButton(
            // The pen reads up while the hand is down: two modes lit at once
            // is a screen that says two things, and the man then cannot tell
            // which one his next drag will obey. The pen is not put away - it
            // comes back armed the moment the hand lifts.
            tooltip: _penArmed && !_hand
                ? tr('Pen is up: tap to put it down')
                : tr('Pick the pen up: drag on the sheet to draw a wall'),
            onPressed: () => setState(() {
              if (_penArmed && !_hand) {
                _penArmed = false;
                return;
              }
              _penArmed = true;
              _erasing = false;
              _hand = false;
            }),
            icon: Icon(
              _penArmed && !_hand ? Icons.draw : Icons.edit_outlined,
              size: 18,
              color: _penArmed && !_hand ? t.blue : t.muted,
            ),
          ),
          if (_selected == null)
            _barButton(
              tooltip: _hand
                  ? tr('Hand: tap to draw again')
                  : tr('Hand: drag the sheet, do not draw on it'),
              onPressed: () => setState(() {
                _hand = !_hand;
                if (_hand) _erasing = false;
              }),
              icon: Icon(Icons.pan_tool_alt,
                  size: 18, color: _hand ? t.blue : t.muted),
            ),
          _barButton(
            tooltip: _erasing
                ? tr('Eraser is up: tap to put it down')
                : tr('Pick the eraser up: tap a wall or a piece to delete it'),
            onPressed: () => setState(() {
              _erasing = !_erasing;
              if (_erasing) _penArmed = false;
            }),
            icon: Icon(Icons.cleaning_services,
                size: 18, color: _erasing ? t.rose : t.muted),
          ),
          // The library, one tap deep: it is what the page is for.
          SizedBox(
            width: 48,
            height: 48,
            child: PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              tooltip: tr('Add'),
              icon: const Icon(Icons.add, size: 20),
              onSelected: (String v) {
                switch (v) {
                  case 'door':
                    setState(() {
                      _openingTool = _openingTool == 'door' ? null : 'door';
                      _itemTool = null;
                      _columnTool = false;
                      _beamTool = false;
                    });
                    _dropPen();
                                  case 'window':
                    setState(() {
                      _openingTool = _openingTool == 'window' ? null : 'window';
                      _itemTool = null;
                      _columnTool = false;
                      _beamTool = false;
                    });
                    _dropPen();
                                  case 'room':
                    _addRoom();
                    _dropPen();
                                  case 'column':
                    setState(() {
                      _columnTool = !_columnTool;
                      if (_columnTool) _beamTool = false;
                    });
                    _dropPen();
                                  case 'beam':
                    setState(() {
                      _beamTool = !_beamTool;
                      if (_beamTool) _columnTool = false;
                    });
                    _dropPen();
                                  case 'wall':
                    // Picking the wall picks the pen up. One tap, on a control
                    // that says what it does, instead of a double tap on bare
                    // sheet that nothing mentions.
                    setState(() {
                      _penArmed = true;
                      _columnTool = false;
                      _beamTool = false;
                    });
                  default:
                    setState(() {
                      _itemTool = _itemTool == v ? null : v;
                      _openingTool = null;
                      _columnTool = false;
                      _beamTool = false;
                    });
                    _dropPen();
                                }
              },
              itemBuilder: (BuildContext c) => <PopupMenuEntry<String>>[
                // The wall is the first thing in the menu because it is the first
                // thing the page is for: a man who opens Add to draw a wall finds
                // it at the top, ticked when the pen is up, and not missing.
                PopupMenuItem<String>(
                  value: 'wall',
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.timeline,
                          size: 18, color: _penArmed ? t.blue : null),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tr('Wall: drag on the sheet'))),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem<String>(value: 'door', child: Text(tr('Door'))),
                PopupMenuItem<String>(value: 'window', child: Text(tr('Window'))),
                const PopupMenuDivider(),
                PopupMenuItem<String>(value: 'room', child: Text(tr('A whole room'))),
                const PopupMenuDivider(),
                PopupMenuItem<String>(
                  value: 'column',
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.crop_portrait,
                          size: 18, color: _columnTool ? t.blue : null),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tr('Column: tap a crossing'))),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'beam',
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.horizontal_rule,
                          size: 18, color: _beamTool ? t.blue : null),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tr('Beam: tap a span'))),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                for (final String kind in _furniture.keys)
                  PopupMenuItem<String>(value: kind, child: Text(tr(kindKey(kind)))),
              ],
            ),
          ),
          _barButton(
            tooltip: tr('Undo'),
            onPressed: _undoes.isEmpty ? null : _undo,
            icon: const Icon(Icons.undo, size: 18),
          ),
          _barButton(
            tooltip: tr('DONE'),
            onPressed: () => _canvas.currentState?.done(),
            icon: const Icon(Icons.check, size: 18),
          ),
          // Everything else, one visible button away, and the button says when
          // a mode inside it is on: a mode he cannot see is a mode he finds by
          // tapping.
          SizedBox(
            width: 48,
            height: 48,
            child: PopupMenuButton<String>(
              tooltip: tr('More tools'),
              padding: EdgeInsets.zero,
              icon: Icon(Icons.more_vert,
                  size: 20, color: _anyHiddenMode ? t.green : t.muted),
              onSelected: _onMoreTool,
              itemBuilder: (BuildContext c) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'snaps',
                  child: Row(children: <Widget>[
                    Icon(Icons.tune, size: 18, color: t.green),
                    const SizedBox(width: 8),
                    Flexible(child: Text(tr('Snaps'))),
                  ]),
                ),
                PopupMenuItem<String>(
                  value: 'grid-from-drawing',
                  child: Row(children: <Widget>[
                    Icon(Icons.grid_4x4, size: 18, color: _gridFromPlan ? t.green : null),
                    const SizedBox(width: 8),
                    Flexible(child: Text(tr('Generate the grid from the drawing'))),
                  ]),
                ),
                const PopupMenuDivider(),
                PopupMenuItem<String>(
                  value: 'measure',
                  child: Row(children: <Widget>[
                    Icon(Icons.straighten,
                        size: 18, color: _measuring ? t.green : null),
                    const SizedBox(width: 8),
                    Flexible(child: Text(tr('Measure between two points'))),
                  ]),
                ),
                PopupMenuItem<String>(
                  value: 'angle',
                  child: Row(children: <Widget>[
                    Icon(Icons.architecture,
                        size: 18, color: _angleMode ? t.green : null),
                    const SizedBox(width: 8),
                    Flexible(child: Text(tr('Angle between two walls'))),
                  ]),
                ),
                if (_selectedItem != null) ...<PopupMenuEntry<String>>[
                  const PopupMenuDivider(),
                  PopupMenuItem<String>(
                    value: 'turn',
                    child: Row(children: <Widget>[
                      const Icon(Icons.rotate_90_degrees_ccw, size: 18),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tr('Turn it a quarter turn'))),
                    ]),
                  ),
                ],
                if (_selected != null) ...<PopupMenuEntry<String>>[
                  const PopupMenuDivider(),
                  PopupMenuItem<String>(
                    value: 'offset',
                    child: Row(children: <Widget>[
                      const Icon(Icons.content_copy, size: 18),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tr('Offset the selected wall'))),
                    ]),
                  ),
                  PopupMenuItem<String>(
                    value: 'copy',
                    child: Row(children: <Widget>[
                      Icon(Icons.content_copy,
                          size: 18, color: _copying ? t.green : null),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tr('Copy it, then tap where it goes'))),
                    ]),
                  ),
                  PopupMenuItem<String>(
                    value: 'trim',
                    child: Row(children: <Widget>[
                      Icon(Icons.content_cut,
                          size: 18, color: _trimming ? t.green : null),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tr('Cut a wall back to this one'))),
                    ]),
                  ),
                  PopupMenuItem<String>(
                    value: 'extend',
                    child: Row(children: <Widget>[
                      Icon(Icons.open_in_full,
                          size: 18, color: _extending ? t.green : null),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tr('Grow a wall until it reaches this one'))),
                    ]),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(children: <Widget>[
                      Icon(Icons.delete_outline, size: 18, color: t.rose),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tr('Delete the selected wall'))),
                    ]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A bar button with a fingertip's target and a glyph that stays small.
  Widget _barButton({
    required String tooltip,
    required VoidCallback? onPressed,
    required Widget icon,
  }) =>
      SizedBox(
        width: 48,
        height: 48,
        child: IconButton(
          tooltip: tooltip,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: EdgeInsets.zero,
          ),
          onPressed: onPressed,
          icon: icon,
        ),
      );

  /// The pen goes up by itself after a placement.
  ///
  /// The library used to leave the pen armed, so the next drag on the sheet
  /// drew a wall the man did not ask for - he had just put a column down and
  /// wanted to look at it. On a phone the thing after a placement is looking,
  /// not placing again: another element is one tap on the library, and the
  /// library is on the bar. The pen glyph and the canvas badge read the same
  /// value, so the change of mode is seen rather than inferred.
  void _dropPen() {
    if (!_penArmed) return;
    setState(() => _penArmed = false);
  }

  /// True when a mode that lives behind the more button is on.
  /// Square walls is the default the page opens with, so it is not a signal:
  /// a dot that is always on says nothing.
  bool get _anyHiddenMode =>
      _measuring || _angleMode || _copying || _trimming || _extending;

  /// The snaps, in one place: what each one does, and whether it is on.
  ///
  /// Eight switches in the menu made the menu scroll, and a tool below the fold
  /// is a tool that is not there. One item opens a page that says what every
  /// snap does in half a line - a snap he has to try to understand is a snap he
  /// will turn off.
  Future<void> _openSnaps() async {
    void set(SnapSettings next) => setState(() => _snaps = next);
    await showDialog<void>(
      context: context,
      builder: (BuildContext c) => StatefulBuilder(
        builder: (BuildContext c, void Function(void Function()) setLocal) {
          Widget row(String title, String what, bool on, SnapSettings Function() next) =>
              CheckboxListTile(
                value: on,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(tr(title), style: ts(context, size: 13)),
                subtitle: Text(tr(what), style: ts(context, size: 11, color: c.tokens.muted)),
                onChanged: (bool? v) {
                  final SnapSettings now = next();
                  setLocal(() {});
                  set(now);
                },
              );
          return AlertDialog(
            title: Text(tr('Snaps')),
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            content: SizedBox(
              width: 320,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    row('Square walls: hold the angle',
                        'a wall snaps to 0 or 90 degrees, so a corner is a right angle',
                        _snaps.ortho, () => _snaps.copyWith(ortho: !_snaps.ortho)),
                    row('Snap to forty-five degrees',
                        'a wall snaps to 45 degrees when that is clearly nearer than square',
                        _snaps.diagonal, () => _snaps.copyWith(diagonal: !_snaps.diagonal)),
                    row('Snap to the grid',
                        'the point lands on the nearest 0.25 m of the grid',
                        _snaps.grid, () => _snaps.copyWith(grid: !_snaps.grid)),
                    row('Snap to wall ends',
                        'a point near the end of a wall lands exactly on that end',
                        _snaps.endpoint, () => _snaps.copyWith(endpoint: !_snaps.endpoint)),
                    row('Snap to the middle of a wall',
                        'a point near the middle of a wall lands on the middle',
                        _snaps.midpoint, () => _snaps.copyWith(midpoint: !_snaps.midpoint)),
                    row('Snap onto a wall',
                        'a point near a wall lands on the wall itself, not beside it',
                        _snaps.perpendicular,
                        () => _snaps.copyWith(perpendicular: !_snaps.perpendicular)),
                    row("Match the opposite wall's length",
                        'the wall being drawn takes the length of the wall it faces',
                        _snaps.equalRun, () => _snaps.copyWith(equalRun: !_snaps.equalRun)),
                    row('Close the shape on its first point',
                        'the run closes into a room when it comes back to where it started',
                        _snaps.close, () => _snaps.copyWith(close: !_snaps.close)),
                  ],
                ),
              ),
            ),
            actions: <Widget>[
              TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(tr('DONE'))),
            ],
          );
        },
      ),
    );
  }

  void _onMoreTool(String v) {
    switch (v) {
      case 'snaps':
        _openSnaps();
      case 'grid-from-drawing':
        _generateGridFromDrawing();
      case 'measure':
        setState(() {
          _measuring = !_measuring;
          _angleMode = false;
        });
        if (!_measuring) _canvas.currentState?.clearMeasure();
      case 'angle':
        setState(() {
          _angleMode = !_angleMode;
          _measuring = false;
        });
        if (!_angleMode) _canvas.currentState?.clearAngle();
      case 'turn':
        _turnItem(90);
      case 'offset':
        _offsetSelected();
      case 'copy':
        setState(() {
          _copying = true;
          _copySource = _selected;
          _penArmed = false;
        });
      case 'trim':
        setState(() {
          _trimming = true;
          _extending = false;
        });
      case 'extend':
        setState(() {
          _extending = true;
          _trimming = false;
        });
      case 'delete':
        _deleteSelected();
    }
  }

  /// One count in the bar, in the form the language gives that number.
  ///
  /// Arabic changes the noun with the count: 3 walls is «3 حيطان» and 11 is
  /// «11 حيطة», and 2 is «حيطتان» with no digit at all. A count printed as
  /// '$n walls' was right for one count and wrong for every other, so it goes
  /// through [arCount], which is the app's one answer to that.
  Widget _count(
    AppTokens t,
    int n, {
    required String en,
    required String enPlural,
    required String one,
    required String two,
    required String few,
    required String many,
  }) =>
      Text(
        arCount(
          n,
          en: en,
          enPlural: enPlural,
          one: one,
          two: two,
          few: few,
          many: many,
        ),
        // The same size and weight as the rows count in the bar under the
        // sheet, because the two counts sit one above the other and a smaller
        // number beside a bigger one reads as a different kind of thing. It
        // cost a real read: ٥ at 11 px muted is a ring the width of a hair, and
        // the man read it as ٠ and told me the counter was lying. The number
        // was right; the size was not.
        style: ts(context, size: 12, weight: FontWeight.w700),
      );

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
              setState(() => _sheetOpen = !_sheetOpen);
              // The wall he is working on is what the sheet must not cover: the
              // sheet floats over the drawing, so the drawing is not re-fitted
              // (that threw the zoom away); the wall itself is brought into the
              // middle of the canvas instead.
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
                  const SizedBox(width: 10),
                  // The counts, at their own size: nothing here shrinks to fit.
                  Flexible(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _counts(t, src),
                    ),
                  ),
                  const Spacer(),
                  // The sections strip, on demand: it is a legend, and on the
                  // drawing it covered grid line 4 and the 5.00 span beside it.
                  // Here it is one tap from the bar, and off until he asks.
                  if (_sectionsOf(src).isNotEmpty)
                    SizedBox(
                      width: 26,
                      height: 26,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        style: IconButton.styleFrom(
                          minimumSize: const Size(26, 26),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: EdgeInsets.zero,
                        ),
                        tooltip: _showSections
                            ? tr('Column sections: hide the strip')
                            : tr('Column sections: show the strip'),
                        onPressed: () => setState(() => _showSections = !_showSections),
                        icon: Icon(
                          Icons.view_agenda_outlined,
                          size: 17,
                          color: _showSections ? t.blue : t.muted,
                        ),
                      ),
                    ),
                  // With a wall held the bar carries that wall's tools and the
                  // hand is hidden - so this line says what still moves the
                  // sheet. Without it the one thing a man wants while he is
                  // holding a wall (to look at the other end of it) has no
                  // written way of being done.
                  Flexible(
                    child: Text(
                      _selected == null
                          ? tr('walls and openings')
                          : tr('two fingers to move'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(context, size: 11, color: t.muted),
                    ),
                  ),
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
                  if (src.items.isNotEmpty) _section(t, tr('Items')),
                  // The sentence once, above the section: on every row it is the
                  // same words twenty times, and a row that repeats itself is a
                  // row nobody reads. The rows carry the short form.
                  if (src.items.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        tr('no load, no quantity'),
                        style: ts(context, size: 10.5, color: t.muted),
                      ),
                    ),
                  for (final PlanItem it in src.items)
                    _itemCard(
                      t,
                      it,
                      _clashing(src).contains(it.id),
                      _touching(src).contains(it.id),
                    ),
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
      // A door is a hole in a wall: less brick, less plaster, and a door to
      // supply. It is not in the takeoff because nothing wires the drawn
      // openings into it yet - not because it does not belong there. The card
      // says which of the two it is.
      subtitle:
          '${o.wallId} · ${tr('in the wall')} · ${tr('not in the takeoff yet')}',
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

  /// The sheet itself, so the page can put the section window beside it on a
  /// wide screen without the drawing being built twice.
  Widget _canvasPane(AppTokens t, PlanSource src, BuildingModel? model) =>
      PlanCanvas(
    key: _canvas,
    source: src,
    onWallDrawn: _drawWall,
    onWallEndMoved: _moveEnd,
    onWallMoved: _moveWall,
    selectedId: _selected,
    onWallSelected: (String id) => setState(() {
      _selected = id;
      _selectedItem = null;
    }),
    selectedItemId: _selectedItem,
    onItemSelected: (String id) => setState(() {
      _selectedItem = id;
      _selected = null;
    }),
    onItemMoved: _moveItem,
    structure: model,
    columnLoads: _columnLoads,
    // Each column's section and bars, from the design the engine
    // ran: the drawing states them, and computes none of them.
    sections: memberSectionsOf(model, _memberDesign),
    showSections: _showSections,
    columnLoadsNote: _columnLoadsNote,
    structureGaps: context.app.modelGaps.join(', '),
    openingMode: _openingTool != null,
    onOpeningTap: _placeOpening,
    itemMode: _itemTool != null,
    onItemTap: _placeItem,
    gridOrigin: Offset(
      context.app.project?.maybeNumber('plan', 'gridOriginX') ?? 0,
      context.app.project?.maybeNumber('plan', 'gridOriginY') ?? 0,
    ),
    placeMode: _copying,
    onPlaceTap: _placeCopy,
    eraseMode: _erasing,
    onWallErased: _eraseWall,
    onItemErased: _eraseItem,
    onOpeningErased: _eraseOpening,
    columnMode: _columnTool,
    beamMode: _beamTool,
    onBeamTap: _toggleBeam,
    onColumnTap: _toggleColumn,
    onMemberTap: (String id) => setState(() {
      _selectedMember = id;
      _selected = null;
      _selectedItem = null;
    }),
    // The hand is a mode over the pen, not a second pen: while it is down the
    // canvas is told so, and the pen reads up so nothing on the screen says two
    // things at once. Lifting the hand puts the pen back the way it was.
    penArmed: _penArmed && !_hand,
    handMode: _hand,
    onPenArmed: (bool v) => setState(() {
      _penArmed = v;
      if (v) _hand = false;
    }),
    onDrawingChanged: (bool v) {
      if (v != _drawing) setState(() => _drawing = v);
    },
    // The canvas drew a line and the lift did not make a wall: the
    // gate that stopped it goes in the bar, in words, so the next
    // attempt names its own cause instead of going quiet.
    onDrawDropped: (String why) => setState(() => _fault = why),
    // A hold on bare sheet: nothing is held any more.
    onCleared: () => setState(() {
      _selected = null;
      _selectedItem = null;
      _selectedMember = null;
    }),
    measuring: _measuring,
    measures: PlanMeasure.of(context.app.project),
    onMeasured: _measureDone,
    onMeasureErased: _measureErased,
    angleMode: _angleMode,
    cutMode: _trimming || _extending,
    onCutTap: (String id, Offset at) => _trimming ? _trimToBoundary(id, at) : _extendToBoundary(id, at),
    overlappingItems: _clashing(src),
    settings: _snaps,
    label: ts(context, size: 12),
    // The sheet floats over the drawing, so a held wall is centred
    // in the part above it: closed it is the 42 px header, open it
    // is the header plus the rows.
    bottomInset: 42 +
        (_sheetOpen
            ? math.min(MediaQuery.sizeOf(context).height * 0.42, 340)
            : 0),
  );

  /// The section of the member he held, drawn from the model's own design.
  ///
  /// A section drawn without its bars is a rectangle: it says the column is
  /// this big and nothing about what holds it up. So the card draws the
  /// section the engine designed for this column - its cover, its bars, its
  /// tie - and prints the code the schedule keys it by, so a number on the
  /// drawing can be found in the schedule instead of being taken on trust.
  Widget _memberCard(AppTokens t, AppState app) {
    final String key = _selectedMember!;
    final List<String> parts = key.split(':');
    final BuildingModel? m = app.model;

    ColumnNode? node;
    if (parts.length == 2 && parts.first == 'col') {
      final List<String> ij = parts[1].split(',');
      final int i = int.parse(ij[0]);
      final int j = int.parse(ij[1]);
      for (final ColumnNode c in m?.columns ?? const <ColumnNode>[]) {
        if (c.i == i && c.j == j) {
          node = c;
          break;
        }
      }
    }

    final ColumnsDesign? design = _designOf(app, m);
    ColumnGroupResult? group;
    if (design != null && node != null) {
      group = ColumnPlanDxf(model: m!, groups: design.groups).groupFor(node);
    }

    final Widget body;
    if (parts.length == 3 && parts.first == 'beam') {
      return _beamCard(t, app, parts);
    }
    if (node == null) {
      body = Text(
        '${tr('Not drawn')}: ${tr('this member is not a column of the model')}',
        style: ts(context, size: 11, color: t.amber),
      );
    } else if (group == null || design == null) {
      body = Text(
        '${tr('Not drawn')}: ${tr('the column has no section yet')}',
        style: ts(context, size: 11, color: t.amber),
      );
    } else {
      final ColumnsConfig cfg = design.config;
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            height: 150,
            child: AspectRatio(
              aspectRatio: group.bMm / group.hMm,
              child: CustomPaint(
                painter: ColumnSectionPainter(
                  bMm: group.bMm,
                  hMm: group.hMm,
                  barCount: group.barCount,
                  coverMm: cfg.coverMm,
                  barDiaMm: group.barDiaMm,
                  tieDiaMm: cfg.stirrupDiaMm,
                  // The call is printed beside the section: drawn under it as
                  // well, the bar call lands on the dimension line and the two
                  // numbers are written on top of each other.
                  withBarCall: false,
                  t: t,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(group.code,
                    style: ts(context, size: 12, weight: FontWeight.w700)),
                const SizedBox(height: 3),
                // The lines are set through BidiText: a Latin equation inside
                // an Arabic paragraph is laid out from the right and the
                // numbers come out in the wrong order without it.
                BidiText(
                  '${group.bMm.toStringAsFixed(0)} × ${group.hMm.toStringAsFixed(0)} mm'
                  ' · ${group.barCount}Ø${group.barDiaMm.toStringAsFixed(0)}',
                  style: ts(context, size: 11),
                ),
                const SizedBox(height: 2),
                // The diameter is half of what a tie is: the spacing is the
                // number the site ties to, and a section that states the
                // diameter and leaves the spacing out cannot be built from.
                BidiText(
                  'Ø${cfg.stirrupDiaMm.toStringAsFixed(0)} @ ${group.stirrupMidMm.toStringAsFixed(0)}',
                  style: ts(context, size: 11),
                ),
                BidiText(
                  '${tr('at the ends')} Ø${cfg.stirrupDiaMm.toStringAsFixed(0)} @ ${group.stirrupEndMm.toStringAsFixed(0)}',
                  style: ts(context, size: 11),
                ),
                const SizedBox(height: 2),
                BidiText(
                  '${tr('cover')}: ${cfg.coverMm.toStringAsFixed(0)} mm',
                  style: ts(context, size: 10, color: t.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('from the column design'),
                  style: ts(context, size: 9, color: t.muted),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      padding: const EdgeInsets.all(10),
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
              Expanded(
                child: Text(
                  node == null
                      ? key
                      : '${node.id} · ${m?.crossingAt(node.i, node.j) ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context, size: 11, weight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: tr('Close the section'),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _selectedMember = null),
                icon: Icon(Icons.close, size: 16, color: t.muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          body,
        ],
      ),
    );
  }

  /// The section of a beam span, drawn from the schedule's own row.
  ///
  /// The bars are not laid out again here. `beamElementSchedules` is what the
  /// sheet is built from, and a card that counted its own bars would be a
  /// second opinion about the same beam: the day the two disagree, the drawing
  /// the man on site holds is the one nobody checked.
  /// Where a span sits, in the names a plan uses: the line it stands on and the
  /// two axes it runs between. `X1 · A` says which line; `A-1 → A-2` says where
  /// on it, and a beam with no place on the line is a beam a man has to hunt.
  /// A crossing with a column, or without one. The project holds the list; a
  /// crossing that is not in it has no column, and the model rebuilds from it,
  /// so the 3D and the quantities see the change on the next frame.
  /// A span was tapped with the beam tool out: it loses its beam, or gets it
  /// back. The project holds the spans that carry none, so a span with a beam
  /// is the absence of a row and the drawing, the 3D and the quantities all
  /// read the same list.
  void _toggleBeam(String memberId) {
    final Project? p = context.app.project;
    if (p == null) return;
    final List<String> parts = memberId.split(':');
    if (parts.length != 3 || parts.first != 'beam') return;
    // `beam:x:i` stands ON the X line i and runs along Y; `beam:y:j` stands on
    // the Y line and runs along X. The project's own list says which lines run
    // along X, so the letter is turned over here, once.
    final bool alongX = parts[1] == 'y';
    final List<String> ij = parts[2].split(',');
    if (ij.length != 2) return;
    final int? i = int.tryParse(ij[0]), j = int.tryParse(ij[1]);
    if (i == null || j == null) return;
    final List<Map<String, dynamic>> gaps = <Map<String, dynamic>>[
      for (final Object? e
          in (p.modules['model']?['beams'] as List<dynamic>?) ?? <dynamic>[])
        if (e is Map)
          <String, dynamic>{'axis': e['axis'], 'i': e['i'], 'j': e['j']},
    ];
    final int at = gaps.indexWhere((Map<String, dynamic> g) =>
        g['axis'] == (alongX ? 'x' : 'y') && g['i'] == i && g['j'] == j);
    _rememberStructure('beams', p.modules['model']?['beams']);
    setState(() {
      if (at >= 0) {
        gaps.removeAt(at);
      } else {
        gaps.add(<String, dynamic>{
          'axis': alongX ? 'x' : 'y',
          'i': i,
          'j': j,
        });
      }
      p.setValue('model', 'beams', gaps);
      // The building model is cached on the value revision, and a write
      // straight to the project does not move it: the tap took the beam out of
      // the project and every screen kept reading a building that still had it.
      context.app.valueRevision.value++;
      _selectedMember = null;
    });
  }

  void _toggleColumn(int i, int j) {
    final Project? p = context.app.project;
    if (p == null) return;
    final List<Map<String, dynamic>> cells = <Map<String, dynamic>>[
      for (final Object? e in (p.modules['model']?['columns'] as List<dynamic>?) ?? <dynamic>[])
        if (e is Map) <String, dynamic>{'i': e['i'], 'j': e['j']},
    ];
    final int at = cells.indexWhere(
      (Map<String, dynamic> c) => c['i'] == i && c['j'] == j,
    );
    _rememberStructure('columns', p.modules['model']?['columns']);
    setState(() {
      if (at >= 0) {
        cells.removeAt(at);
      } else {
        cells.add(<String, dynamic>{'i': i, 'j': j});
      }
      p.setValue('model', 'columns', cells);
      // Same as the beam tool: the cache keys on the value revision.
      context.app.valueRevision.value++;
      _selectedMember = null;
    });
  }

  String _beamTitle(BuildingModel? m, BeamLine line, int spanIndex) {
    final String on = line.alongX
        ? (m?.yLabel(line.gridIndex) ?? '')
        : (m?.xLabel(line.gridIndex) ?? '');
    if (m == null || spanIndex >= line.beams.length) {
      return '${line.plainName} · $on';
    }
    final BeamNode span = line.beams[spanIndex];
    final List<double> along = line.alongX ? m.xLines : m.yLines;
    final int from = _nearestAxis(along, span.startM);
    final int to = _nearestAxis(along, span.startM + span.spanM);
    final String a = line.alongX ? m.xLabel(from) : m.yLabel(from);
    final String b = line.alongX ? m.xLabel(to) : m.yLabel(to);
    return '${line.plainName} · $on-$a → $on-$b';
  }

  /// The axis index a span's end falls on, so the card names the two axes it
  /// runs between instead of a position in metres the plan never prints.
  static int _nearestAxis(List<double> lines, double at) {
    int best = 0;
    for (int i = 1; i < lines.length; i++) {
      if ((lines[i] - at).abs() < (lines[best] - at).abs()) best = i;
    }
    return best;
  }

  Widget _beamCard(AppTokens t, AppState app, List<String> parts) {
    final BuildingModel? m = app.model;
    final Project? project = app.project;
    final String axis = parts[1];
    final List<String> ij = parts[2].split(',');
    final int i = int.parse(ij[0]);
    final int j = int.parse(ij[1]);

    BeamLine? line;
    for (final BeamLine l in m?.beamLines ?? const <BeamLine>[]) {
      // `beam:x:i` is a beam standing ON the X line i, so it runs along Y;
      // `beam:y:j` stands on the Y line and runs along X.
      final bool sameAxis = axis == 'y' ? l.alongX : !l.alongX;
      if (sameAxis && l.gridIndex == i) {
        line = l;
        break;
      }
    }

    final Widget body;
    if (m == null || project == null || line == null || j >= line.beams.length) {
      body = Text(
        '${tr('Not drawn')}: ${tr('this member is not a beam of the model')}',
        style: ts(context, size: 11, color: t.amber),
      );
    } else {
      // The aggregate the in-row clear spacing is checked against. The screen
      // that asks for it writes it; a project that never answered gets a card
      // that says so, not a beam drawn on a size nobody chose.
      final double aggregateMm =
          project.maybeNumber('cover', 'aggregateSize') ?? 0;
      final BuildingModel mm = m;
      if (aggregateMm <= 0) {
        body = Text(
          '${tr('Not drawn')}: ${tr('the aggregate size is not entered')}',
          style: ts(context, size: 11, color: t.amber),
        );
      } else {
        final ProjectInputs inputs = ProjectInputs(
          project: project,
          beamWidthMm: (mm.beamWidthM > 0 ? mm.beamWidthM : 0.25) * 1000,
          columnLeastDimensionMm: (mm.columnSideM > 0 ? mm.columnSideM : kColumnSideM) * 1000,
        );
        final MaterialsReadiness grades = materialsReadiness(inputs);
        final BeamLine beamLine = line;
        final BeamLineDesign? lineDesign = _lineDesigns[beamLine.name] ??
            (grades.fcu == null || grades.fy == null
                ? null
                : designBeamLineWithLoads(
                    mm,
                    beamLine,
                    fcu: grades.fcu!,
                    fy: grades.fy!,
                  ));
        if (lineDesign == null) {
          body = Text(
            '${tr('Not drawn')}: ${tr('the grades are not stated')}',
            style: ts(context, size: 11, color: t.amber),
          );
        } else {
          _lineDesigns[beamLine.name] = lineDesign;
          final double coverMm = lineDesign.inputs.coverMm;
          final List<ElementSchedule> elements = beamElementSchedules(
            mm,
            beamLine,
            lineDesign,
            project: project,
            coverMm: coverMm,
            nominalMaxAggMm: aggregateMm,
          );
          final ElementSchedule? element =
              j < elements.length ? elements[j] : null;
          BarScheduleRow? bottom;
          BarScheduleRow? top;
          for (final BarScheduleRow r in element?.rows ?? const <BarScheduleRow>[]) {
            if (r.role == 'bottom') bottom = r;
            if (r.role == 'top over the support') top = r;
          }
          final double depthMm = lineDesign.design.depthMm;
          final double widthMm = lineDesign.inputs.widthMm > 0
              ? lineDesign.inputs.widthMm
              : mm.beamWidthM * 1000;
          if (element == null || bottom == null || depthMm <= 0) {
            body = Text(
              '${tr('Not drawn')}: ${tr('the beam has no section yet')}',
              style: ts(context, size: 11, color: t.amber),
            );
          } else {
            final double stirrupMm = lineDesign.design.stirrupBarMm > 0
                ? lineDesign.design.stirrupBarMm
                : lineDesign.inputs.stirrupMm;
            // The drawing takes the card's whole width: its bar calls are set
            // beside the section, and a drawing squeezed into half a card has
            // its steel written off the edge.
            body = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(element.code,
                              style: ts(context, size: 12, weight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          BidiText(
                            '${widthMm.toStringAsFixed(0)} × ${depthMm.toStringAsFixed(0)} mm',
                            style: ts(context, size: 11),
                          ),
                          BidiText(
                            '${bottom.count}Ø${bottom.diameterMm.toStringAsFixed(0)} ${tr('bottom')}'
                            // No top row in the schedule is no top steel: the
                            // line used to say «2Ø16 top» on a beam the
                            // schedule carries no top bar for, and the drawing
                            // below it drew them.
                            '${top == null ? '' : ' · ${top.count}Ø${top.diameterMm.toStringAsFixed(0)} ${tr('top')}'}',
                            style: ts(context, size: 11),
                          ),
                          BidiText(
                            'Ø${stirrupMm.toStringAsFixed(0)} @ ${lineDesign.design.stirrupSpacingMm.toStringAsFixed(0)}',
                            style: ts(context, size: 11),
                          ),
                          const SizedBox(height: 2),
                          BidiText(
                            '${tr('cover')}: ${coverMm.toStringAsFixed(0)} mm · '
                            '${tr('aggregate')}: ${aggregateMm.toStringAsFixed(0)} mm',
                            style: ts(context, size: 10, color: t.muted),
                          ),
                          BidiText(
                            tr('from the beam schedule'),
                            style: ts(context, size: 9, color: t.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Center(
                  child: BeamSectionDrawing(
                    widthMm: widthMm,
                    depthMm: depthMm,
                    coverMm: coverMm,
                    barDiaMm: bottom.diameterMm,
                    barCount: bottom.count,
                    topBarCount: top?.count ?? 0,
                    topBarDiaMm: top?.diameterMm,
                    stirrupDiaMm: stirrupMm,
                    stirrupSpacingMm: lineDesign.design.stirrupSpacingMm > 0
                        ? lineDesign.design.stirrupSpacingMm
                        : null,
                    maxHeightDp: 150,
                    maxWidthDp: 330,
                  ),
                ),
              ],
            );
          }
        }
      }
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      padding: const EdgeInsets.all(10),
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
              Expanded(
                child: Text(
                  line == null ? _selectedMember! : _beamTitle(m, line, j),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context, size: 11, weight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: tr('Close the section'),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _selectedMember = null),
                icon: Icon(Icons.close, size: 16, color: t.muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          body,
        ],
      ),
    );
  }

  Widget _itemCard(AppTokens t, PlanItem it, bool clashing, bool touching) {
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
              Text(it.id, style: ts(context, size: 12, weight: FontWeight.w700)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${clashing
                      ? '${tr('in a wall or a door swing')} · '
                      : touching
                      ? '${tr('against a wall')} · '
                      : ''}${tr(kindKey(it.kind))} · ${tr('not in the quantities')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context, size: 10, color: t.muted),
                ),
              ),
              IconButton(
                tooltip: tr('Delete the selected item'),
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  final String? keep = _selectedItem;
                  _selectedItem = it.id;
                  _deleteItem();
                  _selectedItem = keep;
                },
                icon: Icon(Icons.delete_outline, size: 16, color: t.rose),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final (String key, String label) in <(String, String)>[
                ('x', tr('x (m)')),
                ('y', tr('y (m)')),
                ('angle', tr('angle (deg)')),
              ])
                SizedBox(
                  width: 78,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(label, style: ts(context, size: 9, color: t.faint)),
                      SizedBox(
                        height: 30,
                        child: TextField(
                          controller: _controller(
                            '${it.id}:$key',
                            key == 'x'
                                ? _fmt(it.at.dx)
                                : key == 'y'
                                ? _fmt(it.at.dy)
                                : _fmt(it.angleDeg),
                          ),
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
                          onChanged: (String v) => _writeItem(it.id, key, v),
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
