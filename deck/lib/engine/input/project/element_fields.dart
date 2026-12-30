// The inputs an element adds for a check that cannot run without them.
//
// A check that waits on a value nobody can type is a check that never runs, and
// it says so in the row for ever: three rows in the verification tab were stuck
// that way - the cap's two service rows and the beam's bearing - because the
// screen held no field for the number they compare against. This is that field:
// a module and a key in the project, the unit it is typed in, the range the app
// will accept, and a name in both languages.
//
// The range is this app's own guard, not a clause: no clause in ECP 203-2025
// states a service load or a bearing width, and the numbers below say what the
// app will take rather than what the code requires. They are stated here, once,
// so a screen, a test and a message cannot disagree about them.
import '../../results/check.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/state/storage_keys.dart';
import 'project.dart';

class ElementField {
  const ElementField({
    required this.storage,
    required this.labelEn,
    required this.unit,
    required this.min,
    required this.max,
  });

  /// The key this field reads and writes.
  ///
  /// A [StorageKey], not two strings: a field that names a key the registry
  /// does not carry is a field whose reader gets null and whose check never
  /// runs, and that is the shape this class exists to stop repeating.
  final StorageKey storage;

  /// The project module the value is stored under, and the key inside it.
  String get module => storage.module;
  String get key => storage.storedAs;

  /// The English name, which is also the dictionary key: the Arabic lives in
  /// `l10n.dart` with every other visible string, and never in an engine.
  final String labelEn;

  final String unit;

  /// The smallest and largest value the app accepts, in [unit].
  final double min, max;

  /// The name in the page's language.
  String get label => tr(labelEn);

  /// The value the project holds, or null when it holds none.
  ///
  /// A stored zero, a negative or something that is not a number reads as "not
  /// entered" rather than as a value: a bearing width of zero is not a bearing
  /// width, and passing it to an engine that compares it would be a number
  /// nobody typed standing in for one.
  double? read(Project? project) {
    final double? v = _parse(project?.value<Object>(module, key));
    if (v == null || !v.isFinite || v <= 0) return null;
    return v;
  }

  /// The value as the project holds it, before the range is judged. Null when
  /// nothing is stored.
  Object? stored(Project? project) => project?.value<Object>(module, key);

  /// What is wrong with [raw], or null when it can be used.
  FieldIssue? validate(Object? raw) {
    if (raw == null) return FieldIssue(this, FieldProblem.missing);
    if (raw is String && raw.trim().isEmpty) {
      return FieldIssue(this, FieldProblem.missing);
    }
    final double? v = _parse(raw);
    if (v == null || !v.isFinite) {
      return FieldIssue(this, FieldProblem.notANumber, raw);
    }
    if (v <= 0 || v < min) {
      return FieldIssue(this, FieldProblem.belowRange, v);
    }
    if (v > max) return FieldIssue(this, FieldProblem.aboveRange, v);
    return null;
  }

  /// Stores a value the screen has already validated.
  void store(Project project, num value) =>
      project.setValue(module, key, value);

  static double? _parse(Object? raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse('$raw'.trim().replaceAll(',', '.'));
  }
}

/// How a row's input was obtained.
///
/// The rule for every element, not only the two below: a value the engineer
/// entered is a reading and the row may pass or fail on it; a value the app
/// stood in for is an assumption, and an assumption may stand in for a reading
/// but may never pass as one; a value nobody has is not a verdict on the element
/// at all. An assumption that passes as if it were a reading is the defect, and
/// so is a check that could run and does not.
enum FieldStanding {
  /// Typed by the engineer, or read off the project.
  entered,

  /// Not entered, and something else stands in for it.
  assumed,

  /// Not entered, and nothing stands in for it.
  missing,
}

/// The state a row may read when its input was obtained in [standing].
///
/// A failure is never softened: an assumed width that comes out over the limit
/// is still a FAIL, because the assumption is the app's guess about the input
/// and not about the result.
CheckVerdict verdictUnder(CheckVerdict compared, FieldStanding standing) =>
    switch (standing) {
      FieldStanding.entered => compared,
      FieldStanding.assumed =>
        compared == CheckVerdict.fail ? CheckVerdict.fail : CheckVerdict.review,
      FieldStanding.missing => CheckVerdict.notComputed,
    };

/// A number as a reader writes it: no trailing zeros on a whole number, so a
/// range reads 1 to 500000 and not 1.0 to 500000.0.
String _plain(Object? v) {
  if (v is num && v == v.roundToDouble()) return v.toInt().toString();
  return '$v';
}

enum FieldProblem { missing, notANumber, belowRange, aboveRange }

/// One reason a field cannot be used, in the page's language.
class FieldIssue {
  const FieldIssue(this.field, this.problem, [this.value]);

  final ElementField field;
  final FieldProblem problem;

  /// What was there, when it was not nothing.
  final Object? value;

  String get message => switch (problem) {
    FieldProblem.missing => trf(
      'No {0}: the check that needs it is not computed.',
      <String>[field.label],
    ),
    FieldProblem.notANumber => trf('{0} is not a number.', <String>[
      field.label,
    ]),
    FieldProblem.belowRange || FieldProblem.aboveRange => trf(
      'The value {0} of {1} is outside the range {2} to {3} {4}.',
      <String>[
        _plain(value),
        field.label,
        _plain(field.min),
        _plain(field.max),
        field.unit,
      ],
    ),
  };
}

/// The project module the pile cap's own screen stores its numbers under.
///
/// One literal, because the screen writes it and the engine reads it: the
/// service load used to be written under one key and read under another, and
/// the cap arrived at the sheet on the constructor's defaults.
const String kPileCapModule = 'pileCap';

/// The service axial load on a pile cap, kN.
///
/// The allowable pile capacity is a service value and uplift is a service
/// phenomenon, so both of the cap's service rows need this number and neither
/// can be worked out from the ultimate load: dividing it by a factor is a guess
/// dressed as a number, and two engines in this app divide it by two different
/// factors. Null until the engineer enters it.
const ElementField kCapServiceLoadKN = ElementField(
  // The key the screen writes, not one of our own: it was 'serviceLoadKN',
  // which nothing ever stored, so the reader was reading an empty box.
  storage: StorageKey.pileCapPs,
  labelEn: 'Service axial load on the cap',
  unit: 'kN',
  // The app's guard: a cap carries at least one pile's load and no cap this app
  // designs carries more than 500 MN.
  min: 1,
  max: 500000,
);

/// The width the beam bears on at its support, mm.
///
/// cl 4-2-4-1 compares the reaction against the concrete under the bearing, so
/// the check needs the length the beam actually bears on. It used to be taken
/// from the column in the model, and the column's width is not that length: a
/// 300 x 600 column carrying a beam on its 300 face bears on 300, and a beam
/// landing on a wall bears on something else again. The engine says so itself,
/// so the value is typed and the check waits for it.
const ElementField kBeamSupportWidthMm = ElementField(
  storage: StorageKey.beamSupportWidthMm,
  labelEn: 'Bearing width of the support',
  unit: 'mm',
  // The app's guard: 50 mm is under any bearing a beam of this app sits on, and
  // above 5000 mm the support is a wall, which this check does not cover.
  min: 50,
  max: 5000,
);
