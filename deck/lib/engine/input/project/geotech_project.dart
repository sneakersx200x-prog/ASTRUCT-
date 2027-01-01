// The ground, in the project.
//
// The app held the soil in three numbers - an allowable bearing pressure, a
// founding depth and a unit weight - in two places at once (`soil/bearing` and
// `footings/qAllow`), and it held no layers at all. A pile capacity cannot be
// made out of a bearing pressure: it is the layers under the founding level,
// their kinds and their strengths, and without them the pile module had nothing
// to read and the project page could only say the soil was not entered.
//
// So the ground has one block, `geotech`, and one shape:
//
//   soilKind      the kind at the founding level (SoilKind's index)
//   foundingDepth the founding level, m below ground
//   gwt           the water table, m below ground
//   groundLevel   the ground surface, m, when the report gives levels
//   layers        the borehole's layers: from, to, kind, q_all, c_u, phi,
//                 gamma, SPT - one row each, in the order they were logged
//
// The bearing pressure is then **read** from those layers and not typed beside
// them: `bearingKpaOf` takes the lowest q_all among the layers at the founding
// level, which is the layer the footing actually bears on. A project that has
// layers but no q_all on any of them still falls back to the one number it may
// hold, and says which of the two decided - the reader is never left guessing
// which of two pressures a design used.
//
// Pure Dart, no Arabic: the sentences a screen prints are keys.

import 'dart:convert';

import '../project/project.dart';
import '../project/soil_inputs.dart';
import 'soil_layers.dart';
import '../tools/number_input.dart';

// The module's own name lives beside the keys of the numbers in soil_inputs,
// because that file is the one that says where each soil number lives. It is
// exported from here so a reader of the ground block keeps one import.
export '../project/soil_inputs.dart' show kGeotechModule;

// The module the ground lives in, and the founding level inside it.
//
// The level is not a second home for the number the soil card writes: it is the
// block's own record of the same number, read when the card holds none.
// `foundingDepthOf` in soil_inputs is the one reader, and `geotechOf` asks it.

/// The keys inside it, in the order the screen asks for them.
const List<String> kGeotechKeys = <String>[
  'soilKind',
  'foundingDepth',
  'gwt',
  'groundLevel',
  'layers',
];

/// The keys one layer row carries.
const List<String> kGeotechLayerKeys = <String>[
  'from',
  'to',
  'kind',
  'qAll',
  'cu',
  'phi',
  'gamma',
  'spt',
  // The report's own words for the layer: 'stiff brown clay, traces of sand'.
  // Read by nothing that computes - the design reads the strengths - and held
  // so the row a man typed can be recognised a month later against the paper
  // it came from. A key written and read by nothing would be a trap; this one
  // is read back by `layersOf` and printed by the page.
  'description',
];

/// The ground as the design reads it: the borehole the project holds, and the
/// levels that go with it.
class GeotechInputs {
  const GeotechInputs({
    required this.boreholes,
    required this.foundingDepthM,
    required this.gwtDepthM,
    required this.groundLevelM,
    required this.soilKind,
    required this.layers,
  });

  /// The boreholes, built from the project's own layer rows. One hole, because
  /// the block carries one column of layers: a project with several holes needs
  /// a list of them, and that is a bigger block than this one.
  final List<Borehole> boreholes;

  /// The founding level, m below ground. Zero when the project holds none, and
  /// then nothing designs: a level of zero is the surface, not an answer.
  final double foundingDepthM;
  final double gwtDepthM;
  final double groundLevelM;

  /// The kind the project states at the founding level, when it states one.
  final SoilKind? soilKind;

  /// The layer rows themselves, as the project holds them.
  final List<SoilLayer> layers;

  bool get hasLayers => layers.isNotEmpty;

  /// What the block is missing, named one at a time.
  List<String> get missing => <String>[
    if (foundingDepthM <= 0) 'the founding level',
    if (!hasLayers) 'the borehole layers',
  ];

  /// True when the layers are the app's sample rather than the site: a layer
  /// row whose kind and strengths were never edited is the sample's.
  bool get isSample => boreholes.any((Borehole b) => b.isSample);
}

/// The ground the project holds, or an empty block.
GeotechInputs geotechOf(Project? p) {
  if (p == null) {
    return const GeotechInputs(
      boreholes: <Borehole>[],
      foundingDepthM: 0,
      gwtDepthM: 0,
      groundLevelM: 0,
      soilKind: null,
      layers: <SoilLayer>[],
    );
  }
  final layers = layersOf(p);
  final founding = foundingDepthOf(p).value ?? 0;
  final gwt = p.maybeNumber(kGeotechModule, 'gwt') ?? 0;
  final level = p.maybeNumber(kGeotechModule, 'groundLevel') ?? 0;
  final kindIndex = p.maybeNumber(kGeotechModule, 'soilKind')?.round();
  final kind =
      kindIndex != null &&
          kindIndex >= 0 &&
          kindIndex < SoilKind.values.length
      ? SoilKind.values[kindIndex]
      : null;
  return GeotechInputs(
    boreholes: <Borehole>[
      if (layers.isNotEmpty)
        Borehole(
          id: 'BH1',
          xM: 0,
          yM: 0,
          gwtDepthM: gwt,
          groundLevelM: level,
          layers: layers,
        ),
    ],
    foundingDepthM: founding,
    gwtDepthM: gwt,
    groundLevelM: level,
    soilKind: kind,
    layers: layers,
  );
}

