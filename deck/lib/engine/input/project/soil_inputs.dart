// The soil report: the numbers the ground gives, and the one home each has.
//
// The bearing capacity used to have two homes. `soil/bearing` is the soil card
// on the Inputs screen (workbook Inputs!C90); `footings/qAllow` is what the
// footings card wrote and what the footing engine read first. An engineer could
// type 175 in the soil card, read 175 on it, and have every pad in the building
// sized on the 200 that was still sitting in the other key - the number on the
// screen was not the number in the design.
//
// One home now: `soil/bearing`, written by the soil card alone. The footings
// card reads it and says where it came from. `footings/qAllow` is the older
// key: nothing writes it any more, and it is read only so a project saved
// before this move still designs on the number the engineer entered - and it
// no longer wins over the soil card, which is the order it used to win in.
//
// The same move, for the other two numbers of the same card (28 Dec 2026):
//
//   founding depth  `soil/foundingDepth` (Inputs!C91). The footings card typed
//                   its own copy under `footings/foundingDepth`, and that is
//                   the one the engine and the 3D read; the soil card's number
//                   reached nothing. A project could stand on 1.5 m on the card
//                   and be designed at 2.0 m.
//   soil unit weight `soil/unitWeight` (Inputs!C92). Written by the soil card
//                   and read by nothing at all: the engine weighs the pad with
//                   `footings/soilDensity`, so the number on the card was a
//                   label and the design ran on another one.
//
// Both are the soil card's now. The footings card's two fields are still on
// that page and still type into the project, but they type into the same key
// the soil card writes: one home, so the two screens cannot disagree. The old
// keys are read - a project saved before this move keeps the number the
// engineer entered - and the screen that prints one says which old field it
// came from. Nothing writes them any more.
import 'project.dart';

/// The module the soil card writes: the workbook's Inputs sheet.
const String kSoilModule = 'soil';

/// The key the allowable bearing capacity lives under, kN/m2.
const String kSoilBearingKey = 'bearing';

/// The key the founding level lives under, m below ground.
const String kSoilFoundingDepthKey = 'foundingDepth';

/// The key the soil unit weight lives under, kN/m3.
const String kSoilUnitWeightKey = 'unitWeight';

/// The block the boreholes and their layers live in.
///
/// Declared here, beside the keys of the numbers, because this file is the one
/// that says where each soil number lives; `geotech_project.dart` re-exports it
/// so a reader that already imports the ground block keeps its import.
const String kGeotechModule = 'geotech';

/// The older homes of the same numbers. Read-only: kept so a project saved
/// before the move still designs on the number the engineer entered, and taken
/// out the moment the soil card writes the value.
const String kLegacyFootingsModule = 'footings';
const String kLegacyBearingKey = 'qAllow';
const String kLegacyFoundingDepthKey = 'foundingDepth';
const String kLegacySoilDensityKey = 'soilDensity';

/// The founding level inside the ground block. The block's own record of the
/// same number: read when the soil card holds none, never written here.
const String kGroundBlockFoundingDepthKey = 'foundingDepth';

/// Where the bearing capacity in a project was read from.
enum BearingSource {
  /// The soil card, the one writer.
  soil,

  /// The older footings key: a project saved before the move.
  legacy,

  /// Nowhere: the engineer has not entered it.
  none,
}

/// The typed allowable bearing capacity, and where it came from.
///
/// The soil card wins over the older key, always: the number the engineer sees
/// on the card is the number this returns.
({double? value, BearingSource source}) typedBearingOf(Project project) {
  final double? soil = project.maybeNumber(kSoilModule, kSoilBearingKey);
  if (soil != null) return (value: soil, source: BearingSource.soil);
  // The older home, read for a project saved before the move. It was declared
  // and never read: `BearingSource.legacy` was returned by nothing, so the
  // footings page refused a project that had the number, the soil card could
  // not say where its number came from, and the 3D drew no pad. The soil card
  // still wins; this is only what is left when it holds nothing.
  final double? legacy =
      project.maybeNumber(kLegacyFootingsModule, kLegacyBearingKey);
  if (legacy != null) return (value: legacy, source: BearingSource.legacy);
  return (value: null, source: BearingSource.none);
}

/// Writes the bearing capacity where it lives, and takes the older key out.
///
/// Null is a value the engineer withdrew, not a zero: the key goes, and the
/// design says the number was never entered.
void setBearing(Project project, double? value) =>
    setSoilNumber(project, kSoilBearingKey, value);

/// Writes one of the soil report's numbers where it lives, and takes every
/// older home of that number out.
///
/// A project that keeps a number in two keys is a project where the screen and
/// the design can disagree, so the write is the moment the old copy goes. The
/// value is not lost: it is written under the key the soil card owns, which is
/// the key every reader reads first.
void setSoilNumber(Project project, String key, double? value) {
  if (value == null) {
    project.clear(kSoilModule, key);
  } else {
    project.setValue(kSoilModule, key, value);
  }
  for (final List<String> old in _olderHomesOf(key)) {
    final String module = old[0];
    final String oldKey = old[1];
    if (project.modules[module]?.containsKey(oldKey) ?? false) {
      project.clear(module, oldKey);
    }
  }
}

