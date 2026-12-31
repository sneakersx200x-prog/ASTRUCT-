// A reason and the test that makes it true, written in one expression.
//
// The defect this exists for: a message naming a cause, printed from a branch
// that never tested that cause. It was fixed three times in three places - a
// cover row that named the bearing pressure for every refusal, a stair that
// said "not entered" for a height of zero, a columns card that said the grades
// were missing when the design had been refused for the cover - and each fix
// left the shape alone, so the next branch wrote it again.
//
// The shape was the bug, and it was the argument: `gapIf(test, message)` took a
// String, so the message was built before the test ran, and a `!` inside it
// threw for every project the test would have excluded. A message built with
// `footings.refusal!` killed the whole reading on a project with no refusal at
// all. The message is a closure now: it runs only when its test holds, so the
// branch cannot execute a cause it did not check - the shape closes the trap
// rather than a guard on one file.
library;

/// One reason, with nothing else attached: the sentence is the reason.
typedef Gap = ({String message});

/// [message] when [test] holds, and nothing when it does not.
///
/// [message] is a closure so that it is built only when the test holds: a
/// caller that dereferences a nullable in it cannot throw on the projects the
/// test excludes.
Gap? gapIf(bool test, String Function() message) =>
    test ? (message: message()) : null;

/// The sentences of the gaps that are real, in the order they were written.
///
/// The order is the author's, not the order things were noticed: a list built
/// by hand has one order, and a reader prints it whole rather than picking the
/// first entry.
List<String> gapsOf(Iterable<Gap?> gaps) => <String>[
  for (final Gap? g in gaps)
    if (g != null) g.message,
];

/// The same, joined for a row that has one line to say it in.
String joinGaps(Iterable<Gap?> gaps, {String separator = ' · '}) =>
    gapsOf(gaps).join(separator);
