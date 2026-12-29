// The seismic result as rows: the data, with no widget in it.
//
// The screen, the sheet and the PDF all print the same numbers, and they print
// them from here. A row carries the clause and the page it came from, and says
// which of five things it is - a number, a question still open, a refusal,
// something the build does not carry, or a requirement it carries only part of.
import 'package:astruct/l10n/l10n.dart';

import '../design/seismic/seismic_engine.dart';
import '../design/seismic/seismic_gates.dart';


/// The seismic result as rows, in one place, so the screen and the sheet print
/// the same thing.
///
/// The screen could draw its own numbers and the PDF could draw its own, and
/// they would agree on the day they were written. This file is the reason they
/// cannot disagree later: a row is built once from [SeismicReport], carries the
/// clause and the page it came from, and says which of five things it is - a
/// number, a question still open, a refusal, something the build does not
/// carry, or a requirement it carries only part of.
///
/// The card is what the dashboard shows. It is not a summary of the page: a
/// refusal prints as a refusal with its clause, and a gate the run never
/// reached prints as not reached. A card that printed only the numbers would be
/// the "plausible but wrong" thing this module exists to avoid.
enum SeismicRowKind {
  /// A number the engine computed.
  value,

  /// A question nobody has answered, so no number exists.
  unset,

  /// The run stopped above this row, so it was never computed. A dash here is
  /// the absence of a number and not a number that came out as nothing.
  notComputed,

  /// The chapter refuses the building or the method.
  refused,

  /// A part of the chapter this build does not carry.
  notBuilt,
}

/// One line: the label, the value beside it, where it came from, and the
/// sentence that makes it checkable.
class SeismicRow {
  const SeismicRow({
    required this.label,
    required this.value,
    required this.source,
    required this.kind,
    this.noteAr,
    this.noteEn,
    this.args = const <String>[],
  });

  /// The dictionary's key, not a sentence: the card reads it in the language it
  /// is drawn in, and so does the sheet.
  final String label;

  /// The number and its unit, already formatted and isolated, or the word that
  /// stands where a number would be.
  final String value;

  /// The clause and the printed page, as one line.
  final String source;

  final SeismicRowKind kind;

  /// The sentence under the row, in each language, when there is one.
  ///
  /// Two fields and not one: the row used to carry the gate's Arabic sentence
  /// alone, and the English sheet printed it through docTrf, which had nothing
  /// to translate it with - so the English page carried Arabic. A row whose
  /// sentence exists in one language only is a row the other page cannot print,
  /// and the test walks every row in both.
  final String? noteAr;
  final String? noteEn;

  /// The numbers the sentence's template fills.
  final List<String> args;

  /// The sentence in the language the page is drawn in, or null when the row
  /// has none. A row that has one language and not the other is caught by the
  /// test rather than papered over here.
  String? noteIn(String lang) => lang == 'ar' ? noteAr : noteEn;

  bool get isNumber => kind == SeismicRowKind.value;
}

/// A number with its unit, in its own isolate: a unit that detaches from its
/// number reads as a different number.
String _num(double? v, String unit, {int decimals = 2}) {
  if (v == null) return '—';
  final String n = v.toStringAsFixed(decimals);
  return unit.isEmpty ? '\u2068$n\u2069' : '\u2068$n $unit\u2069';
}

