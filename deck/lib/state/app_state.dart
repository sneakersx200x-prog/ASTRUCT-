import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';

import '../app_version.dart';
import '../diagnostics/crash_log.dart';

import '../data/models.dart';
import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_from_project.dart'
    show wallsOf, wallsWithTheirSeismicFlag;
import '../plan_editor/plan_source.dart' show planSourceOf;
import '../engine/design/model/loads_of_project.dart';
import '../engine/input/loads/load_model.dart';
import '../engine/input/loads/loads_inputs.dart';
import '../engine/input/project/project.dart';
import '../engine/input/covers/cover_inputs.dart';
import '../engine/input/loads/occupancy.dart';
import '../engine/input/project/crack_section.dart';
import '../engine/input/project/project_inputs.dart';
import '../engine/results/checks_for_model.dart';
import '../engine/design/misc/line_frame.dart';
import '../engine/design/column/column_engine.dart';
import '../engine/results/lateral_cases.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/design/model/footings_for_3d.dart';
import '../engine/design/column/effective_length.dart';
import '../engine/design/misc/frame3_for_model.dart';
import '../engine/design/misc/frame_beam_pass.dart' show beamDesignsFor;
import '../engine/design/loads/beam_loads.dart' show BeamLineDesign;
import '../engine/results/footing_seismic.dart';
import '../engine/results/project_reading.dart';
import '../l10n/l10n.dart' show tr;
import '../plate_kernel/bridge/model_rows.dart' show beamRowsForModel;
import '../plate_kernel/bridge/plate_bridge.dart' show BeamRow;
import '../engine/results/required_inputs.dart';
import '../engine/input/project/soil_inputs.dart' show setSoilNumber;
import '../engine/input/project/footings_inputs.dart'
    show kFootingsModule, kServiceRatioKey, kServiceRatioOverrideKey;
import '../engine/input/text/language.dart';
import '../theme/tokens.dart';
import 'project_files.dart';
import 'project_store.dart';
import 'settings_store.dart';

/// Single source of truth for UI state (theme, language, navigation, widgets).
class AppState extends ChangeNotifier {
  AppState({
    this.isAr = false,
    this.themeMode = ThemeMode.dark,
    this.webFonts = true,
    this.computeOffMain = false,
    ProjectStore? store,
    this.settings,
    this.units = 'm',
  }) : store = store ?? ProjectStore() {
    // The engine's own words read the language from the input layer, not from
    // this object: every tr() in the app would answer in English while the
    // screen was Arabic, which is what the first render of this page showed.
    currentLanguage = isAr ? 'ar' : 'en';
  }

  /// The app as the phone left it, read once at launch.
  ///
  /// This is the other half of [SettingsStore]: a language and a theme that are
  /// written on every change are worth nothing if nothing reads them back. The
  /// read cannot fail the launch - a missing or unreadable file is the app's
  /// own defaults - so the worst case is the app opening the way it always did.
  static Future<AppState> fromDisk({
    SettingsStore? settings,
    bool webFonts = true,
    ProjectStore? store,
  }) async {
    final SettingsStore s = settings ?? SettingsStore();
    // The read is wrapped, because the promise above was not kept: the store
    // reaches the platform for a folder, and a device that will not give one -
    // no permission, no plugin, a full disk - threw out of here instead of
    // returning the defaults. `main` waits on this future to call `runApp`, so
    // the throw did not mean "the app opens with its defaults", it meant "the
    // app never opens": the native splash stays and nothing on screen says why.
    AppSettings kept;
    try {
      kept = await s.read();
    } catch (e, st) {
      CrashLog.record(e, st);
      kept = const AppSettings();
    }
    return AppState(
      isAr: kept.isAr,
      units: kept.units,
      themeMode: kept.dark ? ThemeMode.dark : ThemeMode.light,
      webFonts: webFonts,
      store: store,
      settings: s,
      // The design runs off the UI thread on the phone. It did not: this
      // constructor left the flag at its default false, and the only callers
      // that passed true were the two fallbacks in main.dart and the web path
      // in app.dart - so every ordinary launch designed on the thread that
      // draws, and the app opened on a 7.5-second frame. Measured at 360x780
      // on the reference building: cold start 7,502 ms with it false, 83 ms
      // with it true; the columns page 9,469 ms against 1,033.
      computeOffMain: true,
    );
  }

  /// Where the language and the theme are kept. Null in a test that does not
  /// care, and then a change is a change in memory only.
  final SettingsStore? settings;

  Future<void>? _writing;

  /// The write of the last change, for a caller that has to know it landed -
  /// the restart test, and a screen that says "اتحفظ" once it has.
  Future<void> get settingsWritten => _writing ?? Future<void>.value();

  /// Keeps the two choices the app has to remember. Fired from the setters and
  /// not awaited there: the screen changes on the tap, and the file follows.
  ///
  /// The writes are chained, not fired side by side: two changes in one tap -
  /// the language and the theme - land in two writes to one file, and two
  /// writes that race leave whichever finished last, which is not necessarily
  /// the last choice. Each write reads the state when its turn comes, so the
  /// file always ends on the newest pair.
  Future<void> keepSettings() {
    final SettingsStore? s = settings;
    if (s == null) return Future<void>.value();
    final Future<void> next = (_writing ?? Future<void>.value())
        .then((_) => s.write(
            AppSettings(isAr: isAr, dark: isDark, units: units)))
        .then((_) {})
        .catchError((Object _) {});
    _writing = next;
    return next;
  }

