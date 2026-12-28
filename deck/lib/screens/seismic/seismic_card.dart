import 'package:flutter/material.dart';

import '../../engine/design/seismic/seismic_engine.dart';
import '../../engine/design/seismic/seismic_gates.dart';
import '../../l10n/l10n.dart';
import '../../widgets/section_card.dart';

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
    this.note,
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

  /// The sentence under the row, when there is one.
  final String? note;

  /// The numbers [note]'s template fills.
  final List<String> args;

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
      note: 'R is the grade\'s own value only when every item here is applied.',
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
  out.add(
    SeismicRow(
      label: 'The stability coefficient θ',
      value: _num(v?.thetaMax, '', decimals: 3),
      source: '8-8-2-2 · p.150',
      kind: v == null ? SeismicRowKind.notComputed : SeismicRowKind.value,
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
        note: fired?.message,
      ),
    );
  }
  return out;
}

/// The card: the answer, the chain, and the gates, at a glance.
class SeismicCard extends StatelessWidget {
  const SeismicCard({super.key, required this.report});

  final SeismicReport report;

  @override
  Widget build(BuildContext context) {
    final List<SeismicRow> rows = seismicRows(report);
    final int open = rows
        .where((SeismicRow r) => r.kind == SeismicRowKind.unset)
        .length;
    return SectionCard(
      title: tr('SEISMIC'),
      subtitle: tr('Every number below names its clause and its page'),
      trailing: open == 0 ? null : Text('$open'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final SeismicRow r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(rtlSentence(tr(r.label)))),
                  const SizedBox(width: 8),
                  Text(
                    r.value,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: r.kind == SeismicRowKind.refused
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    r.source,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
