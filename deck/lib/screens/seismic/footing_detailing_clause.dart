// 6-7-5-1, the clause the bases are detailed to, as the verification page
// prints it: the sentence in the page's own language.
//
// The clause belongs to the frame's detailing list, but its words do not
// belong in an engine: an engine that prints a sentence in one language is an
// engine no other language can use. This file is the page's, and it carries
// both languages and picks one by the page's own direction - the same shape
// `SeismicRow.noteIn` uses for the gates.
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/seismic/seismic_detailing.dart';

/// The clause for one footing, in the page's language.
///
/// The state is the engine's: whether the dowel's embedment reaches the length
/// the clause asks, and whether the column is in tension under 0.90D − E_v.
/// Only the words change with the language, never the verdict.
DetailingClause footingSeismicClause(FootingResult r, {required bool arabic}) {
  final double? axial = r.equilibrium?.axialKN;
  final double required =
      r.dowelInTension ? r.dowelTensionMm : r.dowelCompressionMm;
  final bool longEnough = r.availableEmbedmentMm + 1e-9 >= required;
  final String available = r.availableEmbedmentMm.toStringAsFixed(0);
  final String needed = required.toStringAsFixed(0);

  final String dowelNote = arabic
      ? 'المتاح $available مم والمطلوب $needed مم '
            '${r.dowelInTension ? '(شد)' : '(ضغط)'}'
            '${r.dowelBent ? '، والرجل القائمة مرسومة' : '، والرجل القائمة مش مرسومة'}'
      : 'available $available mm, required $needed mm '
            '(${r.dowelInTension ? 'tension' : 'compression'})'
            '${r.dowelBent ? ', and the right-angle leg is drawn' : ', and the right-angle leg is not drawn'}';

  final String tensionNote;
  if (axial == null) {
    tensionNote = arabic
        ? 'مفيش حالة زلزالية معلنة، فمش معروف إذا كان العمود بيتعرض لشد، '
              'والتسليح العلوي مش مصمم'
        : 'no seismic case is stated, so whether the column sees tension is not '
              'known, and the top steel is not designed';
  } else if (axial <= 0) {
    tensionNote = arabic
        ? 'العمود في شد ${(-axial).toStringAsFixed(1)} kN تحت 0.90D − E_v، '
              'والبند بيطلب تسليح علوي، والمحرك مابيصممهوش'
        : 'the column is in tension ${(-axial).toStringAsFixed(1)} kN under '
              '0.90D - E_v, the clause asks for top steel, and this engine does '
              'not design it';
  } else {
    tensionNote = arabic
        ? 'المحوري الزلزالي +${axial.toStringAsFixed(1)} kN: مفيش شد، '
              'فمفيش تسليح علوي مطلوب'
        : 'the seismic axial is +${axial.toStringAsFixed(1)} kN: no tension, so '
              'no top steel is required';
  }

  return DetailingClause(
    clause: '6-7-5-1',
    page: 'p.6-77',
    title: arabic
        ? 'القواعد وأساسات اللبشة وهامات الخوازيق تحت أحمال الزلازل'
        : 'Footings, raft foundations and pile heads under seismic loads',
    items: <DetailingItem>[
      DetailingItem(
        item: 'أ',
        text: arabic
            ? 'عمود أو حائط: أسياخه تمتد داخل القاعدة بطول التماسك مع رجل بزاوية قائمة'
            : 'a column or a wall: its bars extend into the footing for the bond '
                  'length, with a right-angle leg',
        state: !longEnough
            ? DetailingState.missing
            : (r.dowelBent ? DetailingState.applied : DetailingState.partial),
        where: 'footing_engine.dart: availableEmbedmentMm / dowelTensionMm',
        note: dowelNote,
      ),
      DetailingItem(
        item: 'ج',
        text: arabic
            ? 'قاعدة يرتكز عليها عمود قد يتعرض لقوى شد من الزلازل: تسليح علوي لعزم الشد'
            : 'a footing under a column that may see seismic tension: top steel '
                  'for the tension moment',
        state: axial == null
            ? DetailingState.missing
            : (axial <= 0 ? DetailingState.missing : DetailingState.applied),
        where: 'footing_engine.dart: FootingEquilibrium.axialKN',
        note: tensionNote,
      ),
    ],
  );
}
