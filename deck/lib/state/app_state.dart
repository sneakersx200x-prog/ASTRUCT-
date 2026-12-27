import 'package:flutter/material.dart';

import '../data/models.dart';
import '../engine/design/model/building_model.dart';
import '../engine/input/loads/load_model.dart';
import '../engine/input/loads/loads_inputs.dart';
import '../engine/input/loads/wall_load.dart';
import '../engine/input/materials/material_tables.dart';
import '../engine/input/project/project.dart';
import '../engine/input/text/language.dart';
import '../theme/tokens.dart';
import 'project_files.dart';
import 'project_store.dart';

/// Single source of truth for UI state (theme, language, navigation, widgets).
class AppState extends ChangeNotifier {
  AppState({
    this.isAr = false,
    this.themeMode = ThemeMode.dark,
    this.webFonts = true,
    ProjectStore? store,
  }) : store = store ?? ProjectStore() {
    // The engine's own words read the language from the input layer, not from
    // this object: every tr() in the app would answer in English while the
    // screen was Arabic, which is what the first render of this page showed.
    currentLanguage = isAr ? 'ar' : 'en';
  }

  /// false in tests / offline builds: skip google_fonts.
  final bool webFonts;

  ThemeMode themeMode;
  bool isAr;
  String navId = 'dashboard';
  DonutMode donutMode = DonutMode.concrete;

  final Set<PlanLayer> planLayers = <PlanLayer>{
    PlanLayer.grid,
    PlanLayer.slabs,
    PlanLayer.beams,
    PlanLayer.columns,
    PlanLayer.dims,
  };

  bool get isDark => themeMode == ThemeMode.dark;

  // ---------------------------------------------------------------- projects
  //
  // The project that is open, and the phone's store behind it.
  //
  // The old app kept the open project's name in one place and the numbers the
  // engines used in another, so a screen could say a project was open while the
  // engine held the one before it. Here the store's active project and this
  // field are the same object: [openProject] sets both, and [model] is read
  // from that project every time it is asked for - there is no second copy to
  // fall out of step.

  /// The phone's projects. A screen lists, creates, renames and deletes through
  /// this, never through the file layer.
  final ProjectStore store;

  Project? _project;

  /// The project that is open, or null when none is. Never a sample: a sample
  /// that looks open is a project he did not make.
  Project? get project => _project;

  /// Bumped whenever the open project changes hands: opened, created, renamed,
  /// deleted. A screen listens to this to rebuild, and to [valueRevision] to
  /// follow a number being typed.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final ValueNotifier<int> valueRevision = ValueNotifier<int>(0);

  /// The answer to the last save, so a banner can say "اتحفظ" or name the step
  /// that failed. Null before the first save of this session.
  SaveResult? lastSave;

  /// Why storage is not working, in the platform's own words, or null when it
  /// is. A project that cannot be kept says so; it does not pretend.
  StorageFailure? get storageError => store.lastFailure;

  /// Opens [p]: it becomes the active project of the store and of this state,
  /// and everything that reads the project reads this one from now on.
  void openProject(Project p) {
    _project = p;
    store.setActive(p);
    lastSave = null;
    revision.value++;
    valueRevision.value++;
    notifyListeners();
  }

  /// Closes the open project: nothing is open afterwards, and no sample takes
  /// its place.
  void closeProject() {
    _project = null;
    store.setActive(null);
    revision.value++;
    valueRevision.value++;
    notifyListeners();
  }

  /// Creates an empty project and opens it. The answer says whether the phone
  /// kept it: a project the list will not show is not a project that was made.
  Future<(Project, SaveResult)> createProject(String name) async {
    final (Project p, SaveResult saved) = await store.create(name);
    openProject(p);
    lastSave = saved;
    notifyListeners();
    return (p, saved);
  }

