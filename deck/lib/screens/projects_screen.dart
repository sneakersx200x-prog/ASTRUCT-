// المشاريع — the one place a project is made, opened, renamed or deleted.
//
// Everything in its proper place, and one thing in one place: the projects are
// not created from a dialog on the dashboard and renamed from a menu in the
// settings. This screen is where they live, and every action on a project is
// here.
//
// Three of the failures he actually hit are answered on this screen:
//
// 1. Creating a project ends with a confirmation he can read, not a dialog that
//    closes on silence. The banner says the file is on the phone, with its name.
// 2. Opening a project says which one is open and shows the building behind it -
//    floors and spans read from the project's own model - because a screen that
//    says "open" while the engine holds another building is worse than none.
// 3. A save that fails stays on screen. The banner is not a toast: it stays
//    until he closes it, and it names the step, the path and the reason.
import 'dart:async';

import 'package:flutter/material.dart';

import '../data/reference_project.dart';
import '../engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
import '../state/app_state.dart';
import '../state/project_files.dart';
import '../state/project_store.dart';
import '../theme/tokens.dart';
import '../widgets/pressable.dart';
import '../widgets/section_card.dart';
import '../widgets/gap_name.dart';
import '../engine/input/covers/cover_inputs.dart';
import '../engine/input/loads/live_load_table.dart';
import '../engine/input/loads/loads_inputs.dart';
import '../engine/input/loads/occupancy.dart';
import '../engine/input/project/crack_section.dart';
import '../engine/input/project/project_inputs.dart';
import '../engine/input/tools/crack_width.dart';
import '../engine/input/tools/number_input.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({
    Key? key,
    this.listTimeout = const Duration(seconds: 5),
  }) : super(key: key);

  /// How long the list of projects may take before the screen says it could not
  /// read it. A parameter and not a constant in the widget, so a test can
  /// measure the failure with a short timeout instead of waiting five real
  /// seconds for a number nobody typed.
  final Duration listTimeout;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final TextEditingController _name = TextEditingController();

  /// The building's own numbers, taken at the moment the project is made.
  ///
  /// A project created from a name alone holds no geometry, and a project with
  /// no geometry answers "no building" on every page: the design refuses, the
  /// drawing has nothing to draw, and the report has no design to print. The
  /// values below start at a plain three-by-two building and are his to change
  /// before he presses Create - visible in the form, not hidden in the code.
  final TextEditingController _xBays = TextEditingController(text: '3');
  final TextEditingController _xBay = TextEditingController(text: '5');
  final TextEditingController _yBays = TextEditingController(text: '2');
  final TextEditingController _yBay = TextEditingController(text: '6');
  final TextEditingController _floors = TextEditingController(text: '5');
  final TextEditingController _storeyH = TextEditingController(text: '3.1');
  final TextEditingController _columnSide = TextEditingController(text: '0.50');
  final TextEditingController _beamWidth = TextEditingController(text: '0.25');
  // Empty, and it stays empty until he writes in it. This is the one number in
  // the form that decides a design nobody asked it to decide: a project created
  // with 0.14 printed in the box was designed on 140 mm that no one entered and
  // no sheet ever showed. A field with no value is a gap the screens name; a
  // field with a value nobody wrote is a decision taken in his name.
  final TextEditingController _slabT = TextEditingController();
  // The two grades. The concrete's is the one the sheet prints on every design
  // page and the steel's is the one the bars are chosen against; both are his,
  // and a project without them refuses at the first slab.
  final TextEditingController _fcu = TextEditingController(text: '30');
  final TextEditingController _fy = TextEditingController(text: '420');
  /// The exposure section of table 4-11: a property of the environment, and the
  /// one answer the cover is read through. Null until he chooses, because a
  /// section is a claim about where the building stands and the app does not
  /// choose one for him.
  String? _section;
  /// What the building is used for: one question, and the code's table (4-1)
  /// answers the floor's live load from it.
  Occupancy? _use;
  /// The four dead-load components of the floor, blank on purpose. Each is his
  /// own number, and the sheet's cell is printed beside it so he recognises the
  /// field as the one he already fills.
  final Map<String, TextEditingController> _dead = <String, TextEditingController>{
    'finishes': TextEditingController(),
    'plaster': TextEditingController(),
    'partitions': TextEditingController(),
    'extra': TextEditingController(),
    'roofFinishes': TextEditingController(),
  };
  /// The concrete's own weight: a material fact, so it sits with the grades and
  /// not with the floor's loads. Normal-weight concrete is 25 kN/m3, and the
  /// field is his to change for a lightweight mix.
  final TextEditingController _gConc = TextEditingController(text: '25');
  /// The roof's three answers. Null until he answers them: a roof nobody
  /// described is not a flat roof, and the table's row changes with each one.
  bool? _roofAccessible;
  bool? _roofRigid;
  RoofSlope? _roofSlope;

  RoofAnswers? get _roof => (_roofAccessible == null ||
          _roofRigid == null ||
          _roofSlope == null)
      ? null
      : RoofAnswers(
          accessible: _roofAccessible!,
          rigid: _roofRigid!,
          slope: _roofSlope!,
        );
  List<Project> _projects = const <Project>[];
  bool _loading = true;
  bool _busy = false;

  /// Why the list could not be read, when it could not. Null while it can.
  String? _failure;

  bool _firstLoad = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The store is reached through the app scope, and an inherited lookup is
    // not allowed before initState finishes. The first read happens here, once.
    if (_firstLoad) {
      _firstLoad = false;
      _reload();
    }
  }

  @override
  void dispose() {
    // The page is going: the timer it armed goes with it, and a read that
    // answers later finds a different id and is not applied.
    _listTimer?.cancel();
    _listTimer = null;
    _readId++;
    for (final TextEditingController c in <TextEditingController>[
      _name, _xBays, _xBay, _yBays, _yBay, _floors, _storeyH,
      _columnSide, _beamWidth, _slabT, _fcu, _fy,
      ..._dead.values, _gConc,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(TextEditingController c) =>
      parseFieldNumber(c.text.trim().replaceAll(',', '.'));

  List<double>? _spans(TextEditingController count, TextEditingController bay) {
    final double? n = _num(count);
    final double? l = _num(bay);
    if (n == null || l == null || n < 1 || l <= 0) return null;
    return List<double>.filled(n.round(), l);
  }

  /// The reference building: a project that is designed the moment it opens.
  ///
  /// He asked to see the app working before typing nine numbers into four
  /// screens, and this is that building. It is made the same way his own is -
  /// through the store, so it is a file on the phone he can open, rename or
  /// delete - and then every number the engines read is written into it.
  ///
  /// Nothing here is a page of its own: the reference is the same screens with
  /// a building behind them, which is the only way it can show what the app
  /// does. The numbers come from the one builder the plate measurements use,
  /// so the building he opens is the building those were measured on.
  Future<void> _openReference() async {
    final AppState app = context.app;
    final AppTokens tokens = context.tokens;
    setState(() => _busy = true);
    final (Project p, SaveResult created) =
        await app.createProject(tr(kReferenceProjectName));
    writeReferenceValues(p);
    final SaveResult saved = created.ok ? await app.saveProject(p) : created;
    if (!mounted) return;
    setState(() => _busy = false);
    app.openProject(p);
    await _reload();
    if (!mounted) return;
    if (!saved.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(saved.failure!.sentence()),
          backgroundColor: tokens.fail,
        ),
      );
    }
  }

  /// The read, and the timer that gives up on it.
  ///
  /// `Future.timeout` keeps a Timer of its own and nothing cancels it when the
  /// page goes: a page closed while the list was still being read left a timer
  /// pending after its tree was disposed, and the test that closes the page
  /// caught it. The timer is this page's here, and dispose cancels it.
  Timer? _listTimer;

  /// Which read is the current one. An answer that lands after a newer read
  /// started, or after the page went, is not applied.
  int _readId = 0;

  /// Reads the projects, and says so when it cannot.
  ///
  /// It had no timeout and no catch: a `store.list()` that threw or never
  /// finished left `_loading` true, and the screen spun for ever under the
  /// sentence «Reading the projects from the files» with no way out. A screen
  /// that is waiting and a screen that is stuck looked the same, which is the
  /// defect: the spinner was reporting on what it did not know.
  Future<void> _reload() async {
    final AppState app = context.app;
    final Duration limit = widget.listTimeout;
    final int id = ++_readId;
    _listTimer?.cancel();

    List<Project>? listed;
    Object? failure;
    final Completer<void> settled = Completer<void>();
    void settle(List<Project>? value, Object? error) {
      if (settled.isCompleted) return;
      listed = value;
      failure = error;
      settled.complete();
    }

    _listTimer = Timer(limit, () {
      settle(
        null,
        TimeoutException('the list did not arrive in ${limit.inSeconds} s'),
      );
    });
    app.store.list().then(
      (List<Project> value) => settle(value, null),
      onError: (Object e) => settle(null, e),
    );

    await settled.future;
    _listTimer?.cancel();
    _listTimer = null;
    if (!mounted || id != _readId) return;

    final List<Project>? got = listed;
    if (got == null) {
      final Object? why = failure;
      final String reason = why is TimeoutException
          ? (why.message ?? 'the list did not arrive in ${limit.inSeconds} s')
          : '$why';
      setState(() {
        _loading = false;
        _failure = reason;
      });
      // Printed as well as shown: the box says what a person can act on, the
      // log keeps the object that came out of the store.
      debugPrint('projects: reading the list failed: $why');
      return;
    }
    setState(() {
      _projects = got;
      _loading = false;
      _failure = null;
    });
  }

  Future<void> _create() async {
    final AppState app = context.app;
    final AppTokens tokens = context.tokens;
    final String name = _name.text;
    setState(() => _busy = true);
    final (Project p, SaveResult saved) = await app.createProject(
      name,
      xSpans: _spans(_xBays, _xBay),
      ySpans: _spans(_yBays, _yBay),
      floors: _num(_floors)?.round(),
      storeyHeightM: _num(_storeyH),
      columnSideM: _num(_columnSide),
      beamWidthM: _num(_beamWidth),
      slabThicknessM: _num(_slabT),
      fcuMpa: _num(_fcu),
      fyMpa: _num(_fy),
      exposureSection: _section,
      occupancy: _use,
      finishesKnm2: _num(_dead['finishes']!),
      plasterKnm2: _num(_dead['plaster']!),
      partitionsKnm2: _num(_dead['partitions']!),
      extraDeadKnm2: _num(_dead['extra']!),
      roofFinishesKnm2: _num(_dead['roofFinishes']!),
      gConcKnm3: _num(_gConc),
      roof: _roof,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved.ok) _name.clear();
    await _reload();
    if (!mounted) return;
    // A failure is worth saying twice; a success is not. The banner above the
    // screen already carries «Saved» and stays until it is closed, so the
    // snackbar under it was the same sentence printed twice for one save.
    if (!saved.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(saved.failure!.sentence()),
          backgroundColor: tokens.fail,
        ),
      );
    }
  }

  /// The new-project form, in a sheet from the bottom.
  ///
  /// It was a block on the page, and nine fields on a 360-wide phone pushed the
  /// projects list under the fold: the list a man opens this page for was the
  /// part he had to scroll to find. The sheet keeps the page's first screen the
  /// list, and the form arrives when he asks for it.
  Future<void> _newProjectSheet() {
    final AppTokens tokens = context.tokens;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tokens.surface,
      builder: (BuildContext c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(tr('New project'),
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: tokens.text)),
              const SizedBox(height: 10),
              _NewProjectField(
                controller: _name,
                busy: _busy,
                onCreate: () => _createFromSheet(c),
                t: tokens,
              ),
              const SizedBox(height: 12),
              // Three questions, in the order he answers them: the building he
              // is holding, then what it is made of, then where it stands. The
              // first two are his before he opens the app; the third is what the
              // cover is read through, and it is the one nobody thinks to look
              // for on a page of inputs.
              _NewProjectBuilding(
                fields: <_NumField>[
                  _NumField('X bays', _xBays, ''),
                  _NumField('Bay length', _xBay, 'm'),
                  _NumField('Y bays', _yBays, ''),
                  _NumField('Bay length', _yBay, 'm'),
                  _NumField('Storeys', _floors, ''),
                  _NumField('Storey height', _storeyH, 'm'),
                  _NumField('Column side', _columnSide, 'm'),
                  _NumField('Beam width', _beamWidth, 'm'),
                  _NumField('Slab thickness', _slabT, 'm'),
                ],
                t: tokens,
              ),
              const SizedBox(height: 12),
              _NewProjectMaterials(fcu: _fcu, fy: _fy, gConc: _gConc, t: tokens),
              const SizedBox(height: 12),
              _NewProjectUse(
                use: _use,
                onChanged: (Occupancy? v) => setState(() => _use = v),
                dead: _dead,
                onDeadChanged: () => setState(() {}),
                t: tokens,
              ),
              const SizedBox(height: 12),
              _NewProjectRoof(
                accessible: _roofAccessible,
                rigid: _roofRigid,
                slope: _roofSlope,
                onAccessible: (bool? v) => setState(() => _roofAccessible = v),
                onRigid: (bool? v) => setState(() => _roofRigid = v),
                onSlope: (RoofSlope? v) => setState(() => _roofSlope = v),
                answers: _roof,
                t: tokens,
              ),
              const SizedBox(height: 12),
              _NewProjectPlace(
                section: _section,
                fcu: _fcu,
                fy: _fy,
                onChanged: (String? v) => setState(() => _section = v),
                t: tokens,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Close the sheet, then create.
  ///
  /// The sheet is closed first and by its own context. Creating a project
  /// opens it, and opening it moves the shell off this page - so the page that
  /// owned the sheet is unmounted by the time the create returns, its
  /// `if (!mounted) return` fires, and the pop after it never ran. The form
  /// stayed on the screen over a project that had already been made, which
  /// reads exactly like "إنشاء does nothing".
  Future<void> _createFromSheet(BuildContext sheet) async {
    Navigator.of(sheet).pop();
    await _create();
  }

  Future<void> _open(Project p) async {
    // Read the file, then open what was read: opening the object from the list
    // would show a project the phone's copy may no longer be.
    final AppState app = context.app;
    setState(() => _busy = true);
    try {
      final Project fresh = await app.store.read('${p.id}.json');
      if (!mounted) return;
      app.openProject(fresh);
    } on StorageFailure catch (e) {
      if (!mounted) return;
      app.lastSave = SaveResult.failed(e);
    }
    if (!mounted) return;
    setState(() => _busy = false);
  }

  Future<void> _rename(Project p) async {
    final AppState app = context.app;
    final TextEditingController c = TextEditingController(text: p.name);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(tr('Rename project')),
        content: TextField(controller: c, autofocus: true, decoration: InputDecoration(labelText: tr('Project name'))),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.of(context).pop(c.text), child: Text(tr('Rename'))),
        ],
      ),
    );
    c.dispose();
    if (name == null || name.trim().isEmpty) return;
    final (Project _, SaveResult saved) = await app.store.rename(p, name);
    app.lastSave = saved;
    await _reload();
  }

  Future<void> _delete(Project p) async {
    final AppState app = context.app;
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(trf('Delete {0}? Its file is removed from the phone.', <String>[p.name])),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr('Delete'))),
        ],
      ),
    );
    if (sure != true) return;
    final bool gone = await app.store.delete(p);
    app.lastSave = gone
        ? SaveResult.saved(DateTime.now())
        : SaveResult.failed(app.store.lastFailure!);
    if (app.project?.id == p.id) app.closeProject();
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[app, app.revision, app.valueRevision]),
      builder: (BuildContext context, Widget? _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: <Widget>[
                  Text(
                    tr('Projects'),
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: t.text),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('A project is created here and nowhere else.'),
                    style: TextStyle(fontSize: 12, color: t.muted),
                  ),
                  const SizedBox(height: 14),
                  _NewProjectButton(onTap: _busy ? null : _newProjectSheet, t: t),
                  const SizedBox(height: 8),
                  // A building he can open and read before typing nine numbers
                  // into four screens. Named as a reference and not as his own:
                  // a ready building that looked like his project would be a
                  // project he did not make.
                  _ReferenceButton(onTap: _busy ? null : _openReference, t: t),
                  const SizedBox(height: 16),

                  const SizedBox(height: 16),
                  if (_loading)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: <Widget>[
                          SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: t.muted)),
                          const SizedBox(height: 10),
                          Text(
                            tr('Reading the projects from the files'),
                            style: TextStyle(fontSize: 12, color: t.muted),
                          ),
                        ],
                      ),
                    )
                  else if (_failure != null)
                    _ReadFailure(
                      t: t,
                      detail: _failure!,
                      onRetry: _busy
                          ? null
                          : () {
                              setState(() {
                                _loading = true;
                                _failure = null;
                              });
                              _reload();
                            },
                    )
                  else if (_projects.isEmpty)
                    _Empty(t: t)
                  else
                    for (final Project p in _projects) ...<Widget>[
                      _ProjectRow(
                        project: p,
                        open: app.project?.id == p.id,
                        building: app.project?.id == p.id ? _buildingLine(app) : null,
                        onOpen: _busy ? null : () => _open(p),
                        onRename: _busy ? null : () => _rename(p),
                        onDelete: _busy ? null : () => _delete(p),
                        t: t,
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// The building behind the open project, from its own model. This is the
  /// line that proves the store loaded the project and not just its name.
  String _buildingLine(AppState app) {
    final m = app.model;
    if (m == null) {
      // The refusal names the fields that are missing, one by one: "no
      // building" told him nothing he could act on, and the gaps were three
      // fields he could not see from this page.
      final List<String> gaps = app.modelGaps;
      return '${tr('No building yet: the project holds no geometry')} — '
          '${tr('missing')}: ${gaps.map(gapName).join(' · ')}';
    }
    // Width and depth are named, not multiplied. "15.0 × 12.0" in an Arabic row
    // turns over - the two numbers and the sign are all neutral, so the run
    // takes the paragraph's direction and reads as the other building - and a
    // dimension read backwards is a wrong dimension.
    return trf('Floors {0} · width {1} m · depth {2} m', <String>[
      '${m.floors}',
      m.widthM.toStringAsFixed(1),
      m.depthM.toStringAsFixed(1),
    ]);
  }
}

class _NewProjectField extends StatelessWidget {
  const _NewProjectField({
    required this.controller,
    required this.busy,
    required this.onCreate,
    required this.t,
  });

  final TextEditingController controller;
  final bool busy;
  final VoidCallback onCreate;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: controller,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onCreate(),
            decoration: InputDecoration(
              labelText: tr('Project name'),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Pressable(
          onTap: busy ? null : onCreate,
          radius: 10,
          color: t.text,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                tr('Create'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: t.bg),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({
    required this.project,
    required this.open,
    required this.building,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
    required this.t,
  });

  final Project project;
  final bool open;
  final String? building;
  final VoidCallback? onOpen;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // The row looked like a card and answered nothing: a man tapped his
      // project's name and the app did nothing, which reads as a dead screen.
      // The whole row opens it; the small actions inside keep their own taps.
      onTap: onOpen,
      behavior: HitTestBehavior.opaque,
      child: Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: open ? t.ok : t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(open ? Icons.folder_open : Icons.folder_outlined, size: 16, color: open ? t.ok : t.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  project.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: t.text),
                ),
              ),
              if (open)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: t.ok.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: t.ok.withOpacity(0.35)),
                  ),
                  child: Text(
                    tr('Open'),
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: t.ok),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            building ?? _savedLine(project),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: t.muted, height: 1.35),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              _SmallAction(label: tr('Open'), onTap: onOpen, t: t),
              const SizedBox(width: 6),
              _SmallAction(label: tr('Rename'), onTap: onRename, t: t),
              const SizedBox(width: 6),
              _SmallAction(label: tr('Delete'), onTap: onDelete, t: t, danger: true),
            ],
          ),
        ],
      ),
      ),
    );
  }

  String _savedLine(Project p) => trf(
        'Last saved {0}',
        <String>[
          // Isolated, so a date and a clock do not swap ends in an Arabic row.
          '\u2066${p.modified.year}-${p.modified.month.toString().padLeft(2, '0')}-${p.modified.day.toString().padLeft(2, '0')} '
              '${p.modified.hour.toString().padLeft(2, '0')}:${p.modified.minute.toString().padLeft(2, '0')}\u2069',
        ],
      );
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.label, required this.onTap, required this.t, this.danger = false});

  final String label;
  final VoidCallback? onTap;
  final AppTokens t;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      radius: 8,
      color: t.surfaceAlt,
      border: Border.all(color: danger ? t.fail.withOpacity(0.4) : t.border),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: SizedBox(
        height: 28,
        child: Center(
          child: Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: danger ? t.fail : t.text),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.t});

  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border),
      ),
      child: Text(
        tr('No projects yet'),
        style: TextStyle(fontSize: 12, color: t.muted, height: 1.5),
      ),
    );
  }
}


