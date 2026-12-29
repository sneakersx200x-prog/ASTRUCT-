// Eng Stailo: the app explaining its own numbers, offline.
//
// Every number in this app already stands on four things - the row's own name,
// the clause and the printed page, the arithmetic that compared the value with
// its limit, and the verdict. None of that is written here: this file reads
// [Check] and [SourceRef] and puts them in the order a reader asks them in.
//
// The rule the whole file is built on: a sentence here is a dictionary key with
// the app's own numbers in its slots, or it is not said. There is no paragraph
// of explanation to go stale, and no suggestion that was not measured by
// running the design again.
import '../engine/design/model/building_model.dart';
import '../engine/input/project/project.dart';
import '../engine/results/check.dart';
import '../engine/results/check_text.dart';
import '../engine/results/checks_for_model.dart';
import '../engine/results/project_reading.dart';
import '../l10n/l10n.dart';
import '../theme/field_text.dart';
import 'stailo_strings.dart';

/// The assistant's name, in one place.
///
/// It is a proper noun: the same string in Arabic and in English, and it is
/// never translated. Every screen, every card and every test reads this
/// constant, so the name cannot come out in two spellings - the app's own name
/// was printed two ways once, and this is the rule that came out of it.
const String kStailoName = 'Eng Stailo';

/// The four answers Stailo gives. Anything else is the clarifying question.
enum StailoAnswer { why, missing, whatIf, noData, clarify }

/// One line of the "why this number" sheet.
///
/// A label and a value, both already in the reader's language, and a value that
/// is the app's own number or the app's own word. Nothing here is prose.
class WhyLine {
  const WhyLine(this.label, this.value, {this.isNumber = false});

  final String label;
  final String value;

  /// True when the value is a number the arithmetic used, so the screen sets it
  /// left to right and in tabular figures.
  final bool isNumber;
}

/// The sheet behind one check row: what it is, where it comes from, and what
/// the verdict was computed from.
class WhyNumberSheet {
  const WhyNumberSheet({
    required this.element,
    required this.check,
    required this.lines,
    required this.substitution,
  });

  /// Builds the sheet from the row the reader tapped. No argument is a
  /// sentence: the element's name comes from the engine, the clause and the
  /// page from the row's own [SourceRef], and the numbers from the [Check].
  factory WhyNumberSheet.of(ElementCheck row) {
    final Check check = row.check;
    final CheckText text = CheckText.of(check);
    final List<WhyLine> lines = <WhyLine>[
      WhyLine(sTr('the check'), text.name),
      WhyLine(
        sTr('the clause'),
        check.source.edition.isEmpty
            ? check.source.referenceText
            : '${check.source.edition} ${check.source.referenceText}',
      ),
      WhyLine(
        sTr('the page'),
        check.source.page.isEmpty
            ? sTr('the clause prints no page in this copy')
            : sTrf('printed p.{0}', <String>[check.source.page]),
      ),
      WhyLine(sTr('the verdict'), text.verdict),
      WhyLine(sTr('the evidence'), check.evidence.label()),
      // A row that computed nothing says what it is waiting for, and the sheet
      // never leaves that blank. The engine's own fill-in line is the first
      // answer; the row's own note is the second, because a row that explains
      // itself in its note is not a dead end either; and when the engine named
      // neither, the sheet says so in its own words rather than printing
      // nothing under a verdict that reads like a wall.
      if (check.verdict == CheckVerdict.notComputed)
        WhyLine(sTr('what it waits on'), waitsOnOf(check)),
      if (text.note.isNotEmpty && text.note != waitsOnOf(check))
        WhyLine(sTr('the note'), text.note),
      if (check.verdict != CheckVerdict.notComputed && text.fillIn.isNotEmpty)
        WhyLine(sTr('what it waits on'), text.fillIn),
    ];
    return WhyNumberSheet(
      element: row.elementLabel(trf),
      check: check,
      lines: lines,
      substitution: _substitution(check, text),
    );
  }