  /// false in tests / offline builds: skip google_fonts.
  final bool webFonts;

  /// Compute the project's design off the main isolate, so a screen paints
  /// while it runs. Off in tests and in any caller that wants the answer in
  /// the same frame.
  final bool computeOffMain;

  ThemeMode themeMode;

  /// The length unit the pages print: 'm' or 'mm'. One value, kept with the
  /// language and the theme, so a page that prints a length asks it and the
  /// next launch opens with the answer.
  String units;

  void setUnits(String value) {
    final String next = value == 'mm' ? 'mm' : 'm';
    if (units == next) return;
    units = next;
    notifyListeners();
    keepSettings();
  }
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
  // ---- what the project is waiting for ------------------------------------

  /// The card is the reader's to close, and it stays closed until he opens it:
  /// a panel that comes back on the next rebuild is a panel he cannot get rid
  /// of, and one that hides itself is a panel he has to hunt for.
  final ValueNotifier<bool> requiredCollapsed = ValueNotifier<bool>(false);

  /// The field the required-inputs card asked the next screen to open. The
  /// screen takes it, focuses that field and clears it, so a second visit does
  /// not jump to a box the reader did not ask for.
  String? pendingField;

  /// Open the one screen that holds an input, with its field marked.
  void openRequiredInput(RequiredInput input) {
    final InputPlace? place = input.place;
    if (place == null) return;
    openInputPlace(place);
  }

  /// The same door for a row that carries the input's id and not its card: the
  /// board's "not computed" rows and the card press the same button.
  void openInputPlace(InputPlace place) {
    // A place with no screen is a gap the app can name and not fix: the card
    // prints it without a button, and this refuses rather than navigating to
    // the empty id.
    if (place.navId.isEmpty) return;
    pendingField = place.fieldKey;
    setNav(place.navId);
    notifyListeners();
  }

  List<ElementCheck> _checkRows = const <ElementCheck>[];
  int _checkRowsKey = -1;

  /// Every check the open project's designs produced, computed once per
  /// revision: the chain behind it is the whole design, and the board, the
  /// project card and the required-inputs card all read the same list.
  List<ElementCheck> checkRows() {
    final int key = Object.hash(revision.value, valueRevision.value);
    if (key == _checkRowsKey) return _checkRows;
    _checkRowsKey = key;
    final Project? p = _project;
    final BuildingModel? m = model;
    if (p == null || m == null) {
      _checkRows = const <ElementCheck>[];
      return _checkRows;
    }
    final ProjectReading? reading = this.reading();
    _checkRows = reading == null
        ? const <ElementCheck>[]
        : checksForModel(reading);
    return _checkRows;
  }

  /// Frame solutions, shared by every column design in the session.
  ///
  /// The cache is keyed inside the engine on everything that can change a
  /// line's frame, so a shared map can never answer a line with another
  /// line's numbers; it only stops the same frame being solved twice by two
  /// pages that both need it.
  final Map<String, LineFrameResult> frameCache = <String, LineFrameResult>{};

  /// Column designs, one per (project state, config): the chain is the frame
  /// plus the design of every column, and two pages that ask the same question
  /// must not each pay for it. The key carries the config fields a caller can
  /// differ in; the rest of the config is derived from the project state the
  /// revision pair already covers.
  final Map<int, ColumnsDesign> _columnsCache = <int, ColumnsDesign>{};

  final Map<int, FootingsDesign> _footingsCache = <int, FootingsDesign>{};
  final Set<int> _footingsInflight = <int>{};

  /// True while the footings chain is being computed off the main isolate.
  bool get computingFootings => _footingsInflight.isNotEmpty;

  /// The footings for one page state, computed off the main isolate.
  ///
  /// Null means "not yet": the page shows that it is computing rather than an
  /// empty plan, because an empty plan reads as "this building has no pads".
  FootingsDesign? footingsFor(
    int key, {
    required BuildingModel model,
    required FootingsConfig config,
    required ColumnsConfig columnsConfig,
    required ColumnEndCase? endCase,
    required List<LateralCase> lateralCases,
    FootingSeismic? seismic,
  }) {
    final FootingsDesign? hit = _footingsCache[key];
    if (hit != null) return hit;
    if (_footingsInflight.contains(key)) return null;
    if (!computeOffMain) {
      final FootingsDesign design = footingsForModel(
        model,
        config: config,
        columnsConfig: columnsConfig,
        seismic: seismic,
        lateralCases: lateralCases,
      );
      if (_footingsCache.length > 8) _footingsCache.clear();
      _footingsCache[key] = design;
      return design;
    }
    _footingsInflight.add(key);
    _runFootings(key, model, config, columnsConfig, endCase, lateralCases, seismic);
    return null;
  }

  /// The pads the 3D page draws, keyed the way [model] is.
  ///
  /// The same shape as [footingsFor] and for the same reason: the pads are a
  /// whole-building design, and the page that wants them was computing them
  /// inside its own build - 5,952 ms of a frame on the reference building. Null
  /// means "not yet", never "no pads": a page that drew an empty solid for that
  /// would be drawing a building it had not designed.
  final Map<int, PadsFor3D> _padsCache = <int, PadsFor3D>{};
  final Set<int> _padsInflight = <int>{};

  /// True while the pads are being computed off the main isolate.
  bool get computingPads => _padsInflight.isNotEmpty;

