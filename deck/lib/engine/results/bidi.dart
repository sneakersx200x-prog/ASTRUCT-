/// A clause number is a run of digits joined by hyphens, and the bidi algorithm
/// reads every hyphen in it as a place where the run may turn around: `7-3-2-3-8`
/// printed as `8-3-2-3-7`, a number pointing at a different clause than the one
/// the check used. Isolating the run as one left-to-right unit keeps its digits
/// in the order they were written. This is not decoration: a wrong clause number
/// is worse than no number.
String isolateClauseNumbers(String text) => text.replaceAllMapped(
  _clauseRun,
  (Match m) => '\u2066${m[0]}\u2069',
);

final RegExp _clauseRun = RegExp(r'\d+(?:-\d+)+');
