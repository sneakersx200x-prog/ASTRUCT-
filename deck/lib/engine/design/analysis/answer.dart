// Three rules, in one place, because they are the same rule three times: the
// screen must never say more than the engine knows.
//
//  1. No default value enters a calculation unmarked. An empty field is
//     `needsInput` with the name of the field, never a silent number. A beam
//     with no span is not a beam of 6.0 m.
//  2. No row says PASS for something the engine did not compute. A check whose
//     input is missing is REVIEW, and a check that could not run is REVIEW -
//     not a pass, and not a fail either: both would be claims about a
//     calculation that did not happen.
//  3. Every number carries the clause and the page it comes from. A number
//     without them cannot be traced, and an untraceable number is what the
//     whole reference suite exists to prevent.
//
// The types below make the rules mechanical rather than remembered: [Answer]
// has no constructor that produces a value without a clause and a page, and
// [CheckRow] has no way to reach PASS from an answer that was not computed.

/// What an [Answer] is, before anything is read off it.
enum AnswerState {
  /// The engine produced a number.
  computed,

  /// The field this answer depends on is empty. The screen asks for it.
  needsInput,

  /// The engine does not compute this quantity at all, and says so by name.
  notComputed,

  /// The engine computed something, but the result cannot be judged (a limit
  /// that is itself an assumption, a clause the code does not settle).
  review,
}

/// One number, or one named absence, with its provenance.
class Answer {
  Answer._(this.state, this.value, this.unit, this.clause, this.page, this.why,
      this.field);

  /// A computed number. The clause and the page are required: a number without
  /// them cannot be audited, and this constructor refuses to make one.
  factory Answer.of(
    double value, {
    required String unit,
    required String clause,
    required String page,
  }) {
    if (unit.trim().isEmpty) {
      throw ArgumentError('Answer.of: a number without a unit is not an answer');
    }
    if (clause.trim().isEmpty || page.trim().isEmpty) {
      throw ArgumentError(
          'Answer.of: $value $unit has no clause/page. A number that cannot be '
          'traced to the clause that produced it is not reported as one');
    }
    if (value.isNaN || value.isInfinite) {
      throw ArgumentError('Answer.of: $value is not a number the screen can print');
    }
    return Answer._(AnswerState.computed, value, unit, clause, page, null, null);
  }

  /// The field is empty. Nothing was assumed.
  factory Answer.needsInput({required String field, required String why}) =>
      Answer._(AnswerState.needsInput, null, null, null, null, why, field);

  /// The engine does not produce this quantity.
  factory Answer.notComputed({required String what}) =>
      Answer._(AnswerState.notComputed, null, null, null, null, what, null);

  /// Computed, and not judgeable.
  factory Answer.review({
    required String why,
    required String clause,
    required String page,
  }) =>
      Answer._(AnswerState.review, null, null, clause, page, why, null);

  final AnswerState state;

  /// The number, or null. There is no default: a caller that needs a double
  /// asks [require] and gets an exception rather than a plausible zero.
  final double? value;

  final String? unit, clause, page;

  /// Why there is no number, in words the screen can print.
  final String? why;

  /// The field that has to be filled, when [state] is [AnswerState.needsInput].
  final String? field;

  bool get isComputed => state == AnswerState.computed;

  /// The number, or a thrown [StateError] naming what is missing. A silent zero
  /// here is the defect these three rules exist to stop.
  double get require {
    final double? v = value;
    if (v == null) {
      throw StateError('no computed value: ${why ?? state.name}');
    }
    return v;
  }

  /// What the screen prints in place of the number.
  String get absence {
    if (isComputed) return '';
    return switch (state) {
      AnswerState.needsInput => 'needs input: $field',
      AnswerState.notComputed => 'not computed: $why',
      AnswerState.review => 'review: $why',
      AnswerState.computed => '',
    };
  }
}

/// The three verdicts a row can carry, and nothing else.
enum Verdict { pass, fail, review }

/// One row of a check table: a label, a verdict, and the number it was judged on.
class CheckRow {
  CheckRow._(this.label, this.verdict, this.answer, this.note);

  /// A judged row. The verdict is only PASS or FAIL when the answer was
  /// computed; otherwise it is REVIEW and the row says why. This is the rule
  /// that a row on a missing input cannot pass.
  factory CheckRow.of(
    Answer answer, {
    required String label,
    required bool Function(double value) holds,
  }) {
    if (!answer.isComputed) {
      return CheckRow._(label, Verdict.review, answer,
          'the check has no computed number: ${answer.why ?? answer.state.name}');
    }
    return CheckRow._(label, holds(answer.require) ? Verdict.pass : Verdict.fail,
        answer, '');
  }

  /// A row that is a statement about the model rather than a judgement, such as
  /// "not computed: the slab type has no design engine". Always REVIEW.
  factory CheckRow.stated(Answer answer, {required String label}) =>
      CheckRow._(label, Verdict.review, answer, answer.why ?? '');

  final String label;
  final Verdict verdict;
  final Answer answer;
  final String note;

  /// Whether this row may be counted as a pass. One place, so a screen cannot
  /// decide for itself that a review is a pass.
  bool get countsAsPass => verdict == Verdict.pass;

  /// The clause and page the row is judged on, or the absence of them.
  String get provenance {
    final String? c = answer.clause, p = answer.page;
    if (c == null || p == null) return '—';
    return '$c, p.$p';
  }
}
