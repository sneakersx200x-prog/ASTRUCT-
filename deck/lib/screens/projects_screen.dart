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
import 'package:flutter/material.dart';

import '../engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
import '../state/app_state.dart';
import '../state/project_files.dart';
import '../state/project_store.dart';
import '../theme/tokens.dart';
import '../widgets/pressable.dart';
import '../widgets/save_banner.dart';
import 'loads/loads_screen.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({Key? key}) : super(key: key);

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final TextEditingController _name = TextEditingController();
  List<Project> _projects = const <Project>[];
  bool _loading = true;
  bool _busy = false;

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
    _name.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final AppState app = context.app;
    final List<Project> listed = await app.store.list();
    if (!mounted) return;
    setState(() {
      _projects = listed;
      _loading = false;
    });
  }

  Future<void> _create() async {
    final AppState app = context.app;
    final AppTokens tokens = context.tokens;
    final String name = _name.text;
    setState(() => _busy = true);
    final (Project p, SaveResult saved) = await app.createProject(name);
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved.ok) _name.clear();
    await _reload();
    if (!mounted) return;
    // A confirmation he can read, not a dialog that closes on silence. The
    // banner above the screen carries the same answer and stays until closed.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(saved.ok ? '${tr('Saved')} · ${p.name}' : saved.failure!.sentence()),
        backgroundColor: saved.ok ? tokens.ok : tokens.fail,
      ),
    );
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
            const SaveBanner(),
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
                  _NewProjectField(
                    controller: _name,
                    busy: _busy,
                    onCreate: _create,
                    t: t,
                  ),
                  const SizedBox(height: 16),
                  if (_loading)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: t.muted))),
                    )
                  else if (_projects.isEmpty)
                    _Empty(t: t)
                  else
                    for (final Project p in _projects) ...<Widget>[
                      _ProjectRow(
                        project: p,
                        open: app.project?.id == p.id,
                        building: app.project?.id == p.id ? _buildingLine(app, p).dims : null,
                        mark: app.project?.id == p.id ? _buildingLine(app, p).mark : null,
                        markName: app.project?.id == p.id ? _buildingLine(app, p).markName : null,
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

  /// The building behind the open project, from the project's own record.
  ///
  /// Not from `AppState.model`: that returns null while the project has not
  /// entered its loads, and this card used to replace a man's dimensions with
  /// that refusal. A man opening his list of projects wants to see his
  /// projects; a missing load is a mark beside the dimensions, not their place.
  ///
  /// The geometry is read from the same keys `AppState.model` reads, so the
  /// card and the design cannot disagree about how many floors there are.
  ({String dims, String? mark, String? markName}) _buildingLine(
      AppState app, Project p) {
    final List<double> x = p.numbers('model', 'xSpans', const <double>[]);
    final List<double> y = p.numbers('model', 'ySpans', const <double>[]);
    final double? floors = p.maybeNumber('model', 'floors');
    if (x.isEmpty || y.isEmpty || floors == null) {
      return (
        dims: tr('No building yet: the project holds no geometry'),
        mark: null,
        markName: null,
      );
    }
    final double width = x.fold(0.0, (double a, double b) => a + b);
    final double depth = y.fold(0.0, (double a, double b) => a + b);
    // Width and depth are named, not multiplied. "15.0 × 12.0" in an Arabic row
    // turns over - the two numbers and the sign are all neutral, so the run
    // takes the paragraph's direction and reads as the other building - and a
    // dimension read backwards is a wrong dimension.
    final String dims = trf('Floors {0} · width {1} m · depth {2} m', <String>[
      floors.round().toString(),
      width.toStringAsFixed(1),
      depth.toStringAsFixed(1),
    ]);
    // The reason, by key, so the mark says what is missing rather than that
    // something is. The geometry is here, so every remaining gap is an input
    // the design needs and the project has not entered. The count comes first
    // and one key follows it: eleven keys on a card 390 px wide ran off the end
    // of two lines and the reader saw an ellipsis instead of a reason.
    final List<String> gaps = app.modelGaps;
    // The name of the first missing input is a widget of its own, not the tail
    // of one sentence: a field's name that wraps between its two words reads as
    // two different fields, and «وزن المكعب / للخرسانة» on two lines is exactly
    // that. It is one line or it is cut with an ellipsis, whole.
    return (
      dims: dims,
      mark: gaps.isEmpty
          ? null
          : trf('loads missing ({0}) · enter them on the loads screen ·',
              <String>['${gaps.length}']),
      markName: gaps.isEmpty ? null : _gapName(gaps.first),
    );
  }
}

/// The engineer's name for a missing input, not the key it is stored under.
///
/// The keys the design reports (`loads.gConc`, `wall.brick`) are for the
/// project file. A card a man reads says «معامل الخرسانة gConc», and the label
/// is the same one the loads screen prints, read from the same list - a second
/// spelling of a field's name is a second name for the same field.
String _gapName(String gap) {
  if (gap.startsWith('loads.')) {
    final String key = gap.substring('loads.'.length);
    for (final LoadsField f in kLoadsFields) {
      if (f.key == key) return tr(f.labelEn);
    }
  }
  if (gap.startsWith('wall.')) {
    final String key = gap.substring('wall.'.length);
    if (key == 'brick') return tr('Brick');
    for (final LoadsField f in kWallFields) {
      if (f.key == key) return tr(f.labelEn);
    }
  }
  // A key with no label is printed as it is: a name nobody has written yet is
  // better than a name invented here.
  return gap;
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
    this.mark,
    this.markName,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
    required this.t,
  });

  final Project project;
  final bool open;
  final String? building;

  /// What the design is still waiting for, beside the dimensions: the project
  /// has its geometry and has not entered a load, and the card says which.
  final String? mark;

  /// The first missing input by name, kept apart from [mark] so it wraps as a
  /// unit: a field's name broken between its words reads as two fields.
  final String? markName;
  final VoidCallback? onOpen;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          if (mark != null) ...<Widget>[
            const SizedBox(height: 3),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  mark!,
                  style: TextStyle(fontSize: 10.5, color: t.amber, height: 1.3),
                ),
                if (markName != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 190),
                    child: Text(
                      ' ${markName!}',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: t.amber, height: 1.3),
                    ),
                  ),
              ],
            ),
          ],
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
