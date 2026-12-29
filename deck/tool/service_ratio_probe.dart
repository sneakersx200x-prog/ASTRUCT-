// The service ratio, before and after: what the stale number cost a pad.
//
// The ratio the footing design divides a factored load by used to be stored in
// `footings/serviceRatio` and read from there, while the loads screen computed
// the same number and wrote it nowhere. So a live load moved the factored load
// and the ratio stayed at the value of the building the project was made for.
//
// This probe measures that on the reference building: the same building at a
// live load of 2.0 and of 3.0, designed twice - once with the ratio the old path
// stored (1.445, the ratio of the 2.0 building), and once with the ratio the
// loads give at that live load - and prints the pad sizes each way.
//
//   dart run tool/service_ratio_probe.dart
//
// Every number it prints is computed by the engines on this tree, the same
// `footingsFor3D` the 3D and the sheets call. Nothing is typed in.

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/footings_for_3d.dart';
import 'package:astruct/engine/input/project/footings_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/service_ratio_read.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';

/// The pad with the largest area, which is the one the ratio moves first.
FootingNode? _largest(PadsFor3D pads) {
  FootingNode? big;
  for (final FootingNode p in pads.pads) {
    if (big == null || p.widthM * p.lengthM > big.widthM * big.lengthM) {
      big = p;
    }
  }
  return big;
}

String _size(FootingNode? p) => p == null
    ? 'no pad'
    : '${p.widthM.toStringAsFixed(2)} x ${p.lengthM.toStringAsFixed(2)} m';

String _area(PadsFor3D pads) => pads.pads
    .fold<double>(0, (double s, FootingNode p) => s + p.widthM * p.lengthM)
    .toStringAsFixed(2);

void main() {
  // The ratio the old path stored: what the loads gave when the project was
  // made, at the reference building's own live load of 2.0.
  final Project base = referenceProject();
  final double? stored = serviceRatioFromLoads(base)?.ratio;
  // ignore: avoid_print
  print('stored ratio in footings/serviceRatio: '
      '${stored?.toStringAsFixed(4) ?? 'none'}');

  for (final double live in <double>[2.0, 3.0]) {
    final Project p = referenceProject();
    p.setValue('loads', 'live', live);
    final BuildingModel model = referenceBuilding(p);

    // (a) The old behaviour: the stored number wins, whatever the loads say.
    p.setValue(kFootingsModule, kServiceRatioKey, stored);
    p.setValue(kFootingsModule, kServiceRatioOverrideKey, true);
    final PadsFor3D stale = footingsFor3D(model, p);

    // (b) The fix: the ratio comes from this project's loads.
    p.clear(kFootingsModule, kServiceRatioKey);
    p.clear(kFootingsModule, kServiceRatioOverrideKey);
    final PadsFor3D fixed = footingsFor3D(model, p);
    final ServiceRatioRead read = serviceRatioReadOf(p);

    // ignore: avoid_print
    print('');
    // ignore: avoid_print
    print('live $live kN/m2');
    // ignore: avoid_print
    print('  ratio: stored ${stored?.toStringAsFixed(4) ?? '-'} · '
        'computed ${read.computed?.toStringAsFixed(4) ?? '-'}'
        '${read.capped ? ' (capped at 1.5)' : ''}');
    // ignore: avoid_print
    print('  stale ratio: ${stale.pads.length} pads, largest '
        '${_size(_largest(stale))}, total area ${_area(stale)} m2'
        '${stale.refusal != null ? ' · refused: ${stale.refusal}' : ''}');
    // ignore: avoid_print
    print('  computed ratio: ${fixed.pads.length} pads, largest '
        '${_size(_largest(fixed))}, total area ${_area(fixed)} m2'
        '${fixed.refusal != null ? ' · refused: ${fixed.refusal}' : ''}');

    final FootingNode? a = _largest(stale);
    final FootingNode? b = _largest(fixed);
    if (a != null && b != null) {
      // ignore: avoid_print
      print('  difference on the largest pad: '
          '${((b.widthM * b.lengthM) - (a.widthM * a.lengthM)).toStringAsFixed(2)}'
          ' m2 (${(b.widthM - a.widthM).toStringAsFixed(2)} m on B, '
          '${(b.lengthM - a.lengthM).toStringAsFixed(2)} m on L)');
    }
  }
}
