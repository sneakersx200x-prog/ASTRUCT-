// The soil the project holds: the kinds, the layers, the boreholes, and the
// pressure a founding depth reads out of them.
//
// These live in input/ because the project holds them and a screen prints them.
// They used to sit in design/geotech/geotech_engine.dart, and the project's own
// geotech block imported the engine to reach its own data - an input reaching
// into a design, which test/engine/layer_guard_test.dart exists to stop. Moving
// the class is the fix that guard names; the engine imports and re-exports this
// file, so the callers did not move.

/// The soil classes a report names. No parameter ranges hang off a class: the
/// report's own numbers are the inputs, and nothing here guesses a φ or a cu
/// from a name.
/// Who gave the allowable bearing pressure. The number is only as good as its
/// source, and the source is printed beside it: a value read off a borehole
/// report, a value the engineer typed, or an assumption the app is standing on.
/// The one place a pair of sentences is chosen for the language on screen.
///
/// A twin that has not been written yet falls back to the Arabic. An empty row
/// reads as "there is nothing to say", which is a different and worse claim
/// than "this one is not translated yet", and it is the failure mode this
/// helper exists to make impossible.
String inLang({required bool arabic, required String ar, String? en}) =>
    arabic ? ar : (en ?? ar);

enum QAllSource { report, user, assumed }

extension QAllSourceText on QAllSource {
  String get labelAr => switch (this) {
    QAllSource.report => 'من تقرير الجسات',
    QAllSource.user => 'مُدخلة بإيد المهندس',
    QAllSource.assumed => 'افتراض — مش من تقرير',
  };

  String get labelEn => switch (this) {
    QAllSource.report => 'from the soil report',
    QAllSource.user => 'entered by the engineer',
    QAllSource.assumed => 'an assumption, not from the report',
  };
}

enum SoilKind { gravel, sand, siltySand, clay, siltyClay, rock, fill }

extension SoilKindText on SoilKind {
  String get labelAr => switch (this) {
    SoilKind.gravel => 'زلط',
    SoilKind.sand => 'رمل',
    SoilKind.siltySand => 'رمل غريني',
    SoilKind.clay => 'طفلة',
    SoilKind.siltyClay => 'طفلة غرينية',
    SoilKind.rock => 'صخر',
    SoilKind.fill => 'ردم',
  };

  /// The name the printed sheet uses, which is English only.
  String get labelEn => switch (this) {
    SoilKind.gravel => 'gravel',
    SoilKind.sand => 'sand',
    SoilKind.siltySand => 'silty sand',
    SoilKind.clay => 'clay',
    SoilKind.siltyClay => 'silty clay',
    SoilKind.rock => 'rock',
    SoilKind.fill => 'fill',
  };

  /// Cohesive soils take an undrained strength; the rest take a friction angle.
  bool get cohesive => this == SoilKind.clay || this == SoilKind.siltyClay;
}

class SoilLayer {
  const SoilLayer({
    required this.fromM,
    required this.toM,
    required this.kind,
    this.sptN = 0,
    this.cuKpa = 0,
    this.phiDeg = 0,
    this.gammaKnm3 = 0,
    this.qAllKpa = 0,
    this.qAllSource = QAllSource.user,
    this.description = '',
  });

  final double fromM, toM;
  final SoilKind kind;

  /// Standard penetration blow count, as the report gives it.
  final int sptN;

  /// Undrained shear strength, kPa. Cohesive layers only.
  final double cuKpa;

  /// Angle of internal friction, degrees. Granular layers only.
  final double phiDeg;

  /// Bulk unit weight, kN/m3.
  final double gammaKnm3;

  /// The allowable bearing pressure the report gives for this layer, kPa. Zero
  /// where the report gives none for the layer, and then the layer cannot
  /// govern the design pressure.
  final double qAllKpa;

  /// Who gave [qAllKpa]. The screen prints it beside the number; nothing here
  /// upgrades a typed value to a report value.
  final QAllSource qAllSource;
  final String description;

  double get thicknessM => toM - fromM;
}

class Borehole {
  const Borehole({
    required this.id,
    required this.xM,
    required this.yM,
    required this.gwtDepthM,
    required this.layers,
    this.groundLevelM = 0,
    this.isSample = false,
  });

  /// True where this hole is the screen's sample profile, not the site.
  ///
  /// A sample that computes is a site that is not his: the recommendation, the
  /// founding pressure and the pile capacity all run off these layers, so a
  /// sample hole that is designed from prints a plausible design for ground
  /// nobody surveyed. Nothing designs while any hole here is a sample; the
  /// flag clears the moment he edits a layer of it.
  final bool isSample;

  final String id;
  final double xM, yM;

  /// Depth to the water table below ground level, m. Zero means the water is at
  /// the surface.
  final double gwtDepthM;
  final List<SoilLayer> layers;

