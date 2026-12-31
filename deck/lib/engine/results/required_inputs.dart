// What the building is waiting for, and what entering it opens.
//
// The board says what was computed. It never said what to type next, and the
// rows that say "not computed" name the missing thing in a sentence a reader
// cannot act on: "not computed: the horizontal load is not stated" tells him
// what is wrong and not where it lives. So a project opens, thirty rows say
// nothing was computed, and the one thing he could do about it is nowhere on
// the screen.
//
// This is the other half: one row per input the model is waiting for, the count
// of checks it opens, and the one screen that holds its field. Both numbers
// come from the rows themselves - [Check.needsInput] is set where the row is
// made - so a card here and a row there cannot disagree, and an input nobody
// waits for does not appear.
import '../../l10n/l10n.dart';
import 'check_text.dart';
import 'checks_for_model.dart';

/// Where one input is entered, and what it is called in the engineer's words.
///
/// One place, one field. A value the app reads from two screens is a value that
/// will be typed in one of them and stay missing in the other, and the card
/// would send the reader to a screen where the row still says "not computed".
class InputPlace {
  const InputPlace({
    required this.labelKey,
    required this.navId,
    required this.fieldKey,
  });

  /// The name in the engineer's language, as a dictionary key. `غطا الحوائط`,
  /// not `coverMm`: the card is read by the person who types the number.
  final String labelKey;

  /// The screen that holds the field, as the nav id `screenFor` answers for.
  final String navId;

  /// The field on that screen, so the card opens it ready to type.
  final String fieldKey;

  String get label => tr(labelKey);
}