/// The rows the screen and the sheet both print, in the order the chapter
/// builds them: the answer first, then the chain that produced it, then every
/// gate with the state this run gave it.
List<SeismicRow> seismicRows(SeismicReport report) {
  final SeismicValues? v = report.values;
  final List<SeismicRow> out = <SeismicRow>[];
  final SeismicGate? stopped = report.gates.isEmpty ? null : report.gates.first;
  final int stoppedAt = stopped == null
      ? -1
      : seismicGateRegister.indexWhere(
          (SeismicGateSpec s) => s.key == stopped.key,
        );

  out.add(
    SeismicRow(
      label: 'R, and why it is this number',
      value: _num(v?.r, '', decimals: 2),
      source: '6-8-2-1 · p.6-81',
      kind: v == null ? SeismicRowKind.notComputed : SeismicRowKind.value,
      noteAr: arf(
        'R is the grade\'s own value only when every item here is applied.',
        const <String>[],
      ),
      noteEn: enf(
        'R is the grade\'s own value only when every item here is applied.',
        const <String>[],
      ),
    ),
  );
  out.add(
    SeismicRow(
      label: 'The base shear F_b',
      value: _num(v?.baseShearKN, 'kN', decimals: 1),
      source: '8-8-2-2 · p.150',
      kind: v == null ? SeismicRowKind.notComputed : SeismicRowKind.value,
    ),
  );
  out.add(
    SeismicRow(
      label: 'The design base shear',
      value: _num(v?.designBaseShearKN, 'kN', decimals: 1),
      source: '8-8-2-2 · p.151',
      kind: v == null ? SeismicRowKind.notComputed : SeismicRowKind.value,
    ),
  );
  out.add(
    SeismicRow(
      label: 'The design spectrum S_d(T₁)',
      value: _num(v?.sdG, 'g', decimals: 4),
      source: '8-4-2-5 · p.122',
      kind: v == null ? SeismicRowKind.notComputed : SeismicRowKind.value,
    ),
  );
  out.add(
    SeismicRow(
      label: 'The period T₁',
      value: _num(v?.periodS, 's', decimals: 3),
      source: '8-b-2 · p.156',
      kind: v == null ? SeismicRowKind.notComputed : SeismicRowKind.value,
    ),
  );
  // θ has three states, and the row says which: no run at all, a run whose
  // storeys carry no drift (θ not computed, and the second-order amplification
  // therefore unverified), and a measured θ. A zero in the middle state would
  // read as "checked, negligible", which is the one thing it is not.
  final bool thetaMissing = v != null && v.thetaMax == null;
  out.add(
    SeismicRow(
      label: 'The stability coefficient θ',
      value: thetaMissing
          ? 'not computed'
          : _num(v?.thetaMax, '', decimals: 3),
      source: '8-8-2-2 · p.150',
      kind: v == null || thetaMissing
          ? SeismicRowKind.notComputed
          : SeismicRowKind.value,
      noteAr: thetaMissing
          ? arf(
              'θ is not computed: it needs d_r at every storey from a '
              'displacement analysis. The forces printed are S_d λ W, and the '
              'second-order amplification 1/(1-θ) is not verified - review the '
              'drifts.',
              const <String>[],
            )
          : null,
      noteEn: thetaMissing
          ? 'θ is not computed: it needs d_r at every storey from a '
              'displacement analysis. The forces printed are S_d λ W, and the '
              'second-order amplification 1/(1-θ) is not verified - review the '
              'drifts.'
          : null,
    ),
  );

  // The vertical component and the axial the equilibrium checks use. Two rows
  // and not one: the factor changed when E_v was formed, and a safety factor
  // that moved silently is the thing a checker cannot forgive.
  final StabilityCheck? st = v?.stability;
  out.add(
    SeismicRow(
      label: 'The vertical seismic force E_v, table 8-5',
      value: st?.verticalForceKN == null
          ? '—'
          : _num(st!.verticalForceKN, 'kN'),
      source: 'table 8-5 · p.124',
      kind: st?.verticalForceKN == null
          ? SeismicRowKind.notBuilt
          : SeismicRowKind.value,
      noteAr: st?.verticalForceKN == null
          ? arf(
              'The vertical component was not formed, so the two equilibrium '
              'checks run on 0.90D alone and their factor is higher than the '
              'clause asks for.',
              const <String>[],
            )
          : null,
      noteEn: st?.verticalForceKN == null
          ? enf(
              'The vertical component was not formed, so the two equilibrium '
              'checks run on 0.90D alone and their factor is higher than the '
              'clause asks for.',
              const <String>[],
            )
          : null,
    ),
  );
  out.add(
    SeismicRow(
      label: 'The axial for equilibrium, 0.90D - E_v',
      value: st == null ? '—' : _num(st.axialMinKN, 'kN'),
      source: '8-8-2-4 · p.152',
      kind: st == null ? SeismicRowKind.notComputed : SeismicRowKind.value,
      noteAr: st == null
          ? null
          : arf(
              'E_v = S_ve(T1) x W with no R - a judgement, table 8-5 p.124: the '
              'page prints the ratio and the spectrum and stops before the '
              'force. On 0.90D alone the axial was {0} kN; the vertical '
              'component makes it {1} kN.',
              const <String>[],
            ),
      noteEn: st == null
          ? null
          : enf(
              'E_v = S_ve(T1) x W with no R - a judgement, table 8-5 p.124: the '
              'page prints the ratio and the spectrum and stops before the '
              'force. On 0.90D alone the axial was {0} kN; the vertical '
              'component makes it {1} kN.',
              const <String>[],
            ),
      args: st == null
          ? const <String>[]
          : <String>[
              st.axialGravityKN.toStringAsFixed(1),
              st.axialMinKN.toStringAsFixed(1),
            ],
    ),
  );

  // Every gate, with the state this run gave it: refused the run, asked and
  // went past, or not reached because the run stopped above it. A gate that is
  // missing from the card is a question the reader cannot see was asked.
  for (int i = 0; i < seismicGateRegister.length; i++) {
    final SeismicGateSpec spec = seismicGateRegister[i];
    final SeismicGate? fired = stopped?.key == spec.key ? stopped : null;
    final bool answered = fired == null && (stoppedAt < 0 || i < stoppedAt);
    out.add(
      SeismicRow(
        label: spec.printed,
        value: spec.clause,
        source: spec.page,
        kind: fired == null
            ? (answered ? SeismicRowKind.value : SeismicRowKind.notBuilt)
            : (spec.codeRefusal
                  ? SeismicRowKind.refused
                  : SeismicRowKind.unset),
        // The gate's own sentence where it has one in that language, and
        // otherwise the register's line, which every gate has. A gate that
        // fired with an Arabic sentence and no English one would otherwise put
        // Arabic on the English page - the defect this row was rebuilt for - and
        // a gate that fired with no sentence at all would print nothing in
        // either language.
        noteAr: fired == null
            ? null
            : (_hasArabic(fired.message)
                  ? fired.message
                  : arf(_gateLineKey(spec), <String>[
                      arf(spec.printed, const <String>[]),
                    ])),
        noteEn: fired == null
            ? null
            : (fired.messageEn != null &&
                      fired.messageEn!.isNotEmpty &&
                      !_hasArabic(fired.messageEn!)
                  ? fired.messageEn
                  : enf(_gateLineKey(spec), <String>[
                      enf(spec.printed, const <String>[]),
                    ])),
      ),
    );
  }
  return out;
}

/// Whether a sentence is written in Arabic. A gate's `message` is the Arabic
/// field and `messageEn` the English one, but a gate that only ever had one
/// sentence carries the same text in both, and the sheet has to know which
/// language that text is in before it prints it.
bool _hasArabic(String s) => s.runes.any(
  (int c) => (c >= 0x0600 && c <= 0x06FF) || (c >= 0xFE70 && c <= 0xFEFF),
);

/// The sentence a gate row prints when the gate itself carries none in the
/// page's language: a refusal and an input that was not entered are two
/// different states, and the row says which.
String _gateLineKey(SeismicGateSpec spec) =>
    spec.codeRefusal ? 'refused: {0}' : 'not entered: {0}';
