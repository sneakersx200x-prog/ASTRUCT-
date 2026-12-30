// The material inputs a project carries, read from the project and named when
// they are absent.
//
// Ported from the old app's `materials/material_inputs.dart`, with one change
// that is the whole point of the port: the old reader fell back to the
// workbook's own values one key at a time, so a project that had entered
// nothing still produced a bill - of a building nobody had described. Here an
// absent key is absent. The takeoff then says which input it is missing, in
// words, and prints no quantity for it.
//
// What is *not* a project input: the two waste allowances and the bag mass come
// from `جداول Tables` (C88, C82, C105) and are the sheet's constants. A waste
// allowance is a property of how the work is measured, not of the building.
import '../project/project.dart';
import '../project/storage_keys.dart';
import 'material_tables.dart';
import 'mix_inputs.dart';

/// The inputs the material takeoff needs, in the sheet's own units.
class MaterialInputs {
  const MaterialInputs({
    required this.openingsPercent,
    required this.externalBrick,
    required this.internalBrick,
    required this.brickWastePercent,
    required this.externalThicknessMm,
    required this.internalThicknessMm,
    required this.wallHeightM,
    required this.internalWallLengthPerM2,
    required this.plasterThicknessMm,
    required this.floorMortarThicknessMm,
    required this.sandFillThicknessMm,
    required this.masonryMortar,
    required this.plasterMortar,
    required this.mix,
  });

  /// `المدخلات Inputs`!C83, per cent.
  final double openingsPercent;

  /// `المدخلات Inputs`!C81.
  final BrickType externalBrick;

  /// `المدخلات Inputs`!C85.
  final BrickType internalBrick;

  /// `جداول Tables`!C88, per cent.
  final double brickWastePercent;

  /// `المدخلات Inputs`!C80, mm.
  final double externalThicknessMm;

  /// `المدخلات Inputs`!C86, mm.
  final double internalThicknessMm;

  /// `المدخلات Inputs`!C82.
  final double wallHeightM;

  /// `المدخلات Inputs`!C87, m of internal wall per m2 of floor.
  final double internalWallLengthPerM2;

  /// `المدخلات Inputs`!C84, mm per face.
  final double plasterThicknessMm;

  /// `المدخلات Inputs`!C71, mm.
  final double floorMortarThicknessMm;

  /// `المدخلات Inputs`!C73, mm.
  final double sandFillThicknessMm;

  /// `المدخلات Inputs`!C122.
  final MortarMix masonryMortar;

  /// `المدخلات Inputs`!C123.
  final MortarMix plasterMortar;

  /// The mix block, `المدخلات Inputs` C108:C121.
  final MixInputs mix;

  /// The project module these inputs are stored under.
  static const String module = 'materials';

  static const StorageKey openingsKey = StorageKey.materialsOpeningsPercent;
  static const StorageKey externalBrickKey = StorageKey.materialsExternalBrick;
  static const StorageKey internalBrickKey = StorageKey.materialsInternalBrick;
  static const StorageKey brickWasteKey = StorageKey.materialsBrickWastePercent;
  static const StorageKey externalThicknessKey = StorageKey.materialsExternalThicknessMm;
  static const StorageKey internalThicknessKey = StorageKey.materialsInternalThicknessMm;
  static const StorageKey wallHeightKey = StorageKey.materialsWallHeightM;
  static const StorageKey internalLengthKey = StorageKey.materialsInternalWallLengthPerM2;
  static const StorageKey plasterKey = StorageKey.materialsPlasterThicknessMm;
  static const StorageKey floorMortarKey = StorageKey.materialsFloorMortarThicknessMm;
  static const StorageKey sandFillKey = StorageKey.materialsSandFillThicknessMm;
  static const StorageKey masonryMortarKey = StorageKey.materialsMasonryMortar;
  static const StorageKey plasterMortarKey = StorageKey.materialsPlasterMortar;
  static const StorageKey mixKey = StorageKey.materialsMix;

  /// What each key is called when the project does not hold it.
  static const Map<StorageKey, String> keyLabels = <String, String>{
    openingsKey: 'the openings percentage',
    externalBrickKey: 'the external wall brick',
    internalBrickKey: 'the internal wall brick',
    externalThicknessKey: 'the external wall thickness',
    internalThicknessKey: 'the internal wall thickness',
    wallHeightKey: 'the wall height',
    internalLengthKey: 'the internal wall length per square metre',
    plasterKey: 'the plaster thickness',
    floorMortarKey: 'the floor mortar thickness',
    sandFillKey: 'the sand fill thickness',
    masonryMortarKey: 'the masonry mortar',
    plasterMortarKey: 'the plaster mortar',
    mixKey: 'the concrete mix',
  };

