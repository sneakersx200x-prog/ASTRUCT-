// Where a check row's number comes from: the print, or the app.
//
// A row that carries neither is a number nobody is answerable for. The pile
// cap's three strut-and-node rows reached the screen with a name and no
// citation at all, and the row that should have carried it had no field to put
// it in.
//
// This is a sealed type rather than a string for the reason every such type in
// this app exists: a field of type String accepts anything, and the next row
// would carry a sentence in the place a clause belongs. With a sealed type the
// code does not compile until the author picks a case and fills it.
//
// **This is the shape the app's `SourceRef` is heading for** (the parent's
// ruling): ClauseSource for a printed clause with its page, AppDecision for a
// value the print leaves to the designer, and NoCitationYet for a row this app
// has not cited - which is a debt marker, not a claim that the print is silent.
// NoCitationYet exists so the debt is countable; it is not an answer.
library;

/// Where a row's number, verdict or limit comes from.
sealed class CheckSource {
  const CheckSource();
}

/// A clause of the print, with the page it was read on.
final class ClauseSource extends CheckSource {
  const ClauseSource(this.clause, this.page);

  final String clause;
  final String page;

  @override
  String toString() => '$clause, $page';
}

/// The print leaves this to the designer or to the app, and this is why.
final class AppDecision extends CheckSource {
  const AppDecision(this.why);

  final String why;

  @override
  String toString() => 'app decision: $why';
}

/// A row this app has not cited yet.
///
/// Not "the print is silent": a claim that would have to be checked clause by
/// clause. This says only what is true - the row carries no citation - and it
/// is here to be emptied, one row at a time.
final class NoCitationYet extends CheckSource {
  const NoCitationYet(this.what);

  final String what;

  @override
  String toString() => 'no citation yet: $what';
}