  PadsFor3D? padsFor3D(BuildingModel base) {
    final Project? p = _project;
    if (p == null) return null;
    // The same key as [model]: the revision pair, which is the building these
    // pads stand under. A key that missed one of the two would answer a pad
    // from before an edit to a page that has already drawn the edit.
    final int key = Object.hash(revision.value, valueRevision.value);
    final PadsFor3D? hit = _padsCache[key];
    if (hit != null) return hit;
    if (_padsInflight.contains(key)) return null;
    if (!computeOffMain) {
      final PadsFor3D pads = footingsFor3D(base, p);
      if (_padsCache.length > 8) _padsCache.clear();
      _padsCache[key] = pads;
      return pads;
    }
    _padsInflight.add(key);
    _runPads(key, base, p);
    return null;
  }

  Future<void> _runPads(int key, BuildingModel base, Project p) async {
    try {
      final PadsFor3D pads = await Isolate.run(() => footingsFor3D(base, p));
      if (_padsCache.length > 8) _padsCache.clear();
      _padsCache[key] = pads;
      lastDesignError = null;
    } catch (e) {
      lastDesignError = '$e';
    } finally {
      _padsInflight.remove(key);
      _notifyIfAlive();
    }
  }

  /// The beam designs the page prints, keyed by the building and its grades.
  ///
  /// `beamDesignsFor` solves the frame and designs every line: 287-301 ms on
  /// the reference building, measured on `4a270f0`. The beams page ran it
  /// inside `build`, so it ran again on every scroll, every tap and every
  /// rebuild - a whole frame solve per movement on the screen. The key is the
  /// revision pair plus the two grades the designs are made with, which is
  /// every input that changes an answer: the lateral cases come from the
  /// project the revision pair already covers.
  ///
  /// Null means "not yet", never "no beams": a page that drew an empty section
  /// for it would be drawing a beam it had not designed.
  final Map<int, Map<String, BeamLineDesign>> _beamDesignsCache =
      <int, Map<String, BeamLineDesign>>{};
  final Set<int> _beamDesignsInflight = <int>{};

  /// True while the frame is being solved off the main isolate.
  bool get computingBeamDesigns => _beamDesignsInflight.isNotEmpty;

  Map<String, BeamLineDesign>? frameBeamDesigns(
    BuildingModel base, {
    required double? fcu,
    required double? fy,
  }) {
    final Project? p = _project;
    // A page handed a building and no project - a test, a preview - has no
    // lateral cases to read, and it is not the app: nothing is being edited
    // under it, so it is solved where it stands and never waits.
    final List<LateralCase> cases = p == null
        ? const <LateralCase>[]
        : lateralCasesOf(p, model: base).cases;
    final int key = Object.hash(
      revision.value,
      valueRevision.value,
      fcu,
      fy,
      p == null,
    );
    final Map<String, BeamLineDesign>? hit = _beamDesignsCache[key];
    if (hit != null) return hit;
    if (_beamDesignsInflight.contains(key)) return null;
    if (!computeOffMain || p == null) {
      final Map<String, BeamLineDesign> design =
          beamDesignsFor(base, fcu: fcu, fy: fy, lateralCases: cases);
      if (_beamDesignsCache.length > 8) _beamDesignsCache.clear();
      _beamDesignsCache[key] = design;
      return design;
    }
    _beamDesignsInflight.add(key);
    _runBeamDesigns(key, base, fcu, fy, cases);
    return null;
  }

  /// The frame off the main isolate, same rule as the reading: the in-flight
  /// flag clears in a finally, and a failure is kept where a page can read it
  /// instead of being swallowed.
  Future<void> _runBeamDesigns(
    int key,
    BuildingModel base,
    double? fcu,
    double? fy,
    List<LateralCase> cases,
  ) async {
    try {
      final Map<String, BeamLineDesign> design = await Isolate.run(
        () => beamDesignsFor(base, fcu: fcu, fy: fy, lateralCases: cases),
      );
      if (_beamDesignsCache.length > 8) _beamDesignsCache.clear();
      _beamDesignsCache[key] = design;
      lastDesignError = null;
    } catch (e) {
      lastDesignError = '$e';
    } finally {
      _beamDesignsInflight.remove(key);
      _notifyIfAlive();
    }
  }

  /// The building's beam rows - the schedule the plates page draws and counts.
  ///
  /// `beamRowsForModel` designs every line: 857 ms cold, 421 ms warm on the
  /// reference project, measured on `70f3056`. The page built it in its own
  /// frame, so it paid that before the first pixel. Cached on the project's
  /// revision pair and solved off the UI thread, like the reading and the pads.
  ///
  /// Null means "not yet": the page says it is computing and keeps its draw
  /// button off, rather than drawing an empty plan over a building it has not
  /// measured.
  final Map<int, ({List<BeamRow> rows, List<String> refusals})> _beamRowsCache =
      <int, ({List<BeamRow> rows, List<String> refusals})>{};
  final Set<int> _beamRowsInflight = <int>{};

  /// True while the beam rows are being built off the main isolate.
  bool get computingBeamRows => _beamRowsInflight.isNotEmpty;