/// The keys an older build wrote the same number under, by the key it lives in
/// now. Empty for a key with no older home.
List<List<String>> _olderHomesOf(String key) {
  switch (key) {
    case kSoilBearingKey:
      return <List<String>>[
        <String>[kLegacyFootingsModule, kLegacyBearingKey],
      ];
    case kSoilFoundingDepthKey:
      // Two older homes, not one: the footings card typed its own copy, and the
      // ground block carries the founding level the layers are read at.
      return <List<String>>[
        <String>[kLegacyFootingsModule, kLegacyFoundingDepthKey],
        <String>[kGeotechModule, kGroundBlockFoundingDepthKey],
      ];
    case kSoilUnitWeightKey:
      return <List<String>>[
        <String>[kLegacyFootingsModule, kLegacySoilDensityKey],
      ];
    default:
      return <List<String>>[];
  }
}

/// Where a soil number was read from.
enum SoilSource {
  /// The soil card's own key, the one writer.
  card,

  /// The ground block's founding level: a project that carries the block and
  /// has not stated the level on the card.
  groundBlock,

  /// The footings card's older key: a project saved before the move.
  legacyFootings,

  /// Nowhere: the engineer has not entered it.
  none,
}

/// One soil number, and the key that answered for it.
class SoilNumberRead {
  const SoilNumberRead({required this.value, required this.source});

  final double? value;
  final SoilSource source;

  bool get known => value != null;

  /// True when an older key answered, so the screen has to say so.
  bool get fromOldField =>
      source == SoilSource.groundBlock || source == SoilSource.legacyFootings;
}

/// The founding level the design reads, and which key it came from.
///
/// The soil card's key first, because that is the one the engineer sees and the
/// one this app writes. Then the ground block, because a project that carries
/// layers has to be read at the level those layers were logged against. Then
/// the footings card's old key.
SoilNumberRead foundingDepthOf(Project? p) {
  if (p == null) {
    return const SoilNumberRead(value: null, source: SoilSource.none);
  }
  final double? card = p.maybeNumber(kSoilModule, kSoilFoundingDepthKey);
  if (card != null) {
    return SoilNumberRead(value: card, source: SoilSource.card);
  }
  final double? block = p.maybeNumber(kGeotechModule, kGroundBlockFoundingDepthKey);
  if (block != null) {
    return SoilNumberRead(value: block, source: SoilSource.groundBlock);
  }
  // The older home, read for a project saved before the move. It is read after
  // the card and after the ground block, so no project that answers today
  // answers differently: this only fills a null.
  final double? old =
      p.maybeNumber(kLegacyFootingsModule, kLegacyFoundingDepthKey);
  if (old != null) {
    return SoilNumberRead(value: old, source: SoilSource.legacyFootings);
  }
  return const SoilNumberRead(value: null, source: SoilSource.none);
}

/// The soil density the footing design weighs a pad with, and where it came
/// from.
///
/// The soil card's unit weight first. A layer's own `gamma` is not read here:
/// it is the density of that layer in the borehole log, read by the geotech
/// engine's effective-stress path, and this is the one density above and around
/// the pad that the footing design uses.
SoilNumberRead soilDensityOf(Project? p) {
  if (p == null) {
    return const SoilNumberRead(value: null, source: SoilSource.none);
  }
  final double? card = p.maybeNumber(kSoilModule, kSoilUnitWeightKey);
  if (card != null) {
    return SoilNumberRead(value: card, source: SoilSource.card);
  }
  // The older home, read for a project saved before the move: the footings
  // card typed its own copy here, and a pad weighed on it must still weigh the
  // same. Read after the card, so the card always wins.
  //
  // Measured against the golden that guards the other side of this rule
  // (`footings_not_computed_shot_test`, a density cleared says "not known"):
  // that golden fails the same two pixels with this fallback and without it,
  // so it does not answer for this key either way.
  final double? old =
      p.maybeNumber(kLegacyFootingsModule, kLegacySoilDensityKey);
  if (old != null) {
    return SoilNumberRead(value: old, source: SoilSource.legacyFootings);
  }
  return const SoilNumberRead(value: null, source: SoilSource.none);
}

/// The sentence a screen prints when an older key answered for a number, or
/// null when the soil card's own key did. One sentence per old home, so the two
/// cards on one project cannot say two different things about one number.
String? oldFieldNote(SoilNumberRead read) {
  switch (read.source) {
    case SoilSource.legacyFootings:
      return 'from the footings field of an older project';
    case SoilSource.groundBlock:
      return 'from the ground block of an older project';
    case SoilSource.card:
    case SoilSource.none:
      return null;
  }
}

/// One soil number, read by the key the soil card writes it under.
///
/// For a screen that holds a list of fields and a key rather than a named
/// value: the soil card and the footings card print the same number from this
/// one reader, so neither can show a dash where the other shows a number.
SoilNumberRead soilNumberOf(Project? p, String key) {
  switch (key) {
    case kSoilFoundingDepthKey:
      return foundingDepthOf(p);
    case kSoilUnitWeightKey:
      return soilDensityOf(p);
    default:
      final double? v = p?.maybeNumber(kSoilModule, key);
      return SoilNumberRead(
        value: v,
        source: v == null ? SoilSource.none : SoilSource.card,
      );
  }
}