/// The list could not be read. It says so, and it offers the one thing that
/// helps: reading it again.
class _ReadFailure extends StatelessWidget {
  const _ReadFailure({required this.t, required this.detail, this.onRetry});

  final AppTokens t;
  final String detail;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.fail),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            tr('The projects could not be read'),
            style: TextStyle(fontSize: 13, color: t.fail, height: 1.4),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: TextStyle(fontSize: 11.5, color: t.muted, height: 1.4),
          ),
          const SizedBox(height: 10),
          Pressable(
            onTap: onRetry,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(tr('Try again'), style: const TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

/// One number in the new-project form: the label above the field, the unit
/// beside it. Two to a row at 360 points, one when the phone is narrower.
class _NumField {
  const _NumField(this.label, this.controller, this.unit);
  final String label;
  final TextEditingController controller;
  final String unit;
}

class _NewProjectBuilding extends StatelessWidget {
  const _NewProjectBuilding({required this.fields, required this.t});

  final List<_NumField> fields;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: tr('Building'),
      subtitle: tr('The numbers every design below is built on'),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final _NumField f in fields)
            SizedBox(
              width: 140,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('${tr(f.label)}${f.unit.isEmpty ? '' : ' (${f.unit})'}',
                      style: TextStyle(fontSize: 11, color: t.muted)),
                  const SizedBox(height: 2),
                  TextField(
                    key: ValueKey<String>('new-${f.label}-${f.unit}'),
                    controller: f.controller,
                    textAlign: TextAlign.center,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: t.text),
                    decoration: const InputDecoration(isDense: true),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}


/// The one door to the new-project sheet.
class _NewProjectButton extends StatelessWidget {
  const _NewProjectButton({required this.onTap, required this.t});

  final VoidCallback? onTap;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      radius: 12,
      color: t.text,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(Icons.add, size: 16, color: t.bg),
          const SizedBox(width: 8),
          Text(
            tr('New project'),
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, color: t.bg),
          ),
        ],
      ),
    );
  }
}

