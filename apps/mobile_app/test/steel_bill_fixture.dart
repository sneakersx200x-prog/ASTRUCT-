// A project with its inputs entered, on either soil.
//
// The schedule prints no steel for a project holding no grade and no load, and
// no footing for one holding no bearing pressure: a test that walks the rows
// hands it what a real project carries. Two soils are offered because they are
// two different buildings - his sheet sizes on 250 kPa, and a pad on 150 is 1.77
// times the area of one on 250, so a comparison against his bill is only a
// comparison of calculations when both are on his soil.
import 'package:astruct/app_state.dart';
import 'package:astruct/footing_engine.dart';
import 'package:astruct/footings_project.dart';

/// The seven loads his workbook holds.
void putHisLoads() {
  final p = AppState.instance.project!;
  for (final e in <String, double>{
    'gConc': 25,
    'finishes': 1.995,
    'plaster': 0.4,
    'partitions': 1,
    'extra': 0,
    'roofFinishes': 2,
    'live': 2,
    'roofLive': 2,
  }.entries) {
    p.setValue('loads', e.key, e.value);
  }
}

/// A building with its inputs entered, sized on [qAllow] kPa.
void villaWithInputs({
  String name = 'Villa 04',
  double qAllow = 150,
  double foundingDepth = 1.5,
}) {
  AppState.instance.project = null;
  AppState.instance.startProjectIfNone(name);
  final p = AppState.instance.project!;
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('cover', 'exposure', 'carbonation');
  p.setValue('cover', 'aggregate', 'carbonate');
  p.setValue('cover', 'aggregateSize', 20);
  p.setValue('cover', 'slab', 20);
  p.setValue('cover', 'beam', 25);
  p.setValue('cover', 'column', 25);
  p.setValue('cover', 'footing', 50);
  p.setValue('cover', 'fireHours', 2);
  p.setValue('cover', 'slabThickness', 140);
  putHisLoads();
  FootingsProject.shared.config = FootingsConfig(
    qAllow: qAllow,
    foundingDepth: foundingDepth,
  );
}
