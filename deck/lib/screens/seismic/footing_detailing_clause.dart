// 6-7-5-1, the clause the bases are detailed to, as the verification page
// prints it.
//
// The clause belongs to the frame's detailing list, but its words do not
// belong in an engine: an engine that prints a sentence in one language is an
// engine no other language can use. This file is the page's, and every sentence
// it prints comes out of the dictionary - `no_inline_pair` is the guard that
// stops a page carrying its own Arabic beside it.
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/seismic/seismic_detailing.dart';
import '../../l10n/l10n.dart';

/// The clause for one footing, in the page's language.
///
/// The state is the engine's: whether the dowel's embedment reaches the length
/// the clause asks, and whether the column is in tension under 0.90D − E_v.
/// Only the words change with the language, never the verdict.
DetailingClause footingSeismicClause(FootingResult r) {
  final double? axial = r.equilibrium?.axialKN;
  final double required =
      r.dowelInTension ? r.dowelTensionMm : r.dowelCompressionMm;
  final bool longEnough = r.availableEmbedmentMm + 1e-9 >= required;

  final String dowelNote = trf(
    'available {0} mm, required {1} mm ({2}){3}',
    <String>[
      r.availableEmbedmentMm.toStringAsFixed(0),
      required.toStringAsFixed(0),
      r.dowelInTension ? tr('tension') : tr('compression'),
      r.dowelBent
          ? tr(', and the right-angle leg is drawn')
          : tr(', and the right-angle leg is not drawn'),
    ],
  );

  final String tensionNote;
  if (axial == null) {
    tensionNote = tr(
      'no seismic case is stated, so whether the column sees tension is not '
      'known, and the top steel is not designed',
    );
  } else if (axial <= 0) {
    tensionNote = trf(
      'the column is in tension {0} kN under 0.90D - E_v, the clause asks for '
      'top steel, and this engine does not design it',
      <String>[(-axial).toStringAsFixed(1)],
    );
  } else {
    tensionNote = trf(
      'the seismic axial is +{0} kN: no tension, so no top steel is required',
      <String>[axial.toStringAsFixed(1)],
    );
  }

  return DetailingClause(
    clause: '6-7-5-1',
    page: 'p.6-77',
    title: tr('Footings, raft foundations and pile heads under seismic loads'),
    items: <DetailingItem>[
      DetailingItem(
        item: 'أ',
        text: tr(
          'a column or a wall: its bars extend into the footing for the bond '
          'length, with a right-angle leg',
        ),
        state: !longEnough
            ? DetailingState.missing
            : (r.dowelBent ? DetailingState.applied : DetailingState.partial),
        where: 'footing_engine.dart: availableEmbedmentMm / dowelTensionMm',
        note: dowelNote,
      ),
      DetailingItem(
        item: 'ج',
        text: tr(
          'a footing under a column that may see seismic tension: top steel '
          'for the tension moment',
        ),
        state: axial == null
            ? DetailingState.missing
            : (axial <= 0 ? DetailingState.missing : DetailingState.applied),
        where: 'footing_engine.dart: FootingEquilibrium.axialKN',
        note: tensionNote,
      ),
    ],
  );
}
