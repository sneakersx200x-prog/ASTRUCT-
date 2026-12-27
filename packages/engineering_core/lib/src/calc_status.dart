/// Legacy. The verdict the app uses is `CheckVerdict`, in the engine layer at
/// `deck/lib/engine/results/check.dart`.
///
/// This enum claimed to be the one the application must use everywhere, and a
/// comment is not a user: nothing reads it. The seven-state verdict is the one
/// that carries the distinction the work turns on - a clause the code is silent
/// about, and a clause the engine does not apply, are not shades of "review",
/// they are the difference between a number he can build from and one he
/// cannot. A five-state enum forces both into one bucket and the screen can then
/// no longer tell him which one he has.
///
/// Kept because a producer that already returns it maps at the boundary: the
/// mapping into `CheckVerdict` is lossy in one direction only, which is the safe
/// direction. Do not extend this enum and do not add a reader.
enum CalcStatus {
  pass('PASS'),
  fail('FAIL'),
  review('REVIEW'),
  invalidInput('INVALID INPUT'),
  notVerified('NOT VERIFIED');

  const CalcStatus(this.label);
  final String label;

  bool get isAcceptable => this == CalcStatus.pass;
  bool get blocksDesign => this == CalcStatus.fail || this == CalcStatus.review;
}