  /// Writes the open project. The result is the answer, and it is also kept in
  /// [lastSave] for whatever is on screen when it lands.
  Future<SaveResult> saveProject([Project? p]) async {
    final Project? target = p ?? _project;
    if (target == null) {
      final SaveResult none = SaveResult.failed(StorageFailure(
        'save',
        store.folderPath ?? '(no folder)',
        'no project is open',
      ));
      lastSave = none;
      notifyListeners();
      return none;
    }
    final SaveResult result = await store.save(target);
    lastSave = result;
    notifyListeners();
    return result;
  }

  /// Writes a value into the open project and saves it, so what a screen shows
  /// after a keystroke is what the phone holds. Returns the save's answer.
  Future<SaveResult> writeValue(String module, String key, Object? value) async {
    final Project? p = _project;
    if (p == null) {
      return saveProject();
    }
    p.setValue(module, key, value);
    valueRevision.value++;
    return saveProject(p);
  }

  /// The building the open project holds, read from its own saved geometry.
  ///
  /// Null when the project holds no geometry: a model made of the app's
  /// defaults is a building he never entered, and every number drawn from it
  /// would be a number about someone else's building. A screen with no model
  /// says which input it is waiting for.
  /// The project's own loads, or null when it has not entered them.
  ///
  /// The reference model - live 2.00 kN/m2 - is not a substitute here. A design
  /// on it is a design of a building nobody described, and the model refuses
  /// instead of designing on a number the engineer never typed. The seven keys
  /// the loads screen writes are the seven this reads.
  LoadModel? _loadsFor(Project p) {
    final double tSlab = p.maybeNumber('model', 'slabThicknessM')!;
    final r = loadsInputsFromProject(p, slabThicknessMm: tSlab * 1000);
    if (r.inputs == null) return null;
    // The wall's weight is computed from the brick, the thickness and the
    // plaster, not taken from the reference model: a single number for every
    // wall is a wall nobody described.
    final wall = _wallFor(p);
    if (wall == null) return null;
    return LoadModel.of(
      r.inputs!,
      slabThicknessM: tSlab,
      wallKnm2: wall,
      // The wall's clear height is the storey height less the deepest beam on
      // its line, and that beam depth comes from the frame's own answer
      // (`beamDepthByJoint`). Until that map is wired the height is not known,
      // and null is the honest value: the reference workbook's 2.96 m was a
      // height for a building nobody described, and a wall weighed on it is a
      // load for another building.
      wallHeightM: null,
    );
  }

  /// The wall's weight per square metre, or null while its three inputs are
  /// not all held.
  double? _wallFor(Project p) {
    final String? id = p.value<String>('wall', 'brick');
    final BrickType? brick = id == null ? null : BrickType.byId(id);
    final double? t = p.maybeNumber('wall', 'thicknessMm');
    final double? plaster = p.maybeNumber('wall', 'plasterMm');
    if (brick == null || t == null || plaster == null) return null;
    return wallLoadKnm2(brick: brick, thicknessMm: t, plasterMm: plaster);
  }

  BuildingModel? get model {
    final Project? p = _project;
    if (p == null) return null;
    // Not one of these is filled in when the project does not hold it. Each of
    // them used to have a default here (1 floor, 0.50 m column, 0.25 m beam,
    // 0.14 m slab, 3.1 m storey) and a design ran on the app's own building
    // while the screen said nothing. The gaps are named instead.
    if (modelGaps.isNotEmpty) return null;
    final List<double> xSpans = p.numbers('model', 'xSpans', const <double>[]);
    final List<double> ySpans = p.numbers('model', 'ySpans', const <double>[]);
    final List<double> heights = p.numbers('model', 'storeyHeights', const <double>[]);
    final int floors = p.maybeNumber('model', 'floors')!.round();
    return BuildingModel(
      xSpans: xSpans,
      ySpans: ySpans,
      floors: floors < 1 ? 1 : floors,
      storeyHeightM: heights.first,
      storeyHeights: heights,
      columnSideM: p.maybeNumber('model', 'columnSideM')!,
      beamWidthM: p.maybeNumber('model', 'beamWidthM')!,
      slabThicknessM: p.maybeNumber('model', 'slabThicknessM')!,
      // The project's own loads, or null. `_loadsFor` reads the eight keys the
      // loads screen writes and the three the wall card writes, and returns
      // null when one is missing - there is no fallback to the workbook's
      // reference model here. This comment used to say the opposite, from the
      // line that passed `LoadModel.reference()`; a reader (or a porting
      // agent) who trusts a comment over the code reads a fallback that is
      // gone.
      loads: _loadsFor(p),
    );
  }

