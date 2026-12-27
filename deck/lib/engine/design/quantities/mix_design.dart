// Concrete mix design by absolute volume, ported from the workbook's
// `الخلطة Mix` sheet (row 28) and its input block `المدخلات Inputs` C108:C121.
//
// Every table below was read from `b501t1d4c_gk-fix.xlsx` on 2026-12-25:
// `جداول Tables` B161:C168 (w/c against mean strength), B172:D175 (water
// against slump and maximum aggregate), C104 (cement bulk density) and C105
// (cement bag). Nothing here is a recalled constant.
//
// This is the only place a cubic metre of concrete is turned into cement, sand,
// gravel and water. The bill multiplies these rates by one volume, so a second
// mix formula anywhere would be a second answer to what a cubic metre holds.
import '../../input/materials/material_tables.dart';
import '../../input/materials/mix_inputs.dart';

/// One computed mix: what a cubic metre of this concrete contains.
class MixDesign {
  const MixDesign({
    required this.inputs,
    required this.meanStrengthMpa,
    required this.waterCementRatioFromStrength,
    required this.waterCementRatio,
    required this.waterKgM3,
    required this.cementKgM3,
    required this.admixtureKgM3,
    required this.aggregateVolumeFraction,
    required this.sandKgM3,
    required this.gravelKgM3,
    required this.densityKgM3,
    required this.bagsPerM3,
    required this.sandM3PerM3,
    required this.gravelM3PerM3,
    required this.notes,
  });

  final MixInputs inputs;

  /// `الخلطة Mix`!B28: `fcu + k*s`.
  final double meanStrengthMpa;

  /// `الخلطة Mix`!C28, interpolated from `جداول Tables` B161:C168.
  final double waterCementRatioFromStrength;

  /// `الخلطة Mix`!D28: `MIN(C28, mx_wcmax)`.
  final double waterCementRatio;

  /// `الخلطة Mix`!E28.
  final double waterKgM3;

  /// `الخلطة Mix`!G28: `MAX(E28/D28, mx_cmin)`.
  final double cementKgM3;

  /// `الخلطة Mix`!I28: `G28*mx_adm/100`.
  final double admixtureKgM3;

  /// `الخلطة Mix`!J28: the absolute volume left for aggregate.
  final double aggregateVolumeFraction;

  /// `الخلطة Mix`!K28.
  final double sandKgM3;

  /// `الخلطة Mix`!L28.
  final double gravelKgM3;

  /// `الخلطة Mix`!M28, the wet density.
  final double densityKgM3;

  /// `الخلطة Mix`!N28: `G28/cem_bag`.
  final double bagsPerM3;

  /// `الخلطة Mix`!O28: `K28/mx_bds`.
  final double sandM3PerM3;

  /// `الخلطة Mix`!P28: `L28/mx_bdg`.
  final double gravelM3PerM3;

  /// What the sheet's own note cell `Q28` would flag, in words, or empty.
  final List<String> notes;

  /// Cement bag mass, kg. `جداول Tables`!C105, held beside the other tables.
  static const double bagKg = cementBagKg;

  /// w/c against mean strength, `جداول Tables` B161:C168, ascending.
  static const List<(double, double)> waterCementTable = <(double, double)>[
    (20, 0.68),
    (25, 0.60),
    (30, 0.53),
    (35, 0.48),
    (40, 0.44),
    (45, 0.40),
    (50, 0.37),
    (60, 0.32),
  ];

  /// Linear interpolation over [waterCementTable], clamped at both ends, which
  /// is what `INDEX(wc_v, MATCH(B28, wc_f, 1))` plus the sheet's own two
  /// branches do.
  static double waterCementFor(double meanStrengthMpa) {
    final t = waterCementTable;
    if (meanStrengthMpa <= t.first.$1) return t.first.$2;
    if (meanStrengthMpa >= t.last.$1) return t.last.$2;
    for (var i = 1; i < t.length; i++) {
      if (meanStrengthMpa <= t[i].$1) {
        final f0 = t[i - 1].$1, v0 = t[i - 1].$2;
        final f1 = t[i].$1, v1 = t[i].$2;
        return v0 + (meanStrengthMpa - f0) / (f1 - f0) * (v1 - v0);
      }
    }
    return t.last.$2;
  }

  /// Throws [ArgumentError] when an input is outside what the workbook's own
  /// tables cover, instead of silently extrapolating.
  static MixDesign compute(MixInputs inputs) {
    final water = inputs.slump.waterFor(inputs.maxAggregateMm);
    if (water == null) {
      throw ArgumentError(
        'the workbook water table carries 20 mm and 40 mm aggregate only, '
        'not ${inputs.maxAggregateMm} mm',
      );
    }
    if (inputs.sandPercent <= 0 || inputs.sandPercent >= 100) {
      throw ArgumentError('sand percentage must be between 0 and 100');
    }
    if (inputs.maxWaterCement <= 0) {
      throw ArgumentError('max w/c must be positive');
    }
    if (inputs.fcuMpa <= 0) {
      throw ArgumentError('fcu must be positive');
    }

    final fcm = inputs.fcuMpa + inputs.k * inputs.stdDeviationMpa;
    final wc0 = waterCementFor(fcm);
    final wc = wc0 < inputs.maxWaterCement ? wc0 : inputs.maxWaterCement;
    final cementByWc = water / wc;
    final cement = cementByWc > inputs.minCementKgM3
        ? cementByWc
        : inputs.minCementKgM3;
    final admix = cement * inputs.admixturePercent / 100;
    final volAgg =
        1 -
        cement / (inputs.sgCement * 1000) -
        water / 1000 -
        inputs.airPercent / 100 -
        admix / 1100;
    if (volAgg <= 0) {
      throw ArgumentError(
        'the absolute volumes already exceed 1 m3 at these inputs: '
        'aggregate volume ${volAgg.toStringAsFixed(4)} m3',
      );
    }
    final sandKg = volAgg * (inputs.sandPercent / 100) * inputs.sgSand * 1000;
    final gravelKg =
        volAgg * (1 - inputs.sandPercent / 100) * inputs.sgGravel * 1000;
    final density = cement + water + sandKg + gravelKg + admix;

    final notes = <String>[
      if (wc0 > inputs.maxWaterCement) 'w/c held to the durability ceiling',
      if (cementByWc < inputs.minCementKgM3) 'cement held to the minimum',
      if (cement > 450) 'cement above 450 kg/m3',
      if (volAgg < 0.55) 'aggregate volume small',
      if (volAgg > 0.8) 'aggregate volume large',
    ];

    return MixDesign(
      inputs: inputs,
      meanStrengthMpa: fcm,
      waterCementRatioFromStrength: wc0,
      waterCementRatio: wc,
      waterKgM3: water,
      cementKgM3: cement,
      admixtureKgM3: admix,
      aggregateVolumeFraction: volAgg,
      sandKgM3: sandKg,
      gravelKgM3: gravelKg,
      densityKgM3: density,
      bagsPerM3: cement / bagKg,
      sandM3PerM3: sandKg / inputs.sandBulkKgM3,
      gravelM3PerM3: gravelKg / inputs.gravelBulkKgM3,
      notes: notes,
    );
  }
}
