// The footings the model carries, from the footings the app designed.
//
// The 3D screens draw a pad only when the model holds a FootingNode, and
// nothing used to build one: the model carried the grid, the floors, the storey
// height and the design load, so the pads the engine designs could not reach a
// pixel. This is that producer, and it is read-only for the view: nothing here
// changes a design, it only says where the pads stand and how big they are.
//
// The pads are placed on the grid the model already has, in the order the
// project lists them, one per intersection. That is where a column stands, and
// the footing under it is the one the engine designed for it.
import './building_model.dart';
import '../foundation/footing_engine.dart';

/// The grid lines, in metres, from the spans.
List<double> gridLines(List<double> spans) {
  final lines = <double>[0];
  for (final s in spans) {
    lines.add(lines.last + s);
  }
  return lines;
}

/// One FootingNode per designed footing, on the model's own grid.
///
/// Null when there is nothing to draw, which is the model's own convention: a
/// screen draws what is here and says so when it is not.
/// The column number a footing's own code names, or null.
///
/// A footing code is a column code, sometimes with a group suffix: 'C1' and
/// 'C1-G1' both name column C1. Anything else names no column, and a footing
/// that names no column is not placed.
int? columnNumberIn(String code) {
  final m = RegExp(r'^C(\d+)').firstMatch(code);
  return m == null ? null : int.parse(m.group(1)!);
}

/// A footing the resolver could not place: he designed it, and the model has no
/// column where its code says it stands.
///
/// It is not a pad at zero. Zero is a position like any other and a drawing
/// would put the pad at the grid origin, which is a place somebody will believe.
/// The footing keeps its size here so the screen can print it, and nothing draws
/// it.
class UnplacedFooting {
  const UnplacedFooting({
    required this.code,
    required this.widthM,
    required this.lengthM,
    required this.depthM,
    required this.reason,
  });

  final String code;
  final double widthM;
  final double lengthM;
  final double depthM;

  /// Why it has no place: its code names no column in the model, or names one
  /// the model does not carry.
  final String reason;
}

/// What the resolver found: the pads to draw, and the lists the screen has to
/// say in words.
class FootingsOnModel {
  const FootingsOnModel({
    required this.pads,
    required this.unplaced,
    required this.shared,
  });

  /// The footings that stand somewhere: one pad each, at the column its code
  /// names. A footing with no column is not here - it is in [unplaced], with its
  /// size and the reason, so it neither vanishes nor is drawn at a guess.
  final List<FootingNode> pads;

  /// The footings with no place, each with its numbers and the reason.
  final List<UnplacedFooting> unplaced;

  /// Columns claimed by more than one footing, with every code that claims it.
  final Map<String, List<String>> shared;

  bool get clean => unplaced.isEmpty && shared.isEmpty;
}

/// One FootingNode per designed footing, placed at the column its code names.
FootingsOnModel footingsOnModel(BuildingModel model, FootingsDesign design) {
  final byId = {for (final c in model.columns) c.id: c};
  final pads = <FootingNode>[];
  final unplaced = <UnplacedFooting>[];
  final claims = <String, List<String>>{};

  for (final r in design.results) {
    final n = columnNumberIn(r.code);
    final column = n == null ? null : byId['C$n'];
    if (column == null) {
      // No column, no place. The footing is kept with its size and the reason,
      // and it is not drawn: a pad at zero is a pad at the grid origin.
      unplaced.add(
        UnplacedFooting(
          code: r.code,
          widthM: r.sizeBM,
          lengthM: r.sizeLM,
          depthM: r.thicknessMm / 1000,
          reason: n == null
              ? 'its code names no column'
              : 'the model has no column C$n',
        ),
      );
      continue;
    }
    claims.putIfAbsent(column.id, () => []).add(r.code);
    pads.add(
      FootingNode(
        id: r.code,
        xM: column.xM,
        yM: column.yM,
        widthM: r.sizeBM,
        lengthM: r.sizeLM,
        depthM: r.thicknessMm / 1000,
        columnId: column.id,
        columnBMm: r.columnBMm,
        columnHMm: r.columnHMm,
      ),
    );
  }

  return FootingsOnModel(
    pads: pads,
    unplaced: unplaced,
    shared: {
      for (final e in claims.entries)
        if (e.value.length > 1) e.key: e.value,
    },
  );
}

// There was a `modelFootings` here that returned the pads alone, or null when
// there were none. It is gone on purpose: a function that can come back empty
// has to be able to say why, and a bare list - or a null - cannot. A caller
// takes `footingsOnModel(...).pads` and reads `.unplaced` beside it.