  /// The element the row belongs to, in the reader's language.
  final String element;

  final Check check;

  /// The sheet's lines, in the reader's order.
  final List<WhyLine> lines;

  /// The arithmetic, with this project's own numbers in it.
  ///
  /// The three shapes are the three states a row can be in, and each one is
  /// read off the row: a comparison the engine made (value, limit, and the
  /// ratio [Check.ratio] already computes), a comparison stated in words, and a
  /// row that computed nothing. None of the three is written by a screen.
  final String substitution;

  /// The number the verdict was computed from, as the sheet prints it. Empty
  /// when the row holds no number, which is not a zero.
  String get valueCell => check.valueText.isNotEmpty
      ? check.valueText
      : (check.value == null ? '' : _num(check.value!, check.valueUnitText));

  /// The limit the value was held to, as the sheet prints it.
  String get limitCell => check.limitText.isNotEmpty
      ? check.limitText
      : (check.limit == null ? '' : _num(check.limit!, check.limitUnitText));

  /// The ratio, to two places: the one number that says how far inside or over
  /// the allowance the row is.
  String get ratioCell {
    final double? r = check.ratio;
    if (r == null) return '';
    if (r.isInfinite) return '\u221e';
    return r.toStringAsFixed(2);
  }

  static String _num(double v, String unit) =>
      unit.isEmpty ? fieldText(v) : '${fieldText(v)} $unit';

  static String _substitution(Check check, CheckText text) {
    if (check.qualitative) {
      // The two cells hold words - a band with a floor and a ceiling, or a
      // condition on a stated input. There is no arithmetic to show, and a
      // ratio here would be an invention.
      return sTrf('this row compares {0} with {1}', <String>[
        text.value,
        text.limit,
      ]);
    }
    final double? v = check.value;
    final double? l = check.limit;
    if (v == null) {
      // Nothing was computed, so there is no number to put in a substitution:
      // printing a zero there would be the app inventing the value it is
      // explaining. The row's own cell says which state it is in.
      return sTr('no value was computed, so the row holds no ratio');
    }
    if (l == null) {
      // A number with no limit to hold it to: a value the clause does not
      // compare, such as a stated length. It is printed, and no ratio is.
      return sTrf('value {0} against a limit of {1}', <String>[
        _num(v, check.valueUnitText),
        text.limit,
      ]);
    }
    final String ratio = check.ratio == null
        ? sTr('no value was computed, so the row holds no ratio')
        : (check.ratio!.isInfinite ? '\u221e' : check.ratio!.toStringAsFixed(2));
    return sTrf(
      'value {0} against a limit of {1}, which is {2} of the allowance',
      <String>[_num(v, check.valueUnitText), _num(l, check.limitUnitText), ratio],
    );
  }
}

/// What a row that computed nothing is waiting for, in the reader's language.
///
/// Three answers, in the engine's own order of authority: the field the engine
/// named ([Check.fillInEn]), the sentence it wrote about why nothing was
/// computed ([Check.noteEn]), and - when it named neither - this app saying so.
/// A row that says "not computed" and then nothing is the dead end the user
/// asked to remove.
String waitsOnOf(Check check) {
  if (check.hasFillIn) return check.fillIn();
  final String note = check.note();
  if (note.isNotEmpty) return note;
  return sTr('the engine computed nothing here and named no input');
}

/// One thing the design is waiting for.
///
/// [name] is the field, [where] the screen it is entered on, and [opens] how
/// many checks it is holding up - counted from the rows that are not computed
/// and name it, never estimated.
class MissingItem {
  const MissingItem({
    required this.name,
    required this.where,
    required this.opens,
    this.holdsTheDesign = false,
    this.named = true,
  });

  final String name;
  final String where;
  final int opens;

  /// True for a gap that stops the whole design rather than one row: no model
  /// exists, so nothing is designed and no check is listed.
  final bool holdsTheDesign;

