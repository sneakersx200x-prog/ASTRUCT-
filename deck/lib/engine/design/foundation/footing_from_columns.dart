// The footings start from the columns the app designed, not from a typed list.
//
// The screen opened on `sampleFootings()`: a list of rows written into this
// file, with a 1041.055854985 kN column on the first of them. Nothing in the
// app ever computed those numbers, so a footing the engineer read as his was a
// footing for a building nobody entered.
//
// What a footing needs is on the column's own row already: the base load, the
// section at the ground, the two joint moments and the column's type. The two
// things this file has to get right are the two that are easy to get wrong:
//
// - **which group.** The design gives one row per group of storeys, not one per
//   column. The footing stands under the bottom group, and that row's `puKN`
//   already carries the floors above it plus the weight of the column groups
//   above it, so it is the base load and not one group's share of it. The
//   envelope over every storey (`mxKNm`) is a different number and would size
//   every footing on a multi-storey building on a moment the ground never sees.
//
// - **what is not there.** A column the frame analysis did not reach has no
//   joint moment, and a footing made for it would be designed on a moment of
//   zero - a claim, not an absence. Those columns are refused by name here, and
//   the screen prints the reason instead of a row.
//
// Pure Dart: no Flutter, no file.

import '../column/column_engine.dart';
import 'footing_engine.dart';

/// The footings the columns give, and the columns that give none.
class FootingsFromColumns {
  const FootingsFromColumns({
    required this.inputs,
    required this.refused,
    this.notComputed,
    this.missing = const <String>[],
  });

  /// One row per designed column, in the design's own order.
  final List<FootingInput> inputs;

  /// The inputs that stopped the design, in short names the screen translates:
  /// 'f_cu', 'f_y', 'end cases'. Empty when the design ran.
  final List<String> missing;

  /// The columns with no footing, by column code, with a short reason the
  /// screen translates: 'no frame analysis', 'the sizing loop did not settle',
  /// 'no base load'.
  /// A column missing from [inputs] and absent here would be a column the
  /// building has and the schedule does not.
  final List<(String, String)> refused;

  /// Why there are no rows at all, when the reason is the design itself rather
  /// than a column. Null when the design ran. An empty list with no sentence is
  /// the "nothing here, nobody knows why" this whole round is about.
  final String? notComputed;

  bool get isEmpty => inputs.isEmpty;
}

/// One footing input per column, on the column's own base load.
///
/// [dowelCount] is the number of dowel bars the footing is detailed with: it is
/// a detail the caller states, not a number this function can know.
FootingsFromColumns footingsFromColumns(
  ColumnsDesign design, {
  int dowelCount = 8,
}) {
  // No groups at all is not a building with no columns: it is a design that
  // did not run, and the caller is owed the input that stopped it.
  if (design.groups.isEmpty) {
    final why = <String>[
      if (design.config.fcu == null) 'f_cu',
      if (design.config.fy == null) 'f_y',
      if (!design.config.effectiveLength.ok) 'end cases',
    ];
    return FootingsFromColumns(
      inputs: const [],
      refused: const [],
      missing: why,
      notComputed: why.isEmpty
          ? 'the column design did not run'
          : 'the column design did not run: ${why.join(' and ')} is not entered',
    );
  }

  final inputs = <FootingInput>[];
  final refused = <(String, String)>[];

  final unanalysed = design.unanalysed.toSet();
  for (var k = 0; k < design.byLocation.length; k++) {
    final rows = design.byLocation[k];
    if (rows.isEmpty) continue;
    // The dead the column brings at its base, from the same location the rows
    // were designed from: the frame holds it before it is divided per storey,
    // so it is taken and not derived back.
    final double? deadKN =
        k < design.locations.length ? design.locations[k].baseDeadKN : null;
    // Bottom group first: the design appends the rows from the ground up.
    final base = rows.first;
    final code = base.code.split('-').first;
    // A column the frame never reached has no joint moment, whatever rows the
    // design kept for it: no footing is made for it here, and it is named in
    // the refusals below.
    if (unanalysed.contains(code)) continue;
    if (base.puKN <= 0) {
      refused.add((code, 'no base load'));
      continue;
    }
    if (!base.settled) {
      refused.add((code, 'the sizing loop did not settle'));
      continue;
    }
    // The joint moment at the ground, bottom storey first. Not the envelope:
    // that is the worst storey of the column, and the footing never sees it.
    //
    // A design that carries one joint moment and no breakdown by storey (the
    // workbook's own rows) gives the row's moment here: it is the envelope, so
    // it is the larger of the two numbers, and a footing sized on the larger is
    // a footing on the safe side of the storey the ground sees. The other
    // direction - zero - is a footing sized on nothing.
    final mx =
        base.mxByStoreyKNm.isNotEmpty ? base.mxByStoreyKNm.first : base.mxKNm;
    final my =
        base.myByStoreyKNm.isNotEmpty ? base.myByStoreyKNm.first : base.myKNm;
    inputs.add(
      FootingInput(
        name: code,
        code: code,
        type: FootingType.of(base.type.code),
        puKN: base.puKN,
        deadKN: deadKN,
        columnBMm: base.bMm,
        columnHMm: base.hMm,
        mxKNm: mx,
        myKNm: my,
        dowelCount: dowelCount,
        // The two moments above are the frame's own, and a column the frame did
        // not reach is refused above instead of arriving here with two zeroes.
        momentsEntered: true,
      ),
    );
  }

  // A column the frame never reached has no row at all, so it is named here
  // rather than dropped: the schedule would otherwise read as a building with
  // fewer columns than the plan has.
  for (final code in design.unanalysed) {
    refused.add((code, 'no frame analysis'));
  }

  return FootingsFromColumns(inputs: inputs, refused: refused);
}