/// Every input the model can name, and the one place each is entered.
const Map<String, InputPlace> kInputPlaces = <String, InputPlace>{
  // The names are the ones `gapName` already prints on the verification page:
  // one vocabulary for a missing number, so the card and the page cannot call
  // the same gap two things.
  'model.xSpans': InputPlace(
      labelKey: 'the spans in X', navId: 'plan', fieldKey: 'xSpans'),
  'model.ySpans': InputPlace(
      labelKey: 'the spans in Y', navId: 'plan', fieldKey: 'ySpans'),
  'model.floors': InputPlace(
      labelKey: 'the number of storeys',
      navId: 'project',
      fieldKey: 'floors'),
  'model.storeyHeights': InputPlace(
      labelKey: 'the storey heights', navId: 'inputs', fieldKey: 'storeyHeights'),
  'model.slabThicknessM': InputPlace(
      labelKey: 'the slab thickness',
      navId: 'project',
      fieldKey: 'slabThicknessM'),
  'model.columnSideM': InputPlace(
      labelKey: 'the column side', navId: 'column', fieldKey: 'columnSideM'),
  'model.beamWidthM': InputPlace(
      labelKey: 'the beam width', navId: 'beams', fieldKey: 'beamWidthM'),
  'seismic.horizontalLoad': InputPlace(
      labelKey: 'the horizontal load the analysis gives',
      navId: 'seismic',
      fieldKey: 'horizontalKN'),
  'seismic.axialLoad': InputPlace(
      labelKey: 'the axial load the analysis gives',
      navId: 'seismic',
      fieldKey: 'axialKN'),
  'seismic.overturningMoment': InputPlace(
      labelKey: 'the overturning moment the analysis gives',
      navId: 'seismic',
      fieldKey: 'overturningMomentKNm'),
  'seismic.friction': InputPlace(
      labelKey: 'the friction coefficient under the footing',
      navId: 'footings',
      fieldKey: 'friction'),
  'seismic.factors': InputPlace(
      labelKey: 'the sliding and overturning factors the code asks for',
      navId: 'seismic',
      fieldKey: 'requiredFactors'),
  'footing.dimension': InputPlace(
      labelKey: 'the footing dimension in the direction checked',
      navId: 'footings',
      fieldKey: 'dimensionM'),
  'footing.selfWeight': InputPlace(
      labelKey: 'the footing and the soil on it',
      navId: 'footings',
      fieldKey: 'selfWeight'),
  'beam.supportWidth': InputPlace(
      labelKey: 'the bearing width of the support',
      navId: 'beams',
      fieldKey: 'supportWidthMm'),
  'pileCap.serviceLoad': InputPlace(
      labelKey: 'the service axial load on the cap',
      navId: 'pile_cap',
      fieldKey: 'ps'),
  // cl 4-3-1-2's limb: one answer, and every beam line waits on it. The field
  // is the dropdown the slab page prints, keyed by the id its own test uses.
  'slab.deflectionAdjoining': InputPlace(
      labelKey: 'whether the adjoining elements are affected by the deflection',
      navId: 'slab',
      fieldKey: 'adjoining-affected'),
  // cl 6-4-2's two chips on the columns page. One answer per direction, asked
  // together, so the door is the card that holds both.
  'column.bracing': InputPlace(
      labelKey: 'the bracing in X and Y',
      navId: 'columns',
      fieldKey: 'column-bracing'),
  // The cover the column is designed at is read from table 4-13 through the
  // exposure section, and the app does not choose one.
  'cover.section': InputPlace(
      labelKey: 'the exposure section',
      navId: 'inputs',
      fieldKey: 'cover-section'),
  // The two grades the design block reads, on the slab page where they are
  // typed.
  'model.f_cu': InputPlace(
      labelKey: 'the concrete grade f_cu', navId: 'slab', fieldKey: 'fcu'),
  'model.f_y': InputPlace(
      labelKey: 'the steel grade f_y', navId: 'slab', fieldKey: 'fy'),
  // The eight numbers the loads chain is made of. One load missing and the
  // model carries no loads at all, so each one is a row of its own with the
  // field that holds it - the same label the loads page prints over it.
  'loads.gConc': InputPlace(
      labelKey: 'Concrete unit weight', navId: 'loads', fieldKey: 'load-gConc'),
  'loads.finishes': InputPlace(
      labelKey: 'Floor finishes', navId: 'loads', fieldKey: 'load-finishes'),
  'loads.plaster': InputPlace(
      labelKey: 'Soffit plaster', navId: 'loads', fieldKey: 'load-plaster'),
  'loads.partitions': InputPlace(
      labelKey: 'Partitions', navId: 'loads', fieldKey: 'load-partitions'),
  'loads.extra': InputPlace(
      labelKey: 'Other dead load', navId: 'loads', fieldKey: 'load-extra'),
  'loads.roofFinishes': InputPlace(
      labelKey: 'Roof finishes', navId: 'loads', fieldKey: 'load-roofFinishes'),
  'loads.live': InputPlace(
      labelKey: 'Live load, floors', navId: 'loads', fieldKey: 'load-live'),
  'loads.roofLive': InputPlace(
      labelKey: 'Live load, roof', navId: 'loads', fieldKey: 'load-roofLive'),
  // Three gaps the app can name and cannot fix. They carry a label and no
  // screen, so the card prints them as plain lines: a gap with no door is still
  // a gap, and hiding it would make the card look complete on a project that is
  // not.
  'frame.resistingX': InputPlace(
      labelKey: 'the number of frames resisting in X', navId: '', fieldKey: ''),
  'frame.resistingY': InputPlace(
      labelKey: 'the number of frames resisting in Y', navId: '', fieldKey: ''),
  'seismic.cases': InputPlace(
      labelKey: 'a seismic run for this building', navId: '', fieldKey: ''),
};

/// The one screen and field an input id lives on, or null when no screen holds
/// it. A row that names an input with no place is a defect, and it is reported
/// by [requiredInputsWithoutDoor] rather than printed as a row nobody can
/// press.
InputPlace? inputPlaceFor(String id) => kInputPlaces[id];

/// One input the open project is waiting for.
class RequiredInput {
  const RequiredInput({
    required this.id,
    required this.place,
    required this.opens,
    required this.elements,
    required this.blocksVerdict,
    this.checks = const <String>[],
    this.blocksBuilding = false,
    this.blocksDesign = false,
  });

  final String id;

  /// Where it is entered. Null when the model names an input nobody has given a
  /// screen: that row is a defect, and the card must not print a row with no
  /// door - a refusal with no exit is a dead screen.
  final InputPlace? place;

  /// How many rows in the model are waiting on it, counted from the rows.
  final int opens;

  /// The elements it opens, as the board names them.
  final List<String> elements;

  /// The checks it opens, by the name each row prints on the board: what the
  /// number beside it is a number of. A count with no names tells the engineer
  /// that something will happen; the names tell him what he is buying.
  final List<String> checks;

  /// True when the elements it blocks have no verdict at all: not one row of
  /// theirs was computed. A missing number that hides a whole element's state
  /// outranks one that hides a single check on an element the reader can still
  /// judge.
  final bool blocksVerdict;

