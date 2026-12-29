/// Line types, pen weights and layers.
///
/// A plate is drawn on layers, and a layer carries three things the plotter
/// uses: a colour, a pen weight in millimetres, and a line type. The weights are
/// the printed ones an engineering office plots with, and nothing else is
/// allowed: a weight off the list is a plotter setting nobody can reproduce.
library;

/// A line's dash pattern, in printed millimetres.
enum LineType {
  continuous,
  dashed,
  center,
  hidden;

  List<double> get dashPatternMm => switch (this) {
    LineType.continuous => const <double>[],
    LineType.dashed => const <double>[6, 3],
    LineType.center => const <double>[12, 3, 2, 3],
    LineType.hidden => const <double>[4, 2],
  };

  String get dxfName => switch (this) {
    LineType.continuous => 'CONTINUOUS',
    LineType.dashed => 'DASHED',
    LineType.center => 'CENTER',
    LineType.hidden => 'HIDDEN',
  };

  /// The pattern in model millimetres for a drawing at [scaleDenominator].
  List<double> patternAt(double scaleDenominator) =>
      [for (final d in dashPatternMm) d * scaleDenominator];
}

/// The pen weights a plate may use, in millimetres.
class LineWeight {
  const LineWeight._();

  static const double w013 = 0.13;
  static const double w018 = 0.18;
  static const double w025 = 0.25;
  static const double w035 = 0.35;
  static const double w050 = 0.50;
  static const double w070 = 0.70;

  static const List<double> allowed = <double>[w013, w018, w025, w035, w050, w070];

  static bool isAllowed(double mm) =>
      allowed.any((a) => (a - mm).abs() < 1e-9);

  /// The nearest allowed weight. A weight off the list is snapped rather than
  /// plotted, so the file says what the pen actually does.
  static double snap(double mm) {
    var best = allowed.first;
    for (final a in allowed) {
      if ((a - mm).abs() < (best - mm).abs()) best = a;
    }
    return best;
  }
}

/// One drawing layer: the unit the plotter and the DXF both key on.
class Layer {
  const Layer({
    required this.name,
    required this.aciColor,
    required this.weightMm,
    required this.lineType,
  });

  /// ACI colour number, 1 to 9, as AutoCAD numbers them.
  final int aciColor;

  final String name;

  /// Pen weight in printed millimetres; one of [LineWeight.allowed].
  final double weightMm;

  final LineType lineType;

  @override
  String toString() => 'Layer($name, aci $aciColor, $weightMm mm)';
}

/// The layers a plate is drawn on, in plotting order.
class LayerSet {
  const LayerSet(this._layers);

  LayerSet.empty() : _layers = const <Layer>[];

  final List<Layer> _layers;

  LayerSet add(Layer layer) {
    final next = <Layer>[..._layers.where((l) => l.name != layer.name), layer];
    return LayerSet(next);
  }

  Layer operator [](String name) {
    for (final l in _layers) {
      if (l.name == name) return l;
    }
    throw ArgumentError('No layer named "$name" in this set');
  }

  bool has(String name) => _layers.any((l) => l.name == name);

  List<Layer> get all => List<Layer>.unmodifiable(_layers);
}

/// The layer names a plate uses, and their pens.
class LayerCatalog {
  const LayerCatalog._();

  static const String outline = 'outline';
  static const String hidden = 'hidden';
  static const String center = 'center';
  static const String mainSteel = 'mainSteel';

  /// The tread lines of a stair plan. Lighter than the flight's own edges: a
  /// tread at the same pen as the edge makes the flight read as a grid of
  /// equal lines instead of a strip with two edges and steps inside it.
  static const String tread = 'tread';
  static const String mesh = 'mesh';

  /// The shrinkage and temperature mesh: a second layer of bars over the main
  /// steel, drawn dashed. It lies at a different depth from the bars it covers,
  /// so on a plan the two would fall on the same line: the dash is what makes
  /// the reader see two fields instead of one line drawn twice.
  static const String shrinkage = 'shrinkage';

  /// Steel above the cut: drawn dashed, so the bender reads top and bottom
  /// apart at a glance instead of reading a grid.
  static const String topSteel = 'topSteel';
  static const String dims = 'dims';
  static const String text = 'text';
  static const String title = 'title';
  static const String hatch = 'hatch';
  static const String rebar = 'rebar';
  static const String section = 'section';
  static const String grid = 'grid';

  static const List<String> names = <String>[
    outline, hidden, center, mainSteel, tread, mesh, shrinkage, topSteel, dims,
    text, title, hatch, rebar, section, grid,
  ];

  /// Concrete and its visible edges; the heaviest pen on the sheet.
  static const Layer outlineLayer = Layer(
    name: outline,
    aciColor: 7,
    weightMm: LineWeight.w035,
    lineType: LineType.continuous,
  );

  static LayerSet get standard => LayerSet(const <Layer>[
    Layer(
      name: outline,
      aciColor: 7,
      weightMm: LineWeight.w035,
      lineType: LineType.continuous,
    ),
    Layer(
      name: hidden,
      aciColor: 8,
      weightMm: LineWeight.w018,
      lineType: LineType.hidden,
    ),
    Layer(
      name: center,
      aciColor: 1,
      weightMm: LineWeight.w013,
      lineType: LineType.center,
    ),
    Layer(
      name: mainSteel,
      aciColor: 1,
      weightMm: LineWeight.w035,
      lineType: LineType.continuous,
    ),
    Layer(
      name: tread,
      aciColor: 8,
      weightMm: LineWeight.w018,
      lineType: LineType.continuous,
    ),
    Layer(
      name: mesh,
      aciColor: 3,
      weightMm: LineWeight.w018,
      lineType: LineType.continuous,
    ),
    Layer(
      name: shrinkage,
      aciColor: 6,
      weightMm: LineWeight.w018,
      lineType: LineType.dashed,
    ),
    Layer(
      name: topSteel,
      aciColor: 4,
      weightMm: LineWeight.w025,
      lineType: LineType.hidden,
    ),
    Layer(
      name: dims,
      aciColor: 7,
      weightMm: LineWeight.w013,
      lineType: LineType.continuous,
    ),
    Layer(
      name: text,
      aciColor: 7,
      weightMm: LineWeight.w018,
      lineType: LineType.continuous,
    ),
    Layer(
      name: title,
      aciColor: 7,
      weightMm: LineWeight.w025,
      lineType: LineType.continuous,
    ),
    Layer(
      name: hatch,
      aciColor: 8,
      weightMm: LineWeight.w013,
      lineType: LineType.continuous,
    ),
    Layer(
      name: rebar,
      aciColor: 5,
      weightMm: LineWeight.w025,
      lineType: LineType.continuous,
    ),
    Layer(
      name: section,
      aciColor: 6,
      weightMm: LineWeight.w050,
      lineType: LineType.center,
    ),
    Layer(
      name: grid,
      aciColor: 8,
      weightMm: LineWeight.w013,
      lineType: LineType.center,
    ),
  ]);
}