  /// Stores these inputs in the project, one key each.
  void saveTo(Project project) {
    project.put(openingsKey, openingsPercent);
    project.put(externalBrickKey, externalBrick.id);
    project.put(internalBrickKey, internalBrick.id);
    project.put(brickWasteKey, brickWastePercent);
    project.put(externalThicknessKey, externalThicknessMm);
    project.put(internalThicknessKey, internalThicknessMm);
    project.put(wallHeightKey, wallHeightM);
    project.put(internalLengthKey, internalWallLengthPerM2);
    project.put(plasterKey, plasterThicknessMm);
    project.put(floorMortarKey, floorMortarThicknessMm);
    project.put(sandFillKey, sandFillThicknessMm);
    project.put(masonryMortarKey, masonryMortar.id);
    project.put(plasterMortarKey, plasterMortar.id);
    project.setValue(module, mixKey, mix.toMap());
  }

  /// Takes every key this module owns out of the project, so [read] answers
  /// with all of them missing again. Nothing else in the project is touched.
  static void clearFrom(Project project) {
    for (final key in <StorageKey>[
      openingsKey,
      externalBrickKey,
      internalBrickKey,
      brickWasteKey,
      externalThicknessKey,
      internalThicknessKey,
      wallHeightKey,
      internalLengthKey,
      plasterKey,
      floorMortarKey,
      sandFillKey,
      masonryMortarKey,
      plasterMortarKey,
      mixKey,
    ]) {
      project.take(key);
    }
  }

  /// The inputs a project holds, or the keys it does not hold.
  ///
  /// A project with no material inputs is not a project with zero walls: the
  /// result carries no [MaterialInputs] at all and names every key, which is
  /// what the screen has to show and what the takeoff refuses on.
  static MaterialInputsRead read(Project? project) {
    if (project == null) {
      return MaterialInputsRead(null, <String>[
        for (final k in keyLabels.keys) keyLabels[k]!,
      ]);
    }
    final missing = <String>[];

    double? num_(StorageKey key) {
      final v = project.get<num>(key)?.toDouble();
      if (v == null) missing.add(keyLabels[key] ?? key.storedAs);
      return v;
    }

    T? pick_<T>(StorageKey key, T? Function(String id) parse) {
      final v = project.get<String>(key);
      final parsed = v == null ? null : parse(v);
      if (parsed == null) missing.add(keyLabels[key] ?? key.storedAs);
      return parsed;
    }

    final externalBrick = pick_(externalBrickKey, BrickType.byId);
    final internalBrick = pick_(internalBrickKey, BrickType.byId);
    final masonryMortar = pick_(masonryMortarKey, MortarMix.byId);
    final plasterMortar = pick_(plasterMortarKey, MortarMix.byId);

    final mix = MixInputs.read(project.get<Object?>(mixKey));
    if (!mix.complete) {
      // One entry for the block, not fifteen: the screen has a mix card and the
      // card is what is missing.
      missing.add(keyLabels[mixKey]!);
    }

    final openings = num_(openingsKey);
    final externalThickness = num_(externalThicknessKey);
    final internalThickness = num_(internalThicknessKey);
    final wallHeight = num_(wallHeightKey);
    final internalLength = num_(internalLengthKey);
    final plaster = num_(plasterKey);
    final floorMortar = num_(floorMortarKey);
    final sandFill = num_(sandFillKey);

    // A waste allowance is a table constant, not the building's: stored when he
    // has changed it, the sheet's 5 % when he has not.
    final brickWaste =
        project.get<num>(brickWasteKey)?.toDouble() ??
        brickWastePercentFromSheet;

    if (missing.isNotEmpty) return MaterialInputsRead(null, missing);

    return MaterialInputsRead(
      MaterialInputs(
        openingsPercent: openings!,
        externalBrick: externalBrick!,
        internalBrick: internalBrick!,
        brickWastePercent: brickWaste,
        externalThicknessMm: externalThickness!,
        internalThicknessMm: internalThickness!,
        wallHeightM: wallHeight!,
        internalWallLengthPerM2: internalLength!,
        plasterThicknessMm: plaster!,
        floorMortarThicknessMm: floorMortar!,
        sandFillThicknessMm: sandFill!,
        masonryMortar: masonryMortar!,
        plasterMortar: plasterMortar!,
        mix: mix.inputs!,
      ),
      const <String>[],
    );
  }
}

/// The inputs, or the keys the project does not hold.
class MaterialInputsRead {
  const MaterialInputsRead(this.inputs, this.missing);

  /// Null when any key is missing. The half-read object is never handed out:
  /// a takeoff on a zero openings percentage is a bill for a sealed box.
  final MaterialInputs? inputs;

  /// The keys that are absent, in words.
  final List<String> missing;

  bool get complete => inputs != null;
}