  /// True for a gap in the project itself, before any element exists: with no
  /// spans, no floors and no sections there is no model, so there is nothing to
  /// count and nothing to open. These come first because nothing else can run.
  final bool blocksBuilding;

  /// True for a number the design cannot start without even though the model
  /// exists: a load the project does not hold. There is no count to give it -
  /// no row of any element has been made, so "opens 0 checks" would be a lie in
  /// the other direction - and the card says what it does not know instead of
  /// printing a zero.
  final bool blocksDesign;

  String get label => place?.label ?? id;

  bool get hasDoor => place != null && place!.navId.isNotEmpty;
}

/// The inputs the model is waiting for, biggest first.
///
/// The order is the model's, not a person's: the count of rows each one opens,
/// and where two open the same number, the one that hides an element's verdict
/// before the one that hides a check on an element already judged.
List<RequiredInput> requiredInputsFor(
  List<ElementCheck> rows, {
  List<String> modelGaps = const <String>[],
  List<String> designGaps = const <String>[],
}) {
  final Set<String> judged = <String>{
    for (final ElementCheck r in rows)
      if (!r.notComputed) r.elementId,
  };

  final Map<String, List<ElementCheck>> byInput = <String, List<ElementCheck>>{};
  for (final ElementCheck r in rows) {
    if (!r.notComputed) continue;
    final String id = r.check.needsInput;
    if (id.isEmpty) continue;
    byInput.putIfAbsent(id, () => <ElementCheck>[]).add(r);
  }

  final List<RequiredInput> out = <RequiredInput>[
    // The building's own gaps first: with no model there is not one row to
    // count, so their number is the building and not a count of checks.
    for (final String gap in modelGaps)
      RequiredInput(
        id: gap,
        // The model names its gaps by the key inside the module - `floors`,
        // `slabThicknessM` - and the places are keyed by the module too, so the
        // two are joined here once rather than at every row. A gap that is not
        // joined is a row with no door, and the first run of this card printed
        // two of them.
        place: kInputPlaces[gap.startsWith('model.') ? gap : 'model.$gap'],
        opens: 0,
        elements: const <String>[],
        blocksVerdict: true,
        blocksBuilding: true,
      ),
    // Then the numbers the design cannot start without. They have no rows to
    // count: the engines refuse before they make one, which is why the board is
    // silent about a project with no loads in it. Named here so the first thing
    // a reader sees on a project is the number that stops everything.
    for (final String gap in designGaps)
      RequiredInput(
        id: gap,
        place: kInputPlaces[gap],
        opens: 0,
        elements: const <String>[],
        checks: const <String>[],
        blocksVerdict: true,
        blocksDesign: true,
      ),
    for (final MapEntry<String, List<ElementCheck>> e in byInput.entries)
      RequiredInput(
        id: e.key,
        place: kInputPlaces[e.key],
        opens: e.value.length,
        elements: e.value.map((ElementCheck r) => r.elementId).toSet().toList()
          ..sort(),
        // The names the board prints for the rows this input holds, in the
        // order the board has them, each said once: seven beam lines waiting on
        // one answer are one check, not seven.
        checks: <String>[
          for (final String name in e.value
              .map((ElementCheck r) => CheckText.of(r.check).name)
              .toSet())
            name,
        ],
        blocksVerdict:
            e.value.any((ElementCheck r) => !judged.contains(r.elementId)),
      ),
  ];
  out.sort((RequiredInput a, RequiredInput b) {
    if (a.blocksBuilding != b.blocksBuilding) {
      return a.blocksBuilding ? -1 : 1;
    }
    if (a.blocksDesign != b.blocksDesign) {
      return a.blocksDesign ? -1 : 1;
    }
    final int byCount = b.opens.compareTo(a.opens);
    if (byCount != 0) return byCount;
    if (a.blocksVerdict != b.blocksVerdict) return a.blocksVerdict ? -1 : 1;
    return a.label.compareTo(b.label);
  });
  return out;
}

/// The inputs the model waits for and no screen holds: a defect, named rather
/// than printed as a row the reader cannot press.
List<String> requiredInputsWithoutDoor(List<ElementCheck> rows) => <String>[
  for (final RequiredInput r in requiredInputsFor(rows))
    if (!r.hasDoor) r.id,
];