  ({List<BeamRow> rows, List<String> refusals})? beamRowsFor(
    BuildingModel base,
  ) {
    final int key = Object.hash(revision.value, valueRevision.value);
    final ({List<BeamRow> rows, List<String> refusals})? hit =
        _beamRowsCache[key];
    if (hit != null) return hit;
    if (_beamRowsInflight.contains(key)) return null;
    if (!computeOffMain) {
      final List<String> refusals = <String>[];
      final List<BeamRow> rows =
          beamRowsForModel(base, refusals: refusals, tr: tr);
      if (_beamRowsCache.length > 4) _beamRowsCache.clear();
      final ({List<BeamRow> rows, List<String> refusals}) answer =
          (rows: rows, refusals: refusals);
      _beamRowsCache[key] = answer;
      return answer;
    }
    _beamRowsInflight.add(key);
    _runBeamRows(key, base);
    return null;
  }

  Future<void> _runBeamRows(int key, BuildingModel base) async {
    try {
      final ({List<BeamRow> rows, List<String> refusals}) answer =
          await Isolate.run(() {
        final List<String> refusals = <String>[];
        final List<BeamRow> rows =
            beamRowsForModel(base, refusals: refusals, tr: tr);
        return (rows: rows, refusals: refusals);
      });
      if (_beamRowsCache.length > 4) _beamRowsCache.clear();
      _beamRowsCache[key] = answer;
      lastDesignError = null;
    } catch (e) {
      lastDesignError = '$e';
    } finally {
      _beamRowsInflight.remove(key);
      _notifyIfAlive();
    }
  }

  /// The footings chain off the main isolate, same rule again.
  Future<void> _runFootings(
    int key,
    BuildingModel model,
    FootingsConfig config,
    ColumnsConfig columnsConfig,
    ColumnEndCase? endCase,
    List<LateralCase> lateralCases,
    FootingSeismic? seismic,
  ) async {
    try {
      final FootingsDesign design = await Isolate.run(() => footingsForModel(
            model,
            config: config,
            columnsConfig: columnsConfig,
            seismic: seismic,
            lateralCases: lateralCases,
          ));
      if (_footingsCache.length > 8) _footingsCache.clear();
      _footingsCache[key] = design;
      lastDesignError = null;
    } catch (e) {
      lastDesignError = '$e';
    } finally {
      _footingsInflight.remove(key);
      _notifyIfAlive();
    }
  }

  final Set<int> _columnsInflight = <int>{};

  /// True while a column design is being computed off the main isolate.
  bool get computingColumns => _columnsInflight.isNotEmpty;

  ColumnsDesign? columnsDesignFor(
    ColumnsConfig config, {
    Map<String, double> overrides = const <String, double>{},
  }) {
    final Project? p = _project;
    final BuildingModel? m = model;
    if (p == null || m == null) return null;
    final int key = Object.hash(
      revision.value,
      valueRevision.value,
      config.fcu,
      config.fy,
      config.coverMm,
      config.nFloors,
      overrides.length,
    );
    final ColumnsDesign? hit = _columnsCache[key];
    if (hit != null) return hit;
    if (_columnsInflight.contains(key)) return null;
    if (!computeOffMain) {
      // A model whose beam lines are not designed has no frame to solve: the
      // solver throws, and a thrown state is a page that dies in the reader's
      // hand. The refusal names the lines instead.
      final List<String> undesigned = <String>[
        for (final BeamLine l in m.beamLines)
          if (!m.beamDepthPerLine.containsKey(l.name)) l.name,
      ];
      if (undesigned.isNotEmpty) {
        final ColumnsDesign refused = ColumnsDesign(config, const <ColumnLocation>[])
          ..refusalOverride = 'the beam lines are not designed yet'
          ..refusalOverrideArgs = <String>[undesigned.join(' · ')];
        _columnsCache[key] = refused;
        return refused;
      }
      final ColumnsDesign design = modelColumnDesignSettled(
        m,
        lateralCasesOf(p, model: m).cases,
        config,
        overrides: overrides,
        frameCache: frameCache,
      );
      if (_columnsCache.length > 8) _columnsCache.clear();
      _columnsCache[key] = design;
      return design;
    }
    _columnsInflight.add(key);
    _runColumns(key, p, m, config, overrides);
    return null;
  }

  /// The column design off the main isolate. Same rule as the reading: the
  /// in-flight flag clears in a finally, and a failure is kept where a page can
  /// read it instead of being swallowed.
  Future<void> _runColumns(
    int key,
    Project p,
    BuildingModel m,
    ColumnsConfig config,
    Map<String, double> overrides,
  ) async {
    try {
      final ColumnsDesign design = await Isolate.run(
        () => modelColumnDesignSettled(
          m,
          lateralCasesOf(p, model: m).cases,
          config,
          overrides: overrides,
          frameCache: const <String, LineFrameResult>{},
        ),
      );
      if (_columnsCache.length > 8) _columnsCache.clear();
      _columnsCache[key] = design;
      lastDesignError = null;
    } catch (e) {
      lastDesignError = '$e';
    } finally {
      _columnsInflight.remove(key);
      _notifyIfAlive();
    }
  }

  ProjectReading? _reading;
  int _readingKey = -1;

  /// The project's whole design chain, read once per (project revision, value
  /// revision) and shared by every screen.
  ///
  /// The chain is what a screen costs: one reading is ~470 ms of work, and the
  /// verification rows, the report, the footings page and the dashboard all
  /// need the same one. A cache per screen died with the screen, so a tab that
  /// was opened twice paid twice; this one lives with the project, so coming
  /// back to a tab is a lookup.
  ProjectReading? reading() {
    final int key = Object.hash(revision.value, valueRevision.value);
    if (key == _readingKey) return _reading;
    if (key != _inflightKey) _startReading(key);
    // While the design runs off the main isolate the last reading is what the
    // screen draws: a figure from the state before this keystroke, on the page,
    // with `computing` true beside it - not a blank page and not a frozen one.
    return _reading;
  }

