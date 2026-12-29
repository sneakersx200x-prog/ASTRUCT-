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
import 'project.dart';

/// The module the soil card writes: the workbook's Inputs sheet.
const String kSoilModule = 'soil';

/// The key the allowable bearing capacity lives under, kN/m2.
const String kSoilBearingKey = 'bearing';

/// The older home of the same number. Read-only: kept so a project saved
/// before the move still designs on it, and taken out the moment the soil card
/// writes the value.
const String kLegacyFootingsModule = 'footings';
const String kLegacyBearingKey = 'qAllow';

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
  final double? legacy =
      project.maybeNumber(kLegacyFootingsModule, kLegacyBearingKey);
  if (legacy != null) return (value: legacy, source: BearingSource.legacy);
  return (value: null, source: BearingSource.none);
}

/// Writes the bearing capacity where it lives, and takes the older key out.
///
/// Null is a value the engineer withdrew, not a zero: the key goes, and the
/// design says the number was never entered.
void setBearing(Project project, double? value) {
  if (value == null) {
    project.clear(kSoilModule, kSoilBearingKey);
  } else {
    project.setValue(kSoilModule, kSoilBearingKey, value);
  }
  if (project.modules[kLegacyFootingsModule]?.containsKey(kLegacyBearingKey) ??
      false) {
    project.clear(kLegacyFootingsModule, kLegacyBearingKey);
  }
}
