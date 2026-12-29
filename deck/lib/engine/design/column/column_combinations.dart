// The column demand as the clause's combinations produce it, one case at a
// time, with the equation and the page that made it.
//
// The design used to hold one gravity axial (1.40 D + 1.60 L, built in
// `loads_engine`) and one envelope moment, which is two numbers from two
// different arithmetic chains that were never added by the clause. This file
// builds the combinations properly: every case the frame solved becomes a
// [LoadCase], `runCombinations` applies (3-1) to (3-12) from p.3-2 and 3-3, and
// the result carries the equation's own id and page beside the number so the
// screen can print what the column was designed on.
//
// One rule is this file's and it is stated, not hidden: a column is governed by
// the combination whose resultant moment is largest, and the axial that goes
// forward is that same combination's. Picking the largest moment from one
// combination and the largest axial from another is the mixing the envelope
// fix removed, one level up.
import '../../input/project/seismic_inputs.dart';
import '../loads/combination_engine.dart';
import '../misc/frame3_for_model.dart';

/// One column's demand from one combination.
class ColumnCombinationDemand {
  const ColumnCombinationDemand({
    required this.combinationId,
    required this.label,
    required this.page,
    required this.axialKN,
    required this.mxKNm,
    required this.myKNm,
  });

  final String combinationId;

  /// The equation as the clause prints it, and its page.
  final String label;
  final String page;

  final double axialKN;
  final double mxKNm;
  final double myKNm;

  double get resultantKNm => _hypot(mxKNm, myKNm);

  Map<String, Object?> toJson() => <String, Object?>{
        'combination': combinationId,
        'equation': label,
        'page': page,
        'N': axialKN,
        'Mx': mxKNm,
        'My': myKNm,
      };
}

double _hypot(double a, double b) {
  // No dart:math here on purpose: the value is compared, not printed, and the
  // square is enough to order two pairs.
  return a * a + b * b;
}

/// The combinations a column is designed on, worst first, and which one
/// governs.
class ColumnCombinations {
  const ColumnCombinations({required this.demands, required this.notes});

  final List<ColumnCombinationDemand> demands;

  /// Why a family is missing - no seismic case, no building use, and so on.
  final List<String> notes;

  bool get isEmpty => demands.isEmpty;

  /// The combination with the largest resultant moment. Null when the column
  /// has no combination at all, which is a refusal and not a zero.
  ColumnCombinationDemand? get governing {
    if (demands.isEmpty) return null;
    var best = demands.first;
    for (final ColumnCombinationDemand d in demands) {
      if (d.resultantKNm > best.resultantKNm) best = d;
    }
    return best;
  }
}

/// The cases the frame solved, sorted into the clause's load types.
///
/// A case name is the frame's, and the frame names a lateral case after the
/// module that produced it: `seismic x`, `seismic y`, `wind x`. Anything else
/// is gravity. The sort is by the name the producer chose, and a name this file
/// does not recognise is refused by name rather than guessed at.
class _Cases {
  _Cases(this.dead, this.live, this.wind, this.seismic, this.unrecognised);
  final String? dead;
  final List<String> live;
  final List<String> wind;
  final List<String> seismic;
  final List<String> unrecognised;
}

_Cases _classify(Iterable<String> names) {
  String? dead;
  final List<String> live = <String>[];
  final List<String> wind = <String>[];
  final List<String> seismic = <String>[];
  final List<String> other = <String>[];
  for (final String n in names) {
    if (n.startsWith('gravity')) {
      dead = n;
    } else if (n.startsWith('live')) {
      live.add(n);
    } else if (n.startsWith('wind')) {
      wind.add(n);
    } else if (n.startsWith('seismic')) {
      seismic.add(n);
    } else {
      other.add(n);
    }
  }
  return _Cases(dead, live, wind, seismic, other);
}