/// The layer rows, read off the project's own list.
///
/// A row that is not a map, or a row whose kind is not a soil kind, is dropped
/// rather than guessed at: a layer with an invented kind is a layer the
/// capacity would be computed on and the reader would believe.
List<SoilLayer> layersOf(Project? p) {
  final raw = p?.value<Object>(kGeotechModule, 'layers');
  final out = <SoilLayer>[];
  if (raw is! List) return out;
  for (final row in raw) {
    if (row is! Map) continue;
    final from = _num(row['from']);
    final to = _num(row['to']);
    final kindIndex = _num(row['kind'])?.round();
    if (from == null || to == null || kindIndex == null) continue;
    if (kindIndex < 0 || kindIndex >= SoilKind.values.length) continue;
    if (to <= from) continue;
    out.add(
      SoilLayer(
        fromM: from.toDouble(),
        toM: to.toDouble(),
        kind: SoilKind.values[kindIndex],
        sptN: _num(row['spt'])?.round() ?? 0,
        cuKpa: (_num(row['cu']) ?? 0).toDouble(),
        phiDeg: (_num(row['phi']) ?? 0).toDouble(),
        gammaKnm3: (_num(row['gamma']) ?? 0).toDouble(),
        qAllKpa: (_num(row['qAll']) ?? 0).toDouble(),
        description: row['description'] is String
            ? row['description'] as String
            : '',
      ),
    );
  }
  return out;
}

/// One layer row as the project stores it.
/// One layer row as the project stores it.
///
/// The strengths are nullable and a null writes **no key**: a number the
/// engineer did not enter is not a zero. Zero is a measurement here - a layer
/// with cu = 0 kPa is a layer with no cohesion - and the row that carried 0 for
/// "not entered" made every empty field a measurement of nothing. The reader
/// still hands the engine 0 where the key is absent (the engine's own contract),
/// and the engine's notes name the field that is missing, so the two states are
/// told apart where it matters.
Map<String, dynamic> geotechLayerRow({
  required double fromM,
  required double toM,
  required SoilKind kind,
  double? qAllKpa,
  double? cuKpa,
  double? phiDeg,
  double? gammaKnm3,
  int? sptN,
  String description = '',
}) => <String, dynamic>{
  'from': fromM,
  'to': toM,
  'kind': kind.index,
  if (qAllKpa != null) 'qAll': qAllKpa,
  if (cuKpa != null) 'cu': cuKpa,
  if (phiDeg != null) 'phi': phiDeg,
  if (gammaKnm3 != null) 'gamma': gammaKnm3,
  if (sptN != null) 'spt': sptN,
  if (description.isNotEmpty) 'description': description,
};

/// The bearing pressure the ground gives, and where it came from.
///
/// The layers decide it: the lowest q_all among the layers at the founding
/// level, which is the layer a footing bears on. A block with no q_all on any
/// layer falls back to the one number the project may hold - `footings/qAllow`
/// first, then `soil/bearing`, the two places that number used to be typed - and
/// the answer says so, so a design on a typed number never reads as a design on
/// the report.
class BearingRead {
  const BearingRead({
    required this.kpa,
    required this.fromLayers,
    required this.note,
  });

  final double kpa;

  /// True when the layers decided it.
  final bool fromLayers;

  /// A key the screen translates: which layer, or which typed number.
  final String note;

  bool get known => kpa > 0;
}

/// The bearing pressure for this project, from the layers when they carry one.
BearingRead bearingKpaOf(Project? p) {
  if (p == null) {
    return const BearingRead(
      kpa: 0,
      fromLayers: false,
      note: 'no project is open',
    );
  }
  // One home for the typed pressure: the soil card (`soil/bearing`). The
  // footings key is the older home, read only for a project saved before the
  // move - and it no longer wins over the soil card, which is the order it
  // used to win in.
  final ({double? value, BearingSource source}) typedRead = typedBearingOf(p);
  final double typed = typedRead.value ?? 0;
  final bool typedIsLegacy = typedRead.source == BearingSource.legacy;
  final g = geotechOf(p);
  if (g.layers.isEmpty || g.foundingDepthM <= 0) {
    return BearingRead(
      kpa: typed,
      fromLayers: false,
      note: typed > 0
          ? (typedIsLegacy
                ? 'the bearing pressure from the footings field of an older '
                      'project: the ground has no layers, so nothing derives it'
                : 'the one bearing pressure the project holds: the ground has '
                      'no layers, so nothing derives it')
          : 'the ground has no layers and no bearing pressure is entered',
    );
  }
  final at = bearingAtFounding(g.boreholes, g.foundingDepthM);
  if (at.fromLayers) {
    return BearingRead(
      kpa: at.qAllKpa,
      fromLayers: true,
      note:
          'the lowest q_all at the founding level: ${at.boreholeId}, layer '
          '${at.layerFromM.toStringAsFixed(1)}-${at.layerToM.toStringAsFixed(1)} m',
    );
  }
  return BearingRead(
    kpa: typed,
    fromLayers: false,
    note: typed > 0
        ? (typedIsLegacy
              ? 'no layer carries a q_all, so the typed pressure decides - and '
                    'it is the footings field of an older project'
              : 'no layer carries a q_all, so the typed pressure decides')
        : 'no layer carries a q_all and none is typed',
  );
}

/// The ground block as one JSON string: what a project file carries, and what
/// the plate's notes are written from.
String geotechJson(Project? p) => jsonEncode(<String, dynamic>{
  for (final String k in kGeotechKeys) k: p?.value<Object>(kGeotechModule, k),
});

num? _num(Object? v) {
  if (v is num) return v.isFinite ? v : null;
  if (v is String) return parseFinite(v.trim().replaceAll(',', '.'));
  return null;
}