/// The reference building's button: the second door on this page, and the only
/// one that opens a project already designed.
///
/// It is drawn as an outline rather than as the page's solid action, because
/// the solid one makes a project of his and this one opens a building that
/// already exists.
class _ReferenceButton extends StatelessWidget {
  const _ReferenceButton({required this.onTap, required this.t});

  final VoidCallback? onTap;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      radius: 12,
      color: t.surfaceAlt,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(Icons.auto_awesome_outlined, size: 16, color: t.text),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              tr('Reference building - 15x12 m, 5 storeys'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w600, color: t.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// The second question: what the building is made of.
class _NewProjectMaterials extends StatelessWidget {
  const _NewProjectMaterials({
    required this.fcu,
    required this.fy,
    required this.gConc,
    required this.t,
  });

  final TextEditingController fcu;
  final TextEditingController fy;
  final TextEditingController gConc;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: tr('The concrete and the steel'),
      subtitle: tr('the two grades every design below is held to'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: _box(context, 'Concrete fcu', 'MPa', fcu)),
              const SizedBox(width: 8),
              Expanded(child: _box(context, 'Steel fy', 'MPa', fy)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: _box(context, 'Concrete unit weight', 'kN/m3', gConc),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Loads!${LoadsInputs.cells['gConc']}',
                    style: TextStyle(fontSize: 9.5, color: t.faint)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _box(
      BuildContext context, String label, String unit, TextEditingController c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('${tr(label)} ($unit)',
            style: TextStyle(fontSize: 11, color: t.muted)),
        const SizedBox(height: 2),
        TextField(
          key: ValueKey<String>('new-grade-$label'),
          controller: c,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: TextStyle(
              fontSize: 14, fontWeight: FontWeight.w600, color: t.text),
          decoration: const InputDecoration(isDense: true),
        ),
      ],
    );
  }
}

/// The third question: where it stands, which is what the cover is read through.
///
/// The cover the tables give for this section and these grades is printed under
/// the list before anything is written, so the number the project starts with is
/// a number he has seen and can change on the inputs page - not one the app
/// chose in the dark.
class _NewProjectPlace extends StatelessWidget {
  const _NewProjectPlace({
    required this.section,
    required this.fcu,
    required this.fy,
    required this.onChanged,
    required this.t,
  });

