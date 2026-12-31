// The seismic inputs the project holds.
//
// The page keeps its own state while it is open, and writes the whole input
// into the project on every change, as one blob. Two things follow from that:
// the page opens again on the numbers the engineer left it with, and the
// report set can print the seismic sheet without the page being open - a design
// that only exists on the screen cannot leave the phone.
//
// A blob, not twenty keys: the input is one object, and a reader of the project
// file should see it as one. Nothing here computes; it encodes and decodes.

import 'dart:convert';

import '../../../l10n/l10n.dart';

import 'project.dart';
import 'seismic_inputs.dart';

/// The module name in the project file.
const String kSeismicModule = 'seismic';

/// The one key the input is stored under.
const String kSeismicInputKey = 'input';

T? _enumOf<T extends Enum>(List<T> values, Object? name) {
  if (name is! String) return null;
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

double? _d(Object? v) => v is num ? v.toDouble() : null;
bool? _b(Object? v) => v is bool ? v : null;
String? _s(Object? v) => v is String && v.isNotEmpty ? v : null;

/// The input as the project stores it.
String encodeSeismicInput(SeismicInput i) => jsonEncode({
  'place': i.place,
  'ag': i.agG,
  'type': i.spectralType?.name,
  'coast': i.nearMediterraneanCoast,
  'safaga': i.southOfSafagaWithin40Km,
  'soil': i.soil?.name,
  'importance': i.importance?.name,
  'use': i.use?.name,
  'system': i.system?.name,
  'material': i.material.name,
  'ductility': i.ductility?.name,
  'flatSlab': i.flatSlabInSystem,
  'storeys': [
    for (final s in i.storeys) [s.heightM, s.deadKN, s.liveKN, s.elasticDriftM],
    // A row that was started and left keeps its numbers and keeps the gap: a
    // save that dropped it would hand the sheet and the lateral cases a
    // building one storey shorter than the one on screen.
    for (final r in i.storeysDropped) r,
  ],
  'planL': i.planLengthM,
  'planB': i.planWidthM,
  'regularPlan': i.regularInPlan,
  'regularElevation': i.regularInElevation,
  'periodSource': i.periodSource.name,
  'analysisPeriod': i.analysisPeriodS,
  'massRatio': i.participatingMassRatio,
  'baseIsolated': i.baseIsolated,
  'friction': i.frictionCoefficient,
  'reqOverturning': i.requiredOverturningFactor,
  'reqSliding': i.requiredSlidingFactor,
  'driftFixed': i.driftLimitFixedElements,
});

/// The input back, or null when the project holds none - or holds one whose
/// period source was never chosen, because then there is no T1 to print and a
/// sheet without T1 is not a seismic design.
/// Which of a storey row's three numbers is missing.
enum StoreyField { level, dead, live }

/// The row's sentence, in both languages, from the fields that are missing.
///
/// Built here and not at the print site because the row is read once and
/// printed by a plate that runs later: both sides are made now, and the plate
/// picks. See the rule at [arf].
({String ar, String en}) storeyRowGap(int row, List<StoreyField> missing) {
  String name(StoreyField f, {required bool arabic}) {
    final String key = switch (f) {
      StoreyField.level => 'the storey level',
      StoreyField.dead => 'dead load',
      StoreyField.live => 'live load',
    };
    return arabic ? arf(key, const <String>[]) : enf(key, const <String>[]);
  }

  final String joinerAr = arf(' and ', const <String>[]);
  final String joinerEn = enf(' and ', const <String>[]);
  return (
    ar: arf('storey {0}: {1} not entered', <String>[
      '$row',
      missing.map((StoreyField f) => name(f, arabic: true)).join(joinerAr),
    ]),
    en: enf('storey {0}: {1} not entered', <String>[
      '$row',
      missing.map((StoreyField f) => name(f, arabic: false)).join(joinerEn),
    ]),
  );
}

/// The English twin of [storeyGapReason].
String storeyGapReasonEn(String detail) => enf(
  'The seismic storey table has an incomplete row ({0}). A missing number is '
  'not zero: zero reduces the weight and the base shear without showing it, so '
  'the run stops until it is written — and if zero is meant, write it.',
  <String>[detail],
);

/// The sentence a storey table gets when a row is half entered.
///
/// The Arabic is a key in the dictionary and not a literal here: an engine file
/// that carries Arabic is a file whose sentences cannot be found, counted or
/// corrected from one place. [arf] is the Arabic twin whatever the page's
/// language is now, because this sentence is stored in the input and printed
/// later by the gate that stopped the run.
String storeyGapReason(String detail) => arf(
  'The seismic storey table has an incomplete row ({0}). A missing number is '
  'not zero: zero reduces the weight and the base shear without showing it, so '
  'the run stops until it is written — and if zero is meant, write it.',
  <String>[detail],
);

/// The storey table read row by row. A row whose height, dead load or live load
/// is not a number is a gap, not a zero: a dead load of zero is a storey that
/// does not exist, and it would go into the weight and the base shear
/// unchallenged. A row that says 0 in so many words reads as 0.
class _StoreyRows {
  const _StoreyRows(this.read, this.gap, this.gapEn, this.dropped);
  final List<SeismicStorey> read;
  final String? gap;
  final String? gapEn;
  final List<List<double?>> dropped;
}

_StoreyRows _readStoreys(Object? raw) {
  final rows = raw is List ? raw : const [];
  final out = <SeismicStorey>[];
  final gaps = <String>[];
  final gapsEn = <String>[];
  final dropped = <List<double?>>[];
  for (var k = 0; k < rows.length; k++) {
    final row = rows[k];
    final n = k + 1;
    if (row is! List || row.length < 3) {
      final ({String ar, String en}) short = storeyRowGap(n, const []);
      gaps.add(short.ar);
      gapsEn.add(short.en);
      dropped.add([
        if (row is List) _d(row.elementAtOrNull(0)),
        if (row is List) _d(row.elementAtOrNull(1)),
        if (row is List) _d(row.elementAtOrNull(2)),
        if (row is List) _d(row.elementAtOrNull(3)),
      ]);
      continue;
    }
    final h = _d(row[0]);
    final d = _d(row[1]);
    final l = _d(row[2]);
    final missing = <StoreyField>[
      if (h == null) StoreyField.level,
      if (d == null) StoreyField.dead,
      if (l == null) StoreyField.live,
    ];
    if (missing.isNotEmpty) {
      final ({String ar, String en}) line = storeyRowGap(n, missing);
      gaps.add(line.ar);
      gapsEn.add(line.en);
      dropped.add([h, d, l, row.length > 3 ? _d(row[3]) : null]);
      continue;
    }
    out.add(
      SeismicStorey(
        heightM: h!,
        deadKN: d!,
        liveKN: l!,
        elasticDriftM: row.length > 3 ? _d(row[3]) : null,
      ),
    );
  }
  return _StoreyRows(
    out,
    gaps.isEmpty ? null : storeyGapReason(gaps.join(' · ')),
    gapsEn.isEmpty ? null : storeyGapReasonEn(gapsEn.join(' · ')),
    dropped,
  );
}

SeismicInput? decodeSeismicInput(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  Map<String, dynamic> m;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    m = Map<String, dynamic>.from(decoded);
  } catch (_) {
    return null;
  }
  final period = _enumOf(PeriodSource.values, m['periodSource']);
  if (period == null) return null;
  final storeys = _readStoreys(m['storeys']);
  return SeismicInput(
    place: _s(m['place']),
    agG: _d(m['ag']),
    spectralType: _enumOf(SpectralType.values, m['type']),
    nearMediterraneanCoast: _b(m['coast']) ?? false,
    southOfSafagaWithin40Km: _b(m['safaga']) ?? false,
    soil: _enumOf(SoilClass.values, m['soil']),
    importance: _enumOf(ImportanceGroup.values, m['importance']),
    use: _enumOf(BuildingUse.values, m['use']),
    system: _enumOf(StructuralSystem.values, m['system']),
    material: _enumOf(StructuralMaterial.values, m['material']) ??
        StructuralMaterial.reinforcedConcrete,
    ductility: _enumOf(DuctilityLevel.values, m['ductility']),
    flatSlabInSystem: _b(m['flatSlab']) ?? false,
    storeys: storeys.read,
    storeyRowsGap: storeys.gap,
    storeyRowsGapEn: storeys.gapEn,
    storeysDropped: storeys.dropped,
    planLengthM: _d(m['planL']),
    planWidthM: _d(m['planB']),
    regularInPlan: _b(m['regularPlan']),
    regularInElevation: _b(m['regularElevation']),
    periodSource: period,
    analysisPeriodS: _d(m['analysisPeriod']),
    participatingMassRatio: _d(m['massRatio']),
    baseIsolated: _b(m['baseIsolated']) ?? false,
    frictionCoefficient: _d(m['friction']),
    requiredOverturningFactor: _d(m['reqOverturning']),
    requiredSlidingFactor: _d(m['reqSliding']),
    driftLimitFixedElements: _b(m['driftFixed']) ?? false,
  );
}