  /// False when the row could not be computed and the engine named no field
  /// for it. The item is still listed - a row nobody can act on is still a row
  /// the reader has to know about - but it is not offered as a field to enter.
  final bool named;
}

/// The "what is missing" list, from the two places the app already keeps it.
///
/// The model's own gaps are [AppState.modelGaps] - the same list the "what is
/// required" card and the empty verification page print - and the row-level
/// ones are the not-computed checks' own fill-in lines. A third list here would
/// be a second answer to one question.
List<MissingItem> missingFrom({
  required List<String> modelGaps,
  required List<ElementCheck> rows,
  required String Function(String) fieldName,
  required String Function(String) screenOf,
}) {
  final List<MissingItem> out = <MissingItem>[];
  for (final String key in modelGaps) {
    out.add(MissingItem(
      name: fieldName(key),
      where: screenOf(key),
      opens: 0,
      holdsTheDesign: true,
    ));
  }
  // The rows that could not be computed, grouped by the line that says what
  // each is waiting for. A row with no fill-in line is not a missing input: it
  // is a row whose engine produced nothing to ask for, and it is counted in
  // the verification page, not offered here as a field to enter.
  final Map<String, List<ElementCheck>> waiting = <String, List<ElementCheck>>{};
  final Map<String, bool> isNamed = <String, bool>{};
  for (final ElementCheck row in rows) {
    if (row.check.verdict != CheckVerdict.notComputed) continue;
    // A row the engine named a field for is grouped by that field; a row it
    // did not is grouped by the check's own name and kept, because dropping it
    // would let this list say "nothing is missing" over a design that is
    // standing still.
    final bool named = row.check.hasFillIn;
    final String key = named
        ? row.check.fillIn()
        : '${row.check.name()} · ${row.elementLabel(trf)}';
    waiting.putIfAbsent(key, () => <ElementCheck>[]).add(row);
    isNamed[key] = named;
  }
  for (final MapEntry<String, List<ElementCheck>> e in waiting.entries) {
    out.add(MissingItem(
      name: e.key,
      where: e.value.first.elementLabel(trf),
      opens: e.value.length,
      named: isNamed[e.key] ?? true,
    ));
  }
  return out;
}

/// What the probe measured for one value it tried.
class WhatIfTrial {
  const WhatIfTrial({
    required this.label,
    required this.from,
    required this.to,
    required this.unit,
    required this.ratioBefore,
    required this.ratioAfter,
  });

  /// The field that was changed, in the reader's language.
  final String label;
  final double from, to;
  final String unit;

  /// The row's ratio before and after. Null when the row held no ratio in one
  /// of the two runs, which is not a zero: a row that computes nothing has no
  /// ratio to move.
  final double? ratioBefore, ratioAfter;

  /// True when the trial moved the row at all.
  bool get moved =>
      ratioBefore != null &&
      ratioAfter != null &&
      (ratioAfter! - ratioBefore!).abs() > 1e-9;

  /// True when the row is inside its limit after the trial.
  bool get passes => ratioAfter != null && ratioAfter! <= 1 + 1e-9;
}

/// The answer to "what makes it pass", measured.
class WhatIfAnswer {
  const WhatIfAnswer({required this.trials, required this.best});

  /// Every value the probe tried, in the order it tried them.
  final List<WhatIfTrial> trials;

  /// The trial that moved the row furthest towards its limit, or null when
  /// none of them moved it.
  final WhatIfTrial? best;

  /// True when the probe could measure nothing: the honest answer is that it
  /// cannot compute, and no suggestion is offered.
  bool get nothing => best == null;
}

/// The values the probe is allowed to vary, declared here and nowhere else.
///
/// Each one is geometry the model holds and the engines read, and each step is
/// this file's own declared choice - a size an engineer would buy, not a
/// number read off a page. The probe changes one of them at a time and runs the
/// whole reading again: a suggestion with no run behind it is the one thing
/// this assistant must not produce.
const double kSlabStepMm = 10;
const double kColumnStepMm = 50;