  final String? section;
  final TextEditingController fcu;
  final TextEditingController fy;
  final ValueChanged<String?> onChanged;
  final AppTokens t;

  CoverInputs? get _covers {
    final double? g = parseFieldNumber(fcu.text.trim().replaceAll(',', '.'));
    final double? s = parseFieldNumber(fy.text.trim().replaceAll(',', '.'));
    if (section == null || g == null || s == null) return null;
    final Project probe = Project(name: '_', modules: <String, Map<String, dynamic>>{
      'cover': <String, dynamic>{kCrackSectionKey: section},
      'slab': <String, dynamic>{'fcu': g, 'fy': s, 'barDia': 12.0},
    });
    return coverReadiness(ProjectInputs(project: probe)).covers;
  }

  @override
  Widget build(BuildContext context) {
    final CoverInputs? covers = _covers;
    return SectionCard(
      title: tr('Where it stands'),
      subtitle: tr('the section of table 4-11 the building stands in: the '
          'cover is read through it'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DropdownButtonFormField<String>(
            key: const ValueKey<String>('new-exposure-section'),
            initialValue: section ?? '',
            isDense: true,
            decoration: InputDecoration(
              labelText: tr('Exposure section'),
              isDense: true,
            ),
            items: <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(
                  value: '', child: Text(tr('not set'))),
              for (final ExposureSection e in ExposureSection.values)
                DropdownMenuItem<String>(
                    value: e.name,
                    child: Text(
                        tr('Section {0}').replaceAll('{0}', '${e.number}'))),
            ],
            onChanged: (String? v) => onChanged((v ?? '').isEmpty ? null : v),
          ),
          if (covers != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              trf('the cover this section gives: column {0} · beam {1} · '
                  'slab {2} · footing {3} mm', <String>[
                '${covers.columnMm.round()}',
                '${covers.beamMm.round()}',
                '${covers.slabMm.round()}',
                '${covers.footingMm.round()}',
              ]),
              style: TextStyle(fontSize: 11, color: t.muted, height: 1.35),
            ),
          ],
        ],
      ),
    );
  }
}