  /// True while a design is being computed off the main isolate.
  bool get computing => _computing;

  bool _computing = false;
  bool _disposed = false;

  void _notifyIfAlive() {
    if (!_disposed) notifyListeners();
  }
  int _inflightKey = -1;

  /// Kicks the design for [key]: on the main isolate when [computeOffMain] is
  /// false (tests, and any caller that wants the answer in the same frame),
  /// otherwise in a separate isolate so the screen keeps painting.
  /// Test seams: a gate the test holds open so a page is really seen in the
  /// computing state, and a switch that makes the design fail, so the failure
  /// path is exercised instead of assumed. Both are null in the app.
  @visibleForTesting
  Completer<void>? debugDesignGate;
  @visibleForTesting
  bool debugDesignFailure = false;

  /// The last design failure, in the engine's own words, or null. A page that
  /// stopped waiting has to say why it has no numbers.
  String? lastDesignError;

  /// True when the last design stopped instead of landing.
  ///
  /// A page that waits for a design and only knows two states - "computing" and
  /// "here" - waits for ever after a failure, and a button that waits with it is
  /// a button the reader presses again and again at a page that is not coming
  /// back. The reason is kept in [lastDesignError] and read here.
  bool get designFailed => lastDesignError != null;

  void _startReading(int key) {
    final Project? p = _project;
    final BuildingModel? m = model;
    if (p == null || m == null) {
      _readingKey = key;
      _reading = null;
      return;
    }
    if (!computeOffMain) {
      _reading = ProjectReading.read(project: p, model: m);
      _readingKey = key;
      return;
    }
    _inflightKey = key;
    _computing = true;
    // No notifyListeners() here: reading() is called from build, and a listener
    // told during build is the "setState during build" assertion. The page that
    // asked already draws the computing state in this same frame, and the
    // answer notifies when it lands.
    _runReading(key, p, m);
  }

  /// One design, off the main isolate, with the state always left consistent.
  ///
  /// A throw inside the answer callback used to leave `computing` true for
  /// ever: `onError` on a `then` catches the upstream future's errors, not the
  /// ones its own callback throws. The page then waited for an answer that had
  /// already failed, which is the "the app hangs" the reader reports. The
  /// finally is the fix.
  Future<void> _runReading(int key, Project p, BuildingModel m) async {
    try {
      final Completer<void>? gate = debugDesignGate;
      if (gate != null) await gate.future;
      if (debugDesignFailure) {
        // After a turn of the event loop, like the isolate it stands in for: a
        // failure thrown before the first await notifies during build, which is
        // an assertion rather than the failure the page has to survive.
        await Future<void>.value();
        throw StateError('injected design failure');
      }
      final ProjectReading r =
          await Isolate.run(() => ProjectReading.read(project: p, model: m));
      if (_inflightKey != key || !identical(p, _project)) return;
      _reading = r;
      _readingKey = key;
      lastDesignError = null;
    } catch (e) {
      if (_inflightKey != key) return;
      lastDesignError = '$e';
    } finally {
      if (_inflightKey == key) {
        _inflightKey = -1;
        _computing = false;
        _notifyIfAlive();
      }
    }
  }

  Project? get project => _project;

  /// Bumped whenever the open project changes hands: opened, created, renamed,
  /// deleted. A screen listens to this to rebuild, and to [valueRevision] to
  /// follow a number being typed.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final ValueNotifier<int> valueRevision = ValueNotifier<int>(0);

  /// The answer to the last save, so a banner can say "اتحفظ" or name the step
  /// that failed. Null before the first save of this session.
  ///
  /// A failure is also written to the fault file, with the step, the path, the
  /// platform's words, the clock and the build. The banner is read once, on the
  /// phone, by someone working; the file is what survives the app being closed
  /// and the one thing that can be sent. It was a field, so a save that failed
  /// on his phone left nothing behind but a sentence he had already closed.
  SaveResult? get lastSave => _lastSave;

  set lastSave(SaveResult? answer) {
    _lastSave = answer;
    final StorageFailure? failure = answer?.failure;
    if (failure == null) return;
    CrashLog.record(
      failure,
      StackTrace.current,
      kind: 'save',
      where: '${failure.kind.name} · ${failure.step} · ${failure.path} · '
          '$installedStamp',
    );
  }