/// The key the number of frames in the resisting direction is stored under.
///
/// The key lives here, beside the input blob, because it is part of what the
/// project file holds. The readers live in lib/engine/results/seismic_base_shear.dart:
/// an input file may not import a design engine, and running the chapter is a
/// design engine's job.
const String kFramesInDirectionKey = 'framesInDirection';

/// The count per direction.
///
/// One number for both directions was a number read twice: a building braced in
/// X and not in Y said "3 frames" and passed both rows. The two counts are the
/// engineer's, and the grid they are checked against already differs by
/// direction.
const String kFramesInDirectionXKey = 'framesInDirectionX';
const String kFramesInDirectionYKey = 'framesInDirectionY';

/// The ductility the project declares, or null when it declares none.
///
/// One home: the seismic input. It is the page the engineer opens to declare
/// the grade, and it is the input the base shear and the detailing read. The
/// frame page kept its own copy in the widget's state, so the grade he declared
/// was gone the moment he left the page - and the seismic input's answer was
/// never asked for at all. One question with two answers, and the frame read
/// the one nobody kept.
DuctilityLevel? ductilityOf(Project? project) {
  if (project == null) return null;
  final String? raw = project.value<String>(kSeismicModule, kSeismicInputKey);
  return decodeSeismicInput(raw)?.ductility;
}

