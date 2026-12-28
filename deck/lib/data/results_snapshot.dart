// The results board's numbers, in the shape the board's cards read them.
//
// This is the snapshot the five cards (`plan_card`, `elevation_card`,
// `donut_card`, `indicators_card`, `checks_card`) and the page around them were
// written against. It used to be `Sample`, a class of constants copied from the
// workbook: a page that printed them showed a building nobody had opened. The
// shape is kept, the values are the open project's own, and a value the engine
// does not produce is null - the card prints «مش محسوب» and the reason, it is
// never a sample and never a zero.
import 'models.dart';

class ResultsSnapshot {
  ResultsSnapshot._();

  /// The snapshot the page is building from. Set once per frame by
  /// [ofProject]; null before the first build.
  static ResultsSnapshot current = ResultsSnapshot._empty();

  factory ResultsSnapshot._empty() => ResultsSnapshot._values();

  ResultsSnapshot._values();

  // ------------------------------------------------------------- the project
  String? projectAr;
  String? projectEn;
  String designerAr = 'م. عبدالرحمن ممدوح خلف';
  String designerEn = 'Eng. Abdelrahman Mamdouh Khalaf';
  DateTime? dateValue;

  // -------------------------------------------------------------- the building
  int floors = 0;
  int maxFloors = 0;
  double planW = 0;
  double planD = 0;
  double planArea = 0;
  List<double> baysX = const <double>[];
  List<double> baysY = const <double>[];
  int columnsPerFloor = 0;
  int columnGroups = 0;
  int footingCount = 0;
  double builtArea = 0;
  List<double> levels = const <double>[0];
  int slabMm = 0;
  int beamMm = 0;
  int columnMm = 0;

  /// Cumulative grid-line positions in metres.
  List<double> get gridX => _cumulative(baysX);
  List<double> get gridY => _cumulative(baysY);

  static List<double> _cumulative(List<double> bays) {
    final List<double> out = <double>[0.0];
    double acc = 0.0;
    for (final double b in bays) {
      acc += b;
      out.add(acc);
    }
    return out;
  }

  // ------------------------------------------------------------ the quantities
  double? concreteM3;
  double? steelT;
  double? cementBags;
  double? cementT;
  double? sandM3;
  double? gravelM3;
  double? bricks;

  /// The rates under each card, computed from the two figures above and the
  /// built area. Null when the figure they divide is not there.
  double? get concretePerM2 =>
      concreteM3 == null || builtArea <= 0 ? null : concreteM3! / builtArea;
  double? get steelPerM3 =>
      steelT == null || concreteM3 == null || concreteM3! <= 0
          ? null
          : steelT! * 1000 / concreteM3!;
  double? get steelPerM2 =>
      steelT == null || builtArea <= 0 ? null : steelT! * 1000 / builtArea;

  // ------------------------------------------------------------------ splits
  //
  // The engine does not split any of these, so they are empty and the cards say
  // so. They are named here, in the shape the cards read, so that the day the
  // engine produces a split it is a value assigned in [fill], not a card
  // rewritten.
  List<Slice> concreteByElement = const <Slice>[];
  List<Slice> steelByDiameter = const <Slice>[];
  List<Slice> cementByUse = const <Slice>[];
  List<Slice> sandByUse = const <Slice>[];
  List<Slice> bricksSplit = const <Slice>[];
  List<Slice> aggregates = const <Slice>[];

  List<CheckRow> checks = const <CheckRow>[];
  List<Indicator> indicators = const <Indicator>[];

  // ------------------------------------------------------------------- status
  int? reviewCount;
  int? numericFailures;
  String? qa;

  /// What a card prints in place of a figure the engine does not produce.
  bool get hasConcrete => concreteM3 != null;
  bool get hasSteel => steelT != null;
  bool get hasCement => cementBags != null;
  bool get hasSand => sandM3 != null;
  bool get hasGravel => gravelM3 != null;
  bool get hasBricks => bricks != null;
}
