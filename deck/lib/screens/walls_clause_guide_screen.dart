import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../wall_guide.dart';

/// The wall guide as a page: every step the engine runs, with the clause it was
/// built on, the clause's printed text, and the number the engine uses.
///
/// The page computes nothing. It reads [wallGuideSteps] and draws four columns
/// per clause: the check's name, the clause and its page, the printed text, and
/// the number the engine took from it. Where the engine does not compute a
/// clause, the step's own status says so - a blank is never left to look like a
/// pass.
///
/// Provenance is drawn, not implied: a clause read on the scan says so, a clause
/// that arrived from another reading says "transcribed", and a decision the
/// engine records rather than checks says "recorded". An engineer has to know
/// which of the three he is reading before he builds on the number under it.
class WallsClauseGuideScreen extends StatelessWidget {
  const WallsClauseGuideScreen({super.key, this.steps});

  /// Given in a test; the real guide otherwise.
  final List<WallGuideStep>? steps;

  @override
  Widget build(BuildContext context) {
    final rows = steps ?? wallGuideSteps;
    // Material, so the page renders on its own as well as inside the shell's
    // Scaffold: a screen that only works in one parent cannot be photographed
    // or tested without that parent.
    return Material(
      type: MaterialType.transparency,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: rows.length,
        itemBuilder: (context, i) => _StepCard(step: rows[i]),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.step});

  final WallGuideStep step;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tokens.surfaceAlt,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  step.n,
                  style: TextStyle(
                    color: tokens.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // The title is the one line that must never be clipped: it is what
              // the engineer scans for, so it takes the space it needs and the
              // status chip is the part that wraps under it.
              Expanded(
                child: Text(
                  step.title,
                  style: TextStyle(
                    color: tokens.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _StatusChip(status: step.status),
            ],
          ),
          const SizedBox(height: 10),
          for (final clause in step.clauses) _ClauseBlock(clause: clause),
          if (step.clauses.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                tr('No clause recorded for this step'),
                style: TextStyle(color: tokens.faint, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

/// One clause, four columns. Every row that holds prose puts it in [Expanded]:
/// the printed text is a paragraph, and a paragraph in a [Row] without a bound
/// breaks the layout rather than wrapping.
class _ClauseBlock extends StatelessWidget {
  const _ClauseBlock({required this.clause});

  final WallClause clause;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A Wrap, not a Row: at 360 the reference and the chip together are
          // wider than the card, and a Row has nowhere to put the difference -
          // it overflowed by 25 px on the English page. A Wrap drops the chip
          // to its own line instead.
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                // `6-5-1 · ص.6-58`: the reference and the page, one run.
                ltrRefs(
                  clause.page.isEmpty
                      ? clause.ref
                      : '${clause.ref} · ${clause.page}',
                ),
                style: TextStyle(
                  color: tokens.blue,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _ProvenanceChip(provenance: clause.provenance),
            ],
          ),
          const SizedBox(height: 6),
          _Field(
            label: tr('Printed text'),
            value: clause.printed.isEmpty
                ? (tr('not written down yet'))
                : clause.printed,
            muted: clause.printed.isEmpty,
          ),
          const SizedBox(height: 4),
          _Field(
            label: tr('Engine number'),
            value: clause.engineValue.isEmpty
                ? (tr('not recorded on the clause'))
                : clause.engineValue,
            muted: clause.engineValue.isEmpty,
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, this.muted = false});

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            style: TextStyle(color: tokens.faint, fontSize: 12),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          // The guide's notes are Arabic sentences with the clause and the page
          // inside them: `بند 6-5-1 «عام» على p.6-58`. Set raw, the paragraph
          // reorders the reference and the engineer looks up another clause.
          // One place, every line of the guide.
          child: Text(
            ltrRefs(value),
            style: TextStyle(
              color: muted ? tokens.faint : tokens.text,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _ProvenanceChip extends StatelessWidget {
  const _ProvenanceChip({required this.provenance});

  final ClauseProvenance provenance;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final (label, color) = switch (provenance) {
      ClauseProvenance.read => (
        tr('read on the page'),
        tokens.green,
      ),
      ClauseProvenance.transcribed => (
        tr('transcribed — unconfirmed'),
        tokens.amber,
      ),
      ClauseProvenance.recorded => (
        tr('recorded judgment'),
        tokens.violet,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        ltrRefs(label),
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final WallStepStatus status;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final (label, color) = switch (status) {
      WallStepStatus.inApp => (tr('in the engine'), tokens.green),
      WallStepStatus.partial => (tr('partial'), tokens.amber),
      WallStepStatus.assumption => (tr('assumption'), tokens.violet),
      WallStepStatus.sheetOnly => (
        tr('sheet only'),
        tokens.orange,
      ),
      WallStepStatus.missing => (tr('missing'), tokens.rose),
      WallStepStatus.notRead => (
        tr('not read'),
        tokens.faint,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