/// The seismic input as it is stored, with the ductility set to [level].
///
/// A returned string rather than a write: the page writes through the app's one
/// store, and a second writer of the same key is how two copies of an input
/// start.
///
/// The one key is patched in the stored body instead of decoding the whole
/// input and encoding it again, because re-encoding drops every key this build
/// does not know: a file written by a later version would lose what it carried
/// the moment an engineer changed the grade. An empty project gets a body with
/// the grade in it and nothing else, which decodes to "declared, the rest not
/// entered" - true, and the seismic page asks the rest.
String seismicInputWithDuctility(Project? project, DuctilityLevel? level) {
  final Map<String, dynamic> module =
      project?.modules[kSeismicModule] ?? <String, dynamic>{};
  final Object? raw = module[kSeismicInputKey];
  Map<String, dynamic> body = <String, dynamic>{};
  if (raw is String && raw.isNotEmpty) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is Map) body = decoded.cast<String, dynamic>();
  }
  // A body that does not read back is not a body to patch. `decodeSeismicInput`
  // refuses a body with no period source, so patching a grade into an empty or
  // half-written one would produce a file that reads as no input at all - the
  // grade included. The canonical empty input is the honest starting point: it
  // carries the one default the clause prints, and every question the page has
  // still to ask stays unanswered.
  if (decodeSeismicInput(jsonEncode(body)) == null) {
    final Object? canonical =
        jsonDecode(encodeSeismicInput(const SeismicInput()));
    body = (canonical as Map).cast<String, dynamic>();
  }
  body['ductility'] = level?.name;
  return jsonEncode(body);
}