  SaveResult? _lastSave;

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
    // A project opened for the first time with no materials opens on the screen
    // that holds them, once. After that the user navigates himself: a screen
    // that takes over every opening is a screen that holds the app hostage, and
    // one opening teaches where the values live.
    // A project written before the columns were the project's own: every
    // crossing carries a column, which is the rule the model used to apply on
    // its own. It is written here, once, so that from now on an empty list
    // means an empty plan and never "nobody has said yet".
    if (p.modules['model']?['columns'] == null) {
      final List<double> xs = p.numbers('model', 'xSpans', const <double>[]);
      final List<double> ys = p.numbers('model', 'ySpans', const <double>[]);
      if (xs.isNotEmpty && ys.isNotEmpty) {
        p.setValue('model', 'columns', <Map<String, dynamic>>[
          for (int i = 0; i <= xs.length; i++)
            for (int j = 0; j <= ys.length; j++)
              <String, dynamic>{'i': i, 'j': j},
        ]);
      }
    }
    if (p.modules['meta']?['materialsSeen'] != true) {
      final MaterialsReadiness m = materialsReadiness(ProjectInputs(project: p));
      if (m.unset.isNotEmpty && navId != 'project') {
        // The jump to Project data follows the page instead of replacing it.
        // It used to set `navId` and leave the trail empty, so the reader
        // arrived on a page with no page behind it: the top bar draws its back
        // arrow from `canGoBack`, and Project data was the one page in the app
        // with no way out except the system button - which reads as a hang.
        _trail.add(navId);
        navId = 'project';
      }
      // Marked in memory and written with the project's next save: this method
      // is synchronous and a save fired from here would race the one the screen
      // is already making. If nothing is saved, the screen opens once more, which
      // is the safe side of the mistake.
      p.setValue('meta', 'materialsSeen', true);
    }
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
  /// Creates a project and, when the caller knows them, the building's own
  /// numbers.
  ///
  /// The name alone made a project with nothing in it: the file was on the
  /// phone and [model] answered null, so every design page refused and every
  /// drawing had nothing to draw. The geometry is written here, at the one
  /// moment a project is made, and only from values the caller was given - a
  /// span this method invented would be a building he never entered.
  Future<(Project, SaveResult)> createProject(
    String name, {
    List<double>? xSpans,
    List<double>? ySpans,
    int? floors,
    double? storeyHeightM,
    double? columnSideM,
    double? beamWidthM,
    double? slabThicknessM,
    // The three the first screen cannot compute without, asked before the
    // project opens: the two grades, and the exposure section the cover is read
    // through. A project made without them is a project whose every page
    // refuses, which is what a new user saw first.
    double? fcuMpa,
    double? fyMpa,
    String? exposureSection,
    // What the building is used for. One question, and the code's table (4-1)
    // answers the floor's live load from it; the rest of the chain stays blank
    // and the card names it, because the table states no dead load.
    Occupancy? occupancy,
    // The four dead-load components of his floor, each blank until he types it
    // and never filled by the app: a load nobody entered is not a load, and a
    // number chosen at creation is a number he would never see again.
    double? finishesKnm2,
    double? plasterKnm2,
    double? partitionsKnm2,
    double? extraDeadKnm2,
    double? roofFinishesKnm2,
    double? gConcKnm3,
    // The roof's three answers, which together pick table (4-1)'s roof row. A
    // roof load is not one question: accessible, rigid or flexible, and the
    // slope band. Answered, the table states the load; unanswered, the load
    // stays blank and the card names it.
    RoofAnswers? roof,
  }) async {
    final (Project p, SaveResult created) = await store.create(name);
    openProject(p);
    bool wrote = false;
    final bool grid = (xSpans?.isNotEmpty ?? false) &&
        (ySpans?.isNotEmpty ?? false) &&
        floors != null &&
        storeyHeightM != null;
    if (grid) {
      p.setValue('model', 'xSpans', xSpans!);
      p.setValue('model', 'ySpans', ySpans!);
      p.setValue('model', 'floors', floors!);
      p.setValue('model', 'storeyHeightM', storeyHeightM);
      p.setValue(
        'model',
        'storeyHeights',
        List<double>.filled(floors < 1 ? 1 : floors, storeyHeightM),
      );
      wrote = true;
    }
    if (columnSideM != null) {
      p.setValue('model', 'columnSideM', columnSideM);
      wrote = true;
    }
    if (beamWidthM != null) {
      p.setValue('model', 'beamWidthM', beamWidthM);
      wrote = true;
    }
    if (slabThicknessM != null) {
      p.setValue('model', 'slabThicknessM', slabThicknessM);
      wrote = true;
    }
    if (fcuMpa != null && fcuMpa > 0) {
      p.setValue('slab', 'fcu', fcuMpa);
      wrote = true;
    }
    if (fyMpa != null && fyMpa > 0) {
      p.setValue('slab', 'fy', fyMpa);
      wrote = true;
    }
    for (final (String key, double? v) in <(String, double?)>[
      ('finishes', finishesKnm2),
      ('plaster', plasterKnm2),
      ('partitions', partitionsKnm2),
      ('extra', extraDeadKnm2),
      ('roofFinishes', roofFinishesKnm2),
      ('gConc', gConcKnm3),
    ]) {
      if (v != null) {
        p.setValue('loads', key, v);
        wrote = true;
      }
    }
    if (roof != null) {
      final double? roofLive = roof.liveKnm2;
      if (roofLive != null) {
        p.setValue('loads', 'roofLive', roofLive);
        wrote = true;
      }
    }
    if (occupancy != null) {
      final double? live = occupancy.floorKnm2;
      if (live != null) {
        p.setValue('loads', 'live', live);
        wrote = true;
      }
    }
    if (exposureSection != null && exposureSection.isNotEmpty) {
      p.setValue('cover', kCrackSectionKey, exposureSection);
      wrote = true;
      // The cover the tables give for this section and these grades, written
      // as the project's starting cover. It is the code's number for the
      // environment he chose, printed on the form before it is written, and
      // the inputs page holds the fields that change it - a starting value with
      // a source, not a default nobody entered. Without it the columns refuse
      // for a cover the form never asked for.
      final CoverInputs covers =
          coverReadiness(ProjectInputs(project: p)).covers;
      p.setValue('cover', 'column', covers.columnMm);
      p.setValue('cover', 'beam', covers.beamMm);
      p.setValue('cover', 'slab', covers.slabMm);
      p.setValue('cover', 'footing', covers.footingMm);
    }
    // The file the store wrote held the empty project. The geometry is on the
    // phone only after this write, so this is the answer the caller shows.
    if (!wrote) {
      lastSave = created;
      notifyListeners();
      return (p, created);
    }
    final SaveResult saved = await saveProject(p);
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
    // A number a JSON file cannot hold is refused here, at the field, and never
    // enters the project. Refusing at the door stops the field; refusing at the
    // save stops the project.
    if (value is double && !value.isFinite) {
      final SaveResult refused = SaveResult.failed(StorageFailure(
        'save $module.$key',
        store.folderPath ?? '(no folder)',
        'the number in $module.$key is not finite',
      ));
      lastSave = refused;
      notifyListeners();
      return refused;
    }
    p.setValue(module, key, value);
    valueRevision.value++;
    // The screen shows what was just written before the disk answers. It used
    // to wait for the save, so a page whose number comes from the project kept
    // printing the old value until the write landed - and in a test, or on a
    // slow phone, that is the rest of the session.
    notifyListeners();
    return saveProject(p);
  }

