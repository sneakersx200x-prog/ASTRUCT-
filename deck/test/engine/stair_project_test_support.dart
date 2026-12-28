import 'package:astruct/engine/input/project/project.dart';

Project stairProjectAtStoreyHeightMm(double heightMm) => Project(
  name: 'stair test',
  modules: {
    'model': {'storeyHeightM': heightMm / 1000},
  },
);
