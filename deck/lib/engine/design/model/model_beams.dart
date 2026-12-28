// كمرات المبنى: one design per beam line the model carries.
//
// The line's spans, its supports and its loads are the model's; the section,
// the steel and the deflection are `designBeamLineWithLoads`, which is the same
// call the beam card makes for a single beam. This file adds no arithmetic: it
// walks the lines and keeps three lists apart, because they are three different
// answers and one "no result" would hide which one happened.
//
//   * designed - the line has a design, with the line it belongs to;
//   * refused  - the line has no design, with the engine's own reason. A line
//                designed on a missing grade or a missing load is a beam for
//                another building that looks exactly like this one's;
//   * off the grid - beams drawn by hand, which no grid line carries. They are
//                named, not silently dropped, and nothing designs them from a
//                grid they do not stand on.
//
// Pure Dart: no Flutter import, so the list is testable on its own.
import '../loads/beam_loads.dart';
import '../torsion/torsion_engine.dart' show TorsionType;
import './building_model.dart';

/// One line and what the engine made of it.
class BeamOnModel {
  const BeamOnModel({required this.line, this.design, this.refusal});

  final BeamLine line;

  /// The design, when the line has one.
  final BeamLineDesign? design;

  /// Why it has none, in the engine's own words.
  final String? refusal;

  bool get designed => design != null;
}

/// The building's beams: the designs, the refusals, and the beams no grid line
/// carries.
class BeamsOnModel {
  const BeamsOnModel({
    required this.designed,
    required this.refused,
    required this.offGrid,
  });

  final List<BeamOnModel> designed;
  final List<BeamOnModel> refused;

  /// The ids of the beams drawn by hand, which no grid line carries.
  final List<String> offGrid;

  bool get clean => refused.isEmpty && offGrid.isEmpty;

  /// Every line the model carries, designed or refused.
  int get lines => designed.length + refused.length;
}

/// Design every beam line the model carries.
///
/// [fcu] and [fy] are the grades the caller states. Left null they are the
/// project's, and a project without them refuses each line by name rather than
/// designing on 30/400.
///
/// [torsionKnm] and [torsionType] are passed through to the engine unchanged:
/// the type has no default, and a line stated with a torque and no type comes
/// back as the engine's refusal rather than as compatibility torsion.
BeamsOnModel beamsOnModel(
  BuildingModel model, {
  double? fcu,
  double? fy,
  double? torsionKnm,
  TorsionType? torsionType,
}) {
  final designed = <BeamOnModel>[];
  final refused = <BeamOnModel>[];

  for (final BeamLine line in model.beamLines) {
    // The gate first, so the reason is the engine's own sentence about the
    // input that is actually missing, not a generic "no design".
    final String? why = beamLineRefusal(model, line, fcu: fcu, fy: fy);
    if (why != null) {
      refused.add(BeamOnModel(line: line, refusal: why));
      continue;
    }
    final BeamLineDesign? d = designBeamLineWithLoads(
      model,
      line,
      fcu: fcu,
      fy: fy,
      torsionKnm: torsionKnm ?? 0,
      torsionType: torsionType,
    );
    if (d == null) {
      // The grades and the load are there, so what is missing is the line's own
      // geometry: no span to design, or a span with no panel share to carry.
      refused.add(
        BeamOnModel(
          line: line,
          refusal: line.beams.isEmpty
              ? 'the line has no span: every column but one on it was cut away, '
                    'and a member needs two supports'
              : 'the slab shares on this line do not line up with its spans, so '
                    'the load it carries is not known',
        ),
      );
      continue;
    }
    designed.add(BeamOnModel(line: line, design: d));
  }

  return BeamsOnModel(
    designed: designed,
    refused: refused,
    offGrid: <String>[for (final DrawnBeam b in model.drawnBeams ?? const <DrawnBeam>[]) b.id],
  );
}
