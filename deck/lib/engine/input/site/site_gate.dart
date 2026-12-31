// The gate the wind and seismic pages stand behind: a place, or no design.
//
// The user's request was one place input and the rest read from it. A page that
// designs with a typed wind speed and no place is a page that answers a
// question about a building nobody located, and the answer looks exactly like
// the answer for a located one. So both pages ask this gate first, and when it
// is closed they print what is missing instead of a design.
//
// Three states, and the third is the one a screen usually forgets:
//   * open     - the project holds a place, and the tables hold that place.
//   * noPlace  - the project holds no place at all: the site page was never
//                used, so there is nothing to design from.
//   * outside  - the project names a place the tables do not carry. It is not
//                guessed at from the nearest governorate: the tables are the
//                source, and a place they do not print has no reading.
import '../project/climate_project.dart';
import '../project/project.dart';
import 'place_table.dart';
import 'site_resolver.dart';

/// What a page may design from, and what it says when it may not.
class SiteGate {
  const SiteGate._({
    required this.place,
    required this.reading,
    required this.refusal,
  });

  /// The place, when the gate is open.
  final CodePlace? place;

  /// The three readings the place carries, when the gate is open.
  final SiteReading? reading;

  /// Why the gate is shut, in the page's words. Null when it is open.
  final String? refusal;

  bool get isOpen => refusal == null && place != null;

  static SiteGate open(CodePlace place, SiteReading reading) =>
      SiteGate._(place: place, reading: reading, refusal: null);

  static const SiteGate noPlace = SiteGate._(
    place: null,
    reading: null,
    refusal: 'no place is recorded for this project: the wind speed, the '
        'exposure and the seismic zone all come from the place, and without '
        'one there is nothing to read them from',
  );

  static SiteGate outside(String placeId) => SiteGate._(
    place: null,
    reading: null,
    refusal: 'the project names the place "$placeId", and the tables of '
        'ECP 201 do not carry it: the nearest printed row is not used in its '
        'place',
  );
}

/// The gate for a project, from the site record it holds.
///
/// The record is the same one the site page writes and the report prints, so a
/// page cannot be designing from a place the sheet does not name.
SiteGate siteGateOf(Project? project) {
  if (project == null) return SiteGate.noPlace;
  final ClimateInput? c = decodeClimateInput(
    project.value<String>(kClimateModule, kClimateInputKey),
  );
  if (c == null) return SiteGate.noPlace;
  final CodePlace? place = codePlaceById(c.placeId);
  if (place == null) return SiteGate.outside(c.placeId ?? '');
  return SiteGate.open(place, readingOfPlace(place, approved: c.windApproved == true));
}