  /// Says that the open project's values changed without going through
  /// [writeValue] - a screen that writes a value and saves it itself. It exists
  /// so such a screen has one line to add instead of touching a notifier, and
  /// so the pages that cache an expensive design hear about the write.
  void noteValueWritten() {
    valueRevision.value++;
  }

  /// Writes one of the soil report's numbers where it lives, in one save.
  ///
  /// [writeValue] sets one key; a soil number may still be sitting in an older
  /// key on a project saved before the move, and the write is the moment that
  /// copy goes - a project that keeps the number twice is a project where the
  /// screen and the design can disagree. The two writes and the save are one
  /// step so a page cannot show the new number with the old key still standing.
  Future<SaveResult> writeSoilNumber(String key, double? value) async {
    final Project? p = _project;
    if (p == null) {
      return saveProject();
    }
    setSoilNumber(p, key, value);
    valueRevision.value++;
    notifyListeners();
    return saveProject(p);
  }

  /// States the service ratio as the engineer's own number, or takes the
  /// statement back.
  ///
  /// The number and the flag that makes it win over the loads are written in
  /// one step: a stored ratio that beats the computed one with no flag is the
  /// defect this override exists to replace. Clearing the field clears both, and
  /// the loads decide again.
  Future<SaveResult> writeServiceRatioOverride(double? value) async {
    final Project? p = _project;
    if (p == null) {
      return saveProject();
    }
    if (value == null) {
      p.clear(kFootingsModule, kServiceRatioKey);
      p.clear(kFootingsModule, kServiceRatioOverrideKey);
    } else {
      p.setValue(kFootingsModule, kServiceRatioKey, value);
      p.setValue(kFootingsModule, kServiceRatioOverrideKey, true);
    }
    valueRevision.value++;
    notifyListeners();
    return saveProject(p);
  }

  /// The building, built once per (project revision, value revision).
  ///
  /// The same rule as [designChain] beside it, and for the same reason. This
  /// getter is read from `build`, and a getter that makes a new [BuildingModel]
  /// on every call makes every reader of it a different building: the drawing
  /// page keeps its design against its model, so it never recognised the model
  /// it had designed and re-ran the whole frame and every column on every
  /// frame - half a second a touch, with the building unchanged.
  ///
  /// The key is the project's revision pair, which is what [designChain] uses:
  /// a design cached under a key that misses one input would show a design for
  /// a building that no longer exists. Two reads in one build, and two builds
  /// of one unchanged project, are one building.
  BuildingModel? _modelCache;
  int _modelCacheKey = -1;

  BuildingModel? get model {
    final int key = Object.hash(revision.value, valueRevision.value);
    if (_modelCacheKey == key) return _modelCache;
    final BuildingModel? built = _buildModel();
    _modelCacheKey = key;
    _modelCache = built;
    return built;
  }

