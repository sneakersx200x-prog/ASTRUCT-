// What an engine answers when it can either design something or refuse.
//
// The engines here were written to return a bare list, an empty list, or a null
// when they could not answer, and every one of those is an absence: a list
// cannot say why it is empty, and a screen that gets one prints nothing at all.
// The slab schedule is what that costs - a refused panel came back with three
// bars instead of four, and the schedule indexed four and threw.
//
// So an engine that can refuse answers with this: either the design, or the
// refusal. `sealed` is the load-bearing word. A consumer that switches over it
// does not compile until it has handled the refusal, and no family can hand the
// screen a case it forgot.
//
// A refusal carries a code and its numbers, never a finished sentence. A
// sentence written in the engine is a sentence in one language, and this app is
// Arabic on screen and English in the dictionary keyed by the English text: an
// engine that hands over Arabic cannot be read by the English UI, and one that
// hands over English prints English in an Arabic card. The screen turns
// [Refused.code] and [Refused.numbers] into words.
import 'dart:collection';

/// What an engine answers.
sealed class Outcome<T> {
  const Outcome();
}

/// The design, complete.
class Settled<T> extends Outcome<T> {
  const Settled(this.value);

  final T value;
}

/// Why there is no design, and the numbers that say how far off it is.
///
/// [code] is what the screen switches on to choose its sentence, [numbers] are
/// the values that sentence carries - a refusal with no numbers is an absence
/// with a type, so the map is required - and [rows] is what the engine did
/// manage to produce, for the cases where a row still has to stand in the table
/// (a slab panel that could not be reinforced, a column group that did not
/// settle). It is empty rather than null when there is nothing to show.
class Refused<T> extends Outcome<T> {
  const Refused({
    required this.code,
    required this.numbers,
    this.rows = const [],
    this.detail,
  });

  final RefusalCode code;
  final Map<String, double> numbers;
  final List<T> rows;

  /// For logs and for a developer reading a crash report. Nothing user-facing
  /// reads this: a screen formats [code] and [numbers].
  final String? detail;
}

/// The reasons an engine refuses, as codes rather than sentences.
///
/// One per kind of refusal the engines actually make. A family that needs a
/// reason this list does not have adds it here rather than writing a sentence:
/// the screen's switch is exhaustive over this enum, so a new code is a compile
/// error on every screen that has not learned to print it, which is the point.
enum RefusalCode {
  /// The project has not entered what the design needs. The numbers name how
  /// many inputs are missing, and [RefusalKeys.requested] how many were asked
  /// for.
  missingInputs,

  /// The section cannot carry what is asked of it at the spacing the clause
  /// allows: [RefusalKeys.required], [RefusalKeys.provided] and
  /// [RefusalKeys.shortfall].
  notEnoughCapacity,

  /// An iterative design stopped before it settled: [RefusalKeys.passes] is how
  /// many passes it took, [RefusalKeys.limit] the cap it hit.
  didNotSettle,

  /// A value the design cannot work outside of, with [RefusalKeys.actual] and
  /// [RefusalKeys.limit].
  outsideRange,

  /// The member has nothing to be designed from: no column in the model, no
  /// analysis result, no row.
  noSource,

  /// The design was refused for a reason the family states in [Refused.detail],
  /// with no code of its own yet. A family that uses this repeatedly has found a
  /// code it should add.
  other,
}

/// The sentence each refusal code is said with, as the English key the
/// dictionary carries.
///
/// The engine does not write the sentence the user reads: it names the code, and
/// the screen formats this key with [Refused.numbers] through `trf`. The key is
/// here rather than at the call sites so a code cannot be said two ways, and the
/// test holds every code to a key and every key to a translation.
const Map<RefusalCode, String> kRefusalSentences = {
  RefusalCode.missingInputs:
      'The project has not entered what this design needs: {0}',
  RefusalCode.notEnoughCapacity:
      'Not enough capacity at the spacing the clause allows: needed {0}, the spacing gives {1}, short {2}',
  RefusalCode.didNotSettle:
      'The sizing loop did not settle in {0} passes of {1}: the section was still growing, so the load on it is short by its own last increment',
  RefusalCode.outsideRange:
      'The value {0} is outside the range this design works in, up to {1}',
  RefusalCode.noSource: 'There is nothing to design this member from: {0}',
  RefusalCode.other: 'The design is refused: {0}',
};

/// The keys a refusal's numbers are carried under.
///
/// Constants, not literals at the call site: a map key typed by hand fails at
/// runtime on a typo, and a typo here is a refusal that prints no numbers - the
/// exact defect this type exists to prevent. A family that needs a number these
/// do not name adds it here, so every screen reads one list.
abstract final class RefusalKeys {
  /// What the member needs, in the unit its family designs in.
  static const String required = 'required';

  /// The most the section, the spacing or the schedule can give.
  static const String provided = 'provided';

  /// required - provided.
  static const String shortfall = 'shortfall';

  /// How many members were asked for, when the refusal is about the set.
  static const String requested = 'requested';

  /// How many of them were designed.
  static const String designed = 'designed';

  /// The passes an iterative design took.
  static const String passes = 'passes';

  /// The cap it hit.
  static const String limit = 'limit';

  /// The value the design was given.
  static const String actual = 'actual';

  /// Every key this file declares, for a test that holds the list still.
  static const List<String> all = [
    required,
    provided,
    shortfall,
    requested,
    designed,
    passes,
    limit,
    actual,
  ];
}

/// The keys of [Refused.numbers], as a read-only view.
///
/// A refusal's numbers are written once and read many times; a family that keeps
/// a mutable map can have it changed under the screen that is printing it.
Map<String, double> refusalNumbers(Map<String, double> numbers) =>
    UnmodifiableMapView(numbers);