/// The use of the building, and what it does and does not fill.
///
/// One question, because nobody knows his finishes load before he has drawn
/// anything - and the code already states the floor's live load for the use. The
/// eight loads the chain is made of are printed under it with what this choice
/// gives each one: the live load the table states, and the seven it does not,
/// which stay blank and are named on the card rather than filled with a number
/// nobody entered.
class _NewProjectUse extends StatelessWidget {
  const _NewProjectUse({
    required this.use,
    required this.onChanged,
    required this.dead,
    required this.onDeadChanged,
    required this.t,
  });

  final Occupancy? use;
  final ValueChanged<Occupancy?> onChanged;

  /// The four dead-load components, by the key the loads page writes. Blank
  /// until he types them: the app does not choose a load for his building.
  final Map<String, TextEditingController> dead;
  final VoidCallback onDeadChanged;
  final AppTokens t;

  static const List<(String, String)> kDead = <(String, String)>[
    ('finishes', 'Floor finishes'),
    ('plaster', 'Soffit plaster'),
    ('partitions', 'Partitions'),
    ('extra', 'Other dead load'),
    ('roofFinishes', 'Roof finishes'),
  ];

  /// The eight loads the chain is made of, in the loads page's own order.
  static const List<(String, String)> kLoads = <(String, String)>[
    ('gConc', 'Concrete unit weight'),
    ('finishes', 'Floor finishes'),
    ('plaster', 'Soffit plaster'),
    ('partitions', 'Partitions'),
    ('extra', 'Other dead load'),
    ('roofFinishes', 'Roof finishes'),
    ('live', 'Live load, floors'),
    ('roofLive', 'Live load, roof'),
  ];