  /// The building the open project holds, read from its own saved geometry.
  ///
  /// Null when the project holds no geometry: a model made of the app's
  /// defaults is a building he never entered, and every number drawn from it
  /// would be a number about someone else's building. A screen with no model
  /// says which input it is waiting for.
  BuildingModel? _buildModel() {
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
    // The project's own loads, read from the keys the loads screen writes
    // (loads_screen.dart keeps them under the 'loads' module). Eight numbers,
    // and a load he has not entered is a gap: the model then carries no loads
    // at all, the design load is null, and each engine refuses by name. The
    // reference building is never substituted here - that substitution is why
    // every project used to design on 12.853 kN/m2 whatever its loads said.
    final double tSlabM = p.maybeNumber('model', 'slabThicknessM')!;
    final LoadModel loads = loadsOfProject(p, slabThicknessM: tSlabM);
    return BuildingModel(
      xSpans: xSpans,
      ySpans: ySpans,
      floors: floors < 1 ? 1 : floors,
      storeyHeightM: heights.first,
      storeyHeights: heights,
      columnSideM: p.maybeNumber('model', 'columnSideM')!,
      beamWidthM: p.maybeNumber('model', 'beamWidthM')!,
      slabThicknessM: tSlabM,
      loads: loads,
      // Wired here and not in the patch that added the field: that patch edited
      // a projectLoadModel call this tree does not have, so the slope was
      // stored, read by nobody, and the wind refused every project. Null when
      // the project holds no slope - a roof nobody stated is not a flat roof.
      roofTanSlope: p.maybeNumber('model', 'roofTanSlope'),
      // The project's own inputs, carried into the model: the slab's own
      // cover, the grades and the loads are read through `model.inputs.project`
      // by the engines that design from a model alone, and a model handed no
      // project designs a slab on no cover and a beam on no grade - every one
      // of them refusing by name for a value the project holds. A model without
      // its inputs is not a smaller building, it is a building whose members
      // silently vanish from the bill.
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: p.maybeNumber('model', 'beamWidthM')! * 1000,
        columnLeastDimensionMm: p.maybeNumber('model', 'columnSideM')! * 1000,
      ),
      // The bay the plan marks for the stair. The model carried the field and
      // this builder never read it, so a project that had marked a bay opened
      // with none - the same defect as a field nothing writes, one step later:
      // a field written and never read. Null when the project marks none, and
      // the stair then prints a dash and says the plan marks no bay.
      stairI: p.maybeNumber('model', 'stairI')?.round(),
      stairJ: p.maybeNumber('model', 'stairJ')?.round(),
      // The project's walls, read the same way the plate and the 3D read them:
      // the rows of `modules['walls']` are the building's walls, and each one
      // carries the seismic flag its own loads row holds. Without this the app's
      // model had no walls at all, so every screen that designs from the model
      // designed a building without them, and a wall the project holds never
      // reached a design, a schedule or a total.
      walls: wallsWithTheirSeismicFlag(p, wallsOf(planSourceOf(p))),
      // The crossings the project says carry a column. Absent is every crossing
      // - a project that has not been opened since the key existed - and an
      // empty list is a plan with no columns, which is a different building and
      // must not read as the same one.
      // The spans the project says carry no beam, as (along X, line, span).
      // Absent is every span - a project that has not been opened since the key
      // existed - and a list is the project's word, span by span.
      beamGaps: () {
        final Object? raw = p.modules['model']?['beams'];
        if (raw is! List) return null;
        return <(bool, int, int)>[
          for (final Object? e in raw)
            if (e is Map && e['axis'] is String && e['i'] is num && e['j'] is num)
              (e['axis'] == 'x', (e['i'] as num).round(), (e['j'] as num).round()),
        ];
      }(),
      columnCrossings: () {
        final Object? raw = p.modules['model']?['columns'];
        if (raw is! List) return null;
        return <(int, int)>[
          for (final Object? e in raw)
            if (e is Map && e['i'] is num && e['j'] is num)
              ((e['i'] as num).round(), (e['j'] as num).round()),
        ];
      }(),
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
    return gaps;
  }

  /// The loads the open project does not hold, by the key that holds each.
  ///
  /// A load is not geometry: the building exists without it and the design does
  /// not, so these are named beside the model's own gaps and not inside them -
  /// a missing load is not a missing building.
  List<String> get loadGaps => missingLoadsOf(_project);

  /// The roof's slope, as tan(alpha), from the project's geometry.
  ///
  /// One input with more than one reader: the wind module's roof coefficient
  /// reads it for C_e, and table (4-1)'s roof row reads it to know which row
  /// applies. It lives in `model` because a slope is geometry, not a load: the
  /// load reads it to choose a row, it does not read it to compute a load, and a
  /// load module that owned it would have the wind reading geometry out of the
  /// loads.
  ///
  /// Null when the project does not hold it. Null is not a flat roof: the slope
  /// changes the row in both directions, so a roof nobody stated is refused by
  /// name rather than designed as horizontal.
  double? get roofTanSlope => _project?.maybeNumber('model', 'roofTanSlope');

  void toggleTheme() {
    themeMode = isDark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    keepSettings();
  }

  void setArabic(bool value) {
    if (isAr == value) return;
    isAr = value;
    currentLanguage = value ? 'ar' : 'en';
    notifyListeners();
    keepSettings();
  }

  /// Where the reader has been, newest last. The shell has no Navigator routes:
  /// a row sets the page, so the way back is a list of the pages that were set.
  final List<String> _trail = <String>[];

  /// True when there is a page behind this one.
  bool get canGoBack => _trail.isNotEmpty;

  /// Every page he has been on, oldest first, this one last. A report that
  /// named only the page it was made from would say "tools" for a defect he
  /// saw on the columns page and walked away from to report.
  List<String> get navTrail => <String>[..._trail, navId];

  /// The page behind this one, or null at the start of the trail.
  String? get previousNav => _trail.isEmpty ? null : _trail.last;

  void setNav(String id) {
    if (navId == id) return;
    _trail.add(navId);
    // Twelve is enough to walk back out of any path the app offers, and a
    // trail that grows without end is a list of everywhere the reader has ever
    // been, which no back button should walk.
    if (_trail.length > 12) _trail.removeAt(0);
    navId = id;
    notifyListeners();
  }

  /// Back one page. Returns false when there is nothing behind this one, so the
  /// platform's own back can leave the app instead of doing nothing.
  bool goBack() {
    if (_trail.isEmpty) return false;
    navId = _trail.removeLast();
    notifyListeners();
    return true;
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
