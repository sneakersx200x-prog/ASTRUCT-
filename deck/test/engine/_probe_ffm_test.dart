import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

void main() {
  test('probe', () {
    final m = BuildingModel(
        loads: LoadModel.reference(),);
    final a = footingsForModel(m);
    print('no config: inputs=${a.inputs.length} skipped=${a.skipped.map((s) => "${s.column}:${s.reason}").toList()} missing=${a.missing}');
    final b = footingsForModel(
      m,
      config: const FootingsConfig(qAllow: 250, foundingDepth: 1.5, fcu: 25, fy: 400, serviceRatio: 1.4),
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );
    print('with config: inputs=${b.inputs.length} skipped=${b.skipped.map((s) => "${s.column}:${s.reason}").toList()}');
    for (final r in b.results.take(3)) {
      print('  ${r.code} pu=${r.puKN} size=${r.sizeBM} gross=${r.maxGrossPressure}');
    }
  });
}