  /// Every input the open project is missing before a model exists, named. A
  /// screen prints these instead of a design. A building designed on a default
  /// column side is a building nobody described, so nothing is filled in here:
  /// the gap is the answer.
  List<String> get modelGaps {
    final Project? p = _project;
    if (p == null) return const <String>['project'];
    final List<String> gaps = <String>[];
    if (p.numbers('model', 'xSpans', const <double>[]).isEmpty) gaps.add('xSpans');
    if (p.numbers('model', 'ySpans', const <double>[]).isEmpty) gaps.add('ySpans');
    if (p.maybeNumber('model', 'floors') == null) gaps.add('floors');
    if (p.numbers('model', 'storeyHeights', const <double>[]).isEmpty) gaps.add('storeyHeights');
    if (p.maybeNumber('model', 'columnSideM') == null) gaps.add('columnSideM');
    if (p.maybeNumber('model', 'beamWidthM') == null) gaps.add('beamWidthM');
    if (p.maybeNumber('model', 'slabThicknessM') == null) gaps.add('slabThicknessM');
    // The loads are inputs of the building, not of one design: a project that
    // has not entered them has no model to design on, and the gaps say which
    // key is missing rather than a design appearing on 2.00 kN/m2.
    if (p.maybeNumber('model', 'slabThicknessM') != null) {
      final tSlab = p.maybeNumber('model', 'slabThicknessM')!;
      gaps.addAll(
        loadsInputsFromProject(p, slabThicknessMm: tSlab * 1000).missing,
      );
      if (p.value<String>('wall', 'brick') == null) gaps.add('wall.brick');
      if (p.maybeNumber('wall', 'thicknessMm') == null) gaps.add('wall.thicknessMm');
      if (p.maybeNumber('wall', 'plasterMm') == null) gaps.add('wall.plasterMm');
    }
    return gaps;
  }

  /// True when the project holds its own loads. The model's load model is the
  /// engine's reference one until the loads screen writes the project's own,
  /// and a design run on reference loads is a design of a building he did not
  /// describe - so a screen that designs asks this first.
  bool get hasLoads => _project?.has('loads', 'live') ?? false;

  void toggleTheme() {
    themeMode = isDark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setArabic(bool value) {
    if (isAr == value) return;
    isAr = value;
    currentLanguage = value ? 'ar' : 'en';
    notifyListeners();
  }

  void setNav(String id) {
    if (navId == id) return;
    navId = id;
    notifyListeners();
  }

  void setDonut(DonutMode mode) {
    if (donutMode == mode) return;
    donutMode = mode;
    notifyListeners();
  }

  void togglePlanLayer(PlanLayer layer) {
    if (!planLayers.remove(layer)) {
      planLayers.add(layer);
    }
    notifyListeners();
  }
}

/// Makes [AppState] available to the whole widget tree.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({Key? key, required AppState state, required Widget child})
      : super(key: key, notifier: state, child: child);

  static AppState of(BuildContext context) {
    final AppScope? scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in the widget tree');
    return scope!.notifier!;
  }
}

enum ScreenClass { mobile, tablet, desktop }

extension AppContext on BuildContext {
  AppState get app => AppScope.of(this);
  bool get isAr => AppScope.of(this).isAr;
  String tr(String en, String ar) => AppScope.of(this).isAr ? ar : en;
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;

  /// Window class: < 720 mobile (bottom nav), < 1280 tablet (rail), else desktop.
  ScreenClass get screenClass {
    final double w = MediaQuery.sizeOf(this).width;
    if (w >= 1280) return ScreenClass.desktop;
    if (w >= 720) return ScreenClass.tablet;
    return ScreenClass.mobile;
  }
}