/// One knob: what it changes, and the two numbers it is tried at.
class StailoKnob {
  const StailoKnob({
    required this.label,
    required this.from,
    required this.to,
    required this.unit,
    required this.model,
  });

  final String label;
  final double from, to;
  final String unit;

  /// The model with this one value changed, everything else as it was.
  final BuildingModel Function(BuildingModel) model;
}

/// The knobs this project can be probed on, read from its own model.
///
/// Only the two the model can copy today: the slab's thickness, and the column
/// section. A third would need a copy of the model that carries it, and a knob
/// that silently does nothing is worse than no knob - it would report "no
/// change" as if the design had been asked.
List<StailoKnob> stailoKnobs(BuildingModel model) {
  final List<StailoKnob> out = <StailoKnob>[];
  final double t = model.slabThicknessM * 1000;
  out.add(StailoKnob(
    label: sTr('the slab thickness'),
    from: t,
    to: t + kSlabStepMm,
    unit: 'mm',
    model: (BuildingModel m) =>
        m.copyWith(slabThicknessM: (t + kSlabStepMm) / 1000),
  ));
  final Map<String, (double, double)> sections = model.columnSectionsMm;
  if (sections.isNotEmpty) {
    final double widest = sections.values
        .map(((double, double) s) => s.$1 > s.$2 ? s.$1 : s.$2)
        .reduce((double a, double b) => a > b ? a : b);
    final Map<String, (double, double)> grown = <String, (double, double)>{
      for (final MapEntry<String, (double, double)> e in sections.entries)
        e.key: (e.value.$1 + kColumnStepMm, e.value.$2 + kColumnStepMm),
    };
    out.add(StailoKnob(
      label: sTr('the column side'),
      from: widest,
      to: widest + kColumnStepMm,
      unit: 'mm',
      model: (BuildingModel m) => m.copyWith(columnSectionsMm: grown),
    ));
  }
  return out;
}

/// Runs the design again with one value changed and reads the same row back.
///
/// The row is matched on its element and its own [Check.id] - the key the spec
/// and the verification page name it by - and on its name when the engine gave
/// it no id. A row that cannot be found in the second run was not computed
/// there, which is a result too: the change took the row out of the design.
WhatIfAnswer whatIfPasses({
  required Project project,
  required BuildingModel model,
  required ElementCheck target,
  List<StailoKnob>? knobs,
}) {
  final List<StailoKnob> tried = knobs ?? stailoKnobs(model);
  final double? before = target.check.ratio;
  final List<WhatIfTrial> trials = <WhatIfTrial>[];
  for (final StailoKnob knob in tried) {
    final BuildingModel changed = knob.model(model);
    final ProjectReading reading = ProjectReading.read(
      project: project,
      model: changed,
    );
    final List<ElementCheck> rows = checksForModel(reading);
    ElementCheck? found;
    for (final ElementCheck row in rows) {
      if (row.elementId != target.elementId) continue;
      final bool sameId =
          target.check.id.isNotEmpty && row.check.id == target.check.id;
      final bool sameName = row.check.nameKey == target.check.nameKey;
      if (sameId || (target.check.id.isEmpty && sameName)) {
        found = row;
        break;
      }
    }
    trials.add(WhatIfTrial(
      label: knob.label,
      from: knob.from,
      to: knob.to,
      unit: knob.unit,
      ratioBefore: before,
      ratioAfter: found?.check.ratio,
    ));
  }
  WhatIfTrial? best;
  for (final WhatIfTrial trial in trials) {
    if (!trial.moved) continue;
    if (best == null) {
      best = trial;
      continue;
    }
    // The best trial is the one that leaves the row furthest inside its limit:
    // the smallest ratio, whichever direction the row is held in - [Check.ratio]
    // already reads both directions as "at or under 1 is met".
    if (trial.ratioAfter! < best.ratioAfter!) best = trial;
  }
  return WhatIfAnswer(trials: trials, best: best);
}