  /// The level of the ground surface, in metres, as the report gives it.
  /// Depths are measured down from here, so a layer's level is this minus
  /// its depth. Zero means the report's levels are not entered yet, and the
  /// screen says so rather than printing 0.00 as a level.
  final double groundLevelM;

  bool get hasLevel => groundLevelM != 0;

  /// The level of a depth below this hole's ground surface.
  double levelOf(double depthM) => groundLevelM - depthM;

  double get bottomM => layers.isEmpty
      ? 0
      : layers.map((l) => l.toM).reduce((a, b) => a > b ? a : b);

  SoilLayer? layerAt(double depthM) {
    for (final l in layers) {
      if (depthM >= l.fromM && depthM < l.toM) return l;
    }
    return null;
  }
}

/// What the design should actually use as the allowable bearing pressure, and
/// where it came from.
///
/// A single flat pressure for the whole site is wrong wherever a weaker layer
/// sits under one corner: the footing is designed on the weakest ground it
/// bears on, not on the average. This reads the layer each borehole has at the
/// founding level and takes the lowest pressure among them, naming the borehole
/// and the layer it came from. Where no layer carries a pressure, the flat input
/// is used and the answer says so rather than pretending a layer decided it.
class BearingAtFounding {
  const BearingAtFounding({
    required this.qAllKpa,
    required this.source,
    required this.boreholeId,
    required this.layer,
    required this.layerFromM,
    required this.layerToM,
    required this.fromLayers,
    required this.note,
    this.noteEn,
    this.qAllSource = QAllSource.user,
  });

  /// The same note in the language the sheet is being read in.
  final String? noteEn;

  String noteIn({required bool arabic}) =>
      inLang(arabic: arabic, ar: note, en: noteEn);

  final double qAllKpa;

  /// 'layer' where a layer decided it, 'flat' where the flat input was used.
  final String source;
  final String boreholeId;
  final SoilKind? layer;
  final double layerFromM, layerToM;
  final bool fromLayers;

  /// Who gave the pressure the design is using, carried through so the footing
  /// screen can print it.
  final QAllSource qAllSource;
  final String note;
}

BearingAtFounding bearingAtFounding(
  List<Borehole> boreholes,
  double foundingDepthM, {
  double flatQAllKpa = 0,
}) {
  var best = double.infinity;
  String bestHole = '';
  SoilKind? bestKind;
  var bestFrom = 0.0;
  var bestTo = 0.0;
  var bestSource = QAllSource.user;

  for (final b in boreholes) {
    final l = b.layerAt(foundingDepthM);
    if (l == null) continue;
    if (l.qAllKpa <= 0) continue;
    if (l.qAllKpa < best) {
      best = l.qAllKpa;
      bestHole = b.id;
      bestKind = l.kind;
      bestFrom = l.fromM;
      bestTo = l.toM;
      bestSource = l.qAllSource;
    }
  }

  if (best.isFinite) {
    return BearingAtFounding(
      qAllKpa: best,
      source: 'layer',
      boreholeId: bestHole,
      layer: bestKind,
      layerFromM: bestFrom,
      layerToM: bestTo,
      fromLayers: true,
      qAllSource: bestSource,
      note:
          'الحاكم: ${bestKind?.labelAr ?? ''} في الجسة $bestHole من '
          '${bestFrom.toStringAsFixed(1)} لـ ${bestTo.toStringAsFixed(1)} م، '
          'q_all = ${best.toStringAsFixed(0)} kPa (${bestSource.labelAr})',
      noteEn:
          'Governing: ${bestKind?.labelEn ?? ''} in borehole $bestHole from '
          '${bestFrom.toStringAsFixed(1)} to ${bestTo.toStringAsFixed(1)} m, '
          'q_all = ${best.toStringAsFixed(0)} kPa (${bestSource.labelEn})',
    );
  }

  return BearingAtFounding(
    qAllKpa: flatQAllKpa,
    source: 'flat',
    boreholeId: '',
    layer: null,
    layerFromM: 0,
    layerToM: 0,
    fromLayers: false,
    qAllSource: QAllSource.user,
    note: flatQAllKpa > 0
        ? 'مفيش \u2066q_all\u2069 لكل طبقة في الجسات، فالتصميم على ${flatQAllKpa.toStringAsFixed(0)} \u2066kPa\u2069 '
              'المُدخلة كرقم واحد — وده مش بيشوف طبقة ضعيفة تحت'
        : 'مفيش q_all لكل طبقة ولا رقم واحد مُدخل، فمفيش ضغط تصميم',
    noteEn: flatQAllKpa > 0
        ? 'No layer carries its own q_all, so the design uses the one number '
              'entered, ${flatQAllKpa.toStringAsFixed(0)} kPa - and that does not '
              'see a weak layer underneath'
        : 'No layer carries its own q_all and no single number is entered, so '
              'there is no design pressure',
  );
}