  @override
  Widget build(BuildContext context) {
    final double? live = use?.floorKnm2;
    return SectionCard(
      title: tr('What the building is used for'),
      subtitle: tr('one answer: the code states the floor live load for the use'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DropdownButtonFormField<String>(
            key: const ValueKey<String>('new-occupancy'),
            initialValue: use?.name ?? '',
            isDense: true,
            decoration: InputDecoration(
                labelText: tr('Use'), isDense: true),
            items: <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(value: '', child: Text(tr('not set'))),
              for (final Occupancy o in Occupancy.values)
                DropdownMenuItem<String>(
                    value: o.name, child: Text(tr(o.labelKey))),
            ],
            onChanged: (String? v) {
              if (v == null || v.isEmpty) {
                onChanged(null);
                return;
              }
              for (final Occupancy o in Occupancy.values) {
                if (o.name == v) onChanged(o);
              }
            },
          ),
          if (use != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(use!.source,
                style: TextStyle(fontSize: 10.5, color: t.muted, height: 1.3)),
          ],
          const SizedBox(height: 10),
          // The four the code's table does not state, as his own numbers. The
          // cell is printed beside each one: it is the field he already fills
          // in the sheet, and he should recognise it before he types in it.
          for (final (String key, String label) in kDead)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(tr(label),
                            style: TextStyle(fontSize: 11.5, color: t.text)),
                        Text('Loads!${LoadsInputs.cells[key]}',
                            style: TextStyle(fontSize: 9.5, color: t.faint)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 84,
                    child: TextField(
                      key: ValueKey<String>('new-dead-$key'),
                      controller: dead[key],
                      textAlign: TextAlign.end,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: t.text),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: tr('not stated'),
                        hintStyle: TextStyle(fontSize: 10, color: t.faint),
                      ),
                      onChanged: (_) => onDeadChanged(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 4),
                    child: Text('kN/m2',
                        style: TextStyle(fontSize: 9.5, color: t.muted)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          for (final (String key, String label) in kLoads)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(tr(label),
                        style: TextStyle(fontSize: 11, color: t.text)),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 118,
                    child: Text(
                      key == 'live'
                          ? (live == null
                              ? tr('with the use')
                              : '${live.toStringAsFixed(1)} kN/m2')
                          : (dead[key] != null
                              ? (dead[key]!.text.trim().isEmpty
                                  ? tr('blank - the card names it')
                                  : '${dead[key]!.text.trim()} kN/m2')
                              : tr('blank - the card names it')),
                      textAlign: TextAlign.end,
                      style: TextStyle(
                          fontSize: 10.5,
                          color: key == 'live' && live != null
                              ? t.text
                              : t.faint,
                          height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The roof: three answers, and the row of table (4-1) they pick.
///
/// The roof's live load is not one question. The table divides by whether the
/// roof can be reached, whether it is rigid or flexible, and its slope - and a
/// roof nobody described is not a flat roof, so the three are asked together and
/// the row is shown as it is picked. Where the table gives a range instead of a
/// number, the form says so: the engineer chooses inside it, on the loads page.
class _NewProjectRoof extends StatelessWidget {
  const _NewProjectRoof({
    required this.accessible,
    required this.rigid,
    required this.slope,
    required this.onAccessible,
    required this.onRigid,
    required this.onSlope,
    required this.answers,
    required this.t,
  });

  final bool? accessible;
  final bool? rigid;
  final RoofSlope? slope;
  final ValueChanged<bool?> onAccessible;
  final ValueChanged<bool?> onRigid;
  final ValueChanged<RoofSlope?> onSlope;
  final RoofAnswers? answers;
  final AppTokens t;

  Widget _chips<T>({
    required String label,
    required List<(T, String, String)> options,
    required T? value,
    required ValueChanged<T?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 96,
            child: Text(label, style: TextStyle(fontSize: 11.5, color: t.text)),
          ),
          for (final (T v, String key, String chip) in options)
            ChoiceChip(
              key: ValueKey<String>('new-roof-$key'),
              label: Text(tr(chip), style: TextStyle(fontSize: 11)),
              selected: value == v,
              onSelected: (_) => onChanged(v),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final LiveLoadRow? row = answers?.row;
    final double? live = answers?.liveKnm2;
    // What the three answers give, said before he presses Create: the row, its
    // page and its figure - or the answer that is still missing, named.
    final String state;
    if (accessible == null) {
      state = tr('answer whether the roof can be reached');
    } else if (rigid == null) {
      state = tr('answer whether the roof is rigid or flexible');
    } else if (slope == null) {
      state = tr('answer the slope band of the roof');
    } else if (row == null) {
      state = tr('table 4-1 has no row for these three answers');
    } else if (live == null) {
      state = trf('table 4-1 gives a range here, not a number: the loads page '
          'takes the value ({0})', <String>['${row.en} · ${row.page}']);
    } else {
      state = trf('{0} kN/m2 · {1} · {2}',
          <String>['${live.toStringAsFixed(1)}', row.en, row.page]);
    }

    return SectionCard(
      title: tr('The roof'),
      subtitle: tr('three answers pick the roof load from table 4-1'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _chips<bool>(
            label: tr('Can it be reached?'),
            options: <(bool, String, String)>[
              (true, 'accessible-yes', 'yes'),
              (false, 'accessible-no', 'no'),
            ],
            value: accessible,
            onChanged: onAccessible,
          ),
          _chips<bool>(
            label: tr('Rigid or flexible?'),
            options: <(bool, String, String)>[
              (true, 'rigid', 'rigid'),
              (false, 'flexible', 'flexible'),
            ],
            value: rigid,
            onChanged: onRigid,
          ),
          _chips<RoofSlope>(
            label: tr('Slope'),
            options: <(RoofSlope, String, String)>[
              (RoofSlope.flat, 'flat', 'flat'),
              (RoofSlope.upTo06, 'to06', 'up to tan a = 0.60'),
              (RoofSlope.over06, 'over06', 'over tan a = 0.60'),
            ],
            value: slope,
            onChanged: onSlope,
          ),
          const SizedBox(height: 2),
          Text(state,
              style: TextStyle(
                  fontSize: 10.5,
                  color: live == null ? t.warn : t.muted,
                  height: 1.3)),
        ],
      ),
    );
  }
}