/// The combinations for every column the envelope reached, keyed `C3|2`.
Map<String, ColumnCombinations> columnCombinations(
  Frame3Envelope envelope, {
  required BuildingUse? use,
  double? deadTotalKN,
  double? liveTotalKN,
}) {
  final Map<String, ColumnCombinations> out = <String, ColumnCombinations>{};
  final _Cases sorted = _classify(envelope.byCase.keys);
  final List<String> notes = <String>[];

  if (sorted.dead == null) {
    notes.add('مفيش حالة جاذبية في الظرف، فمفيش تركيبة تقرأ منها D.');
  }
  if (sorted.unrecognised.isNotEmpty) {
    notes.add('حالات مش معروفة النوع، ومابتتدخلش تركيبة: '
        '${sorted.unrecognised.join(", ")}');
  }

  // Every case the frame solved carries the whole gravity load - the lateral
  // cases are solved on a building with its floors on, and the live cases are
  // gravity plus one span's live. So a case's effects are not its own type's:
  // the dead load is in all of them. Each family is therefore taken as a
  // DIFFERENCE from the gravity case, which is the only way (3-1)'s 1.40 D and
  // (3-5)'s 1.12 D are not counted twice. Reading the cases as they stand put
  // 3854 kN on an interior column whose share of the building is 870.
  final String? gravityCase = sorted.dead;

  (double, double, double) effectsOf(String key, String caseName) {
    final SpaceColumnMoment? m = envelope.byCase[caseName]?[key];
    final double n = _axial(envelope, key, caseName);
    final SpaceColumnMoment? g =
        gravityCase == null ? null : envelope.byCase[gravityCase]?[key];
    final double gn = gravityCase == null ? 0 : _axial(envelope, key, gravityCase);
    return (
      (m?.momentXKNm ?? 0) - (g?.momentXKNm ?? 0),
      (m?.momentYKNm ?? 0) - (g?.momentYKNm ?? 0),
      n - gn,
    );
  }

  // The case of a family whose difference from gravity has the largest
  // resultant moment: one case at a time, never one case's Mx with another's My.
  String? worstOf(String key, List<String> names) {
    String? best;
    double bestR = -1;
    for (final String n in names) {
      final (double, double, double) e = effectsOf(key, n);
      final double r = e.$1 * e.$1 + e.$2 * e.$2;
      if (r > bestR) {
        bestR = r;
        best = n;
      }
    }
    return best;
  }

  // Every column|storey key that any case reached.
  final Set<String> keys = <String>{};
  for (final Map<String, SpaceColumnMoment> m in envelope.byCase.values) {
    keys.addAll(m.keys);
  }

  for (final String key in keys) {
    final String columnId = key.split('|').first;
    final List<LoadCase> cases = <LoadCase>[];

    if (gravityCase != null) {
      final (double, double, double) d = effectsOf(key, gravityCase);
      cases.add(LoadCase(
        name: 'D',
        type: LoadCaseType.dead,
        effects: <String, double>{
          EffectKeys.axial: _axial(envelope, key, gravityCase),
          EffectKeys.momentX: d.$1,
          EffectKeys.momentY: d.$2,
        },
      ));
    }

    void addFamily(List<String> names, LoadCaseType type, String name) {
      final String? worst = worstOf(key, names);
      if (worst == null) return;
      final (double, double, double) e = effectsOf(key, worst);
      cases.add(LoadCase(
        name: name,
        type: type,
        effects: <String, double>{
          EffectKeys.axial: e.$3,
          EffectKeys.momentX: e.$1,
          EffectKeys.momentY: e.$2,
        },
      ));
    }

    addFamily(sorted.live, LoadCaseType.live, 'L');
    addFamily(sorted.seismic, LoadCaseType.seismic, 'S');
    addFamily(sorted.wind, LoadCaseType.wind, 'W');

    if (cases.isEmpty) continue;

    final CombinationReport report = runCombinations(
      cases: cases,
      use: use,
      deadTotalKN: deadTotalKN,
      liveTotalKN: liveTotalKN,
      includeServiceability: false,
    );
    final List<ColumnCombinationDemand> demands = <ColumnCombinationDemand>[
      for (final CombinationResult r in report.results)
        if (r.combination.ultimate)
          ColumnCombinationDemand(
            combinationId: r.combination.id,
            label: r.combination.label,
            page: LoadCombinations.page,
            axialKN: r.values[EffectKeys.axial] ?? 0,
            mxKNm: r.values[EffectKeys.momentX] ?? 0,
            myKNm: r.values[EffectKeys.momentY] ?? 0,
          ),
    ];
    if (demands.isEmpty) continue;
    out['$columnId|${key.split("|").last}'] = ColumnCombinations(
      demands: demands,
      notes: <String>[...notes, ...report.gates.map((CombinationGate g) => g.message)],
    );
  }
  return out;
}

double _axial(Frame3Envelope e, String key, String caseName) {
  // The axial is keyed by the member label the frame gives the column, which
  // carries the LEVEL index: `C3@0` is the first storey above the base. The
  // moment key carries the storey number after a pipe, so the two differ by
  // one - reading the storey number straight into the label gave every column
  // the axial of the storey above it, and the top storey a zero.
  final List<String> parts = key.split('|');
  final int level = int.parse(parts[1]) - 1;
  return e.axialsByCase[caseName]?['${parts[0]}@$level'] ?? 0;
}

double _worstAxial(Frame3Envelope e, String key, List<String> names) {
  var worst = 0.0;
  for (final String n in names) {
    final double v = _axial(e, key, n).abs();
    if (v > worst) worst = v;
  }
  return worst;
}
