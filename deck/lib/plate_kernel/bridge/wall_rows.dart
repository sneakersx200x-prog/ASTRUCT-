// The walls of the model, designed and turned into what the wall plate draws.
//
// Two things this file will not do. It will not read the plan editor, which is
// where a wall's place comes from: the walls are handed in, so the pure-Dart
// engine and the drawing path see the same list. And it will not invent a
// coefficient: k_a and cb_d are the code's, nothing in the app carries them
// yet, and a design run on a number nobody entered is a design for another
// building. A missing input refuses by name, and the refusal says which.

import '../../engine/design/model/building_model.dart';
import '../../engine/design/walls/wall_engine.dart';
import '../plate_kernel.dart';

/// The inputs a wall design needs, every one of them nullable.
///
/// Null is not zero. A wall designed on a zero k_a carries no moment, and a
/// sheet printed from it says the wall is fine - so a null refuses and a zero
/// is the engineer's own zero.
class WallDesignInputs {
  const WallDesignInputs({
    this.fcu,
    this.fy,
    this.fcd,
    this.dc,
    this.dcs,
    this.ka,
    this.cbd,
    this.coverMm,
  });

  final double? fcu, fy, fcd, dc, dcs, ka, cbd, coverMm;

  /// What is missing, by name, in the order the config asks for it.
  List<String> get missing => <String>[
        if (fcu == null) 'fcu',
        if (fy == null) 'fy',
        if (fcd == null) 'fcd',
        if (dc == null) 'dc',
        if (dcs == null) 'dcs',
        if (ka == null) 'ka',
        if (cbd == null) 'cbd',
        if (coverMm == null) 'cover',
      ];

  bool get complete => missing.isEmpty;

  WallConfig toConfig() => WallConfig(
        fcu: fcu!,
        fy: fy!,
        fcd: fcd!,
        dc: dc!,
        dcs: dcs!,
        ka: ka!,
        cbd: cbd!,
        cover: coverMm!,
      );
}

/// The wall plates' inputs, from the model's walls and a complete config.
///
/// Every refusal names the wall and the number it is waiting for: a set that
/// silently drops a wall is a set that says the building has fewer walls than
/// it has.
List<WallPlateInput> wallPlateInputsFor({
  required List<WallNode> walls,
  required WallDesignInputs inputs,
  List<String>? refusals,
}) {
  if (walls.isEmpty) {
    refusals?.add('The model holds no wall, so there is no wall plate');
    return const <WallPlateInput>[];
  }
  final List<String> missing = inputs.missing;
  if (missing.isNotEmpty) {
    refusals?.add(
      'The walls are not computed: ${missing.join(', ')} '
      '${missing.length == 1 ? 'is' : 'are'} not entered',
    );
    return const <WallPlateInput>[];
  }
  final Outcome<List<WallDesign>> designed =
      designWalls(<WallInput>[
    for (final WallNode w in walls)
      WallInput(
        id: w.id,
        x0: w.x0,
        y0: w.y0,
        x1: w.x1,
        y1: w.y1,
        t: w.thicknessM * 1000,
        length: _lengthMm(w),
        height: w.heightM * 1000,
      ),
  ], inputs.toConfig());
  final List<WallDesign> designs = switch (designed) {
    Settled<List<WallDesign>>(value: final List<WallDesign> v) => v,
    Refused<List<WallDesign>>(detail: final String d) => <WallDesign>[
        for (final WallNode w in walls) _refuse(refusals, w, d),
      ].whereType<WallDesign>().toList(),
  };
  if (designs.isEmpty) return const <WallPlateInput>[];

  final List<WallPlateInput> out = <WallPlateInput>[];
  for (final WallDesign d in designs) {
    final double? vDia = d.barDiaMm;
    final double? vSpace = d.barSpacingMm;
    final double? hDia = d.horizontalBarDiaMm;
    final double? hSpace = d.horizontalBarSpacingMm;
    if (vDia == null || vSpace == null || hDia == null || hSpace == null) {
      refusals?.add('${d.input.id}: the design placed no distributed steel');
      continue;
    }
    out.add(WallPlateInput(
      mark: d.input.id,
      lengthMm: d.input.length ?? _lengthMm(
        WallNode(
          id: d.input.id,
          x0: d.input.x0 ?? 0,
          y0: d.input.y0 ?? 0,
          x1: d.input.x1 ?? 0,
          y1: d.input.y1 ?? 0,
          thicknessM: (d.input.t ?? 0) / 1000,
          heightM: (d.input.height ?? 0) / 1000,
        ),
      ),
      heightMm: d.input.height ?? 0,
      thicknessMm: d.input.t ?? 0,
      coverMm: d.coverMm,
      meshes: <WallMesh>[
        WallMesh(
          mark: 'V',
          diameterMm: vDia,
          spacingMm: vSpace,
          direction: 'vertical',
        ),
        WallMesh(
          mark: 'H',
          diameterMm: hDia,
          spacingMm: hSpace,
          direction: 'horizontal',
        ),
      ],
      fcu: inputs.fcu,
      fy: inputs.fy,
    ));
  }
  return out;
}

WallDesign? _refuse(List<String>? refusals, WallNode w, String detail) {
  refusals?.add('${w.id}: $detail');
  return null;
}

double _lengthMm(WallNode w) {
  final double dx = (w.x1 - w.x0) * 1000;
  final double dy = (w.y1 - w.y0) * 1000;
  return (dx * dx + dy * dy) <= 0 ? 0 : math_sqrt(dx * dx + dy * dy);
}

double math_sqrt(double v) {
  var x = v;
  if (x <= 0) return 0;
  var guess = x / 2;
  for (var i = 0; i < 40; i++) {
    guess = (guess + x / guess) / 2;
  }
  return guess;
}
