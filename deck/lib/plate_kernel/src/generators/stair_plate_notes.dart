/// The words under each stair view: cover, level and the clause behind the
/// numbers the view was drawn from.
///
/// The plate printed none of them. Every view came out with `notes: 0` - a
/// drawing of bars with nothing on it saying how much concrete covers them,
/// what level the landing is, or which clause the depth came from. A bar
/// schedule without those is a picture, not a shop drawing: the site can copy
/// the bars and still not know what they are embedded in.
///
/// Nothing here decides a number. Every line is read from the detail the view
/// was drawn from, so a note cannot drift from the drawing beside it: the cover
/// is the detail's cover, the level is the detail's riser count times its riser,
/// and the clause is the source string the check itself carries.
library;

import '../../../engine/design/stair/stair_detailing.dart';
import '../plate_view.dart';
import 'stair_plate.dart';

/// The plate's own views, each with the notes that belong to it alone.
///
/// The notes are per view on purpose: a block repeated under five views is a
/// block nobody reads, and a note about the cross section printed under the
/// plan is a note about the wrong drawing.
List<PlateView> stairViewsWithNotes(StairPlate plate) => <PlateView>[
  for (final v in plate.views()) _withNotes(plate, v),
];

PlateView _withNotes(StairPlate plate, PlateView v) => PlateView(
  label: v.label,
  view: v.view,
  elementRef: v.elementRef,
  detailOf: v.detailOf,
  layerSet: v.layerSet,
  minScaleDenominator: _finestFor(v.label),
  maxScaleDenominator: _coarsestFor(v.label),
  notes: stairNotesFor(plate, v.label),
);

/// The finest scale a stair view is worth drawing at, and the coarsest.
///
/// The generator never set them, so every view carried the constructor's
/// default 1:5 to 1:5: the composer could only ever try 1:5, the plan came out
/// 928 mm wide, and the plate was refused on every sheet size with the reason
/// "cannot be placed at any standard scale" - which reads like a scale problem
/// and is really a missing property. These are drawing decisions, not code
/// ones: a plan at 1:100 is a plan, a plan at 1:200 is a diagram; a section is
/// read closer than a plan; a bar schedule carries no geometry and may go
/// coarser.
double _finestFor(String label) {
  final u = label.toUpperCase();
  if (u.contains('SCHEDULE')) return 10;
  if (u.contains('CROSS')) return 5;
  if (u.contains('SECTION')) return 10;
  return 20;
}

double _coarsestFor(String label) {
  final u = label.toUpperCase();
  if (u.contains('SCHEDULE')) return 50;
  if (u.contains('CROSS')) return 25;
  if (u.contains('SECTION')) return 50;
  return 100;
}

/// The notes for one view, chosen by what the view draws.
List<String> stairNotesFor(StairPlate plate, String label) {
  final d = plate.detail;
  final cover = 'Cover ${_mm(d.coverMm)} mm to the main bar, on every face.';
  final upper = label.toUpperCase();
  if (upper.contains('SCHEDULE')) {
    return <String>[
      '${d.marks.length} bar marks, each cut length times count; '
          'total ${d.totalMassKg.toStringAsFixed(1)} kg.',
      if (d.ldMm > 0)
        'Development length ${_mm(d.ldMm)} mm; laps are not stated on this '
            'plate and are not to be taken from it.',
      ..._clauses(d, 3),
    ];
  }
  if (upper.contains('CROSS')) {
    return <String>[
      cover,
      'Flight width ${_mm(plate.flights.first.widthMm)} mm, waist '
          '${_mm(d.waistMm)} mm.',
      'The distribution bars run across the flight at the spacing the '
          'schedule gives them; they are not a second main bar.',
      // The cross section is where cover and cracking are read, so it carries
      // the clause about them - and nothing when no check speaks to them,
      // rather than a rule about risers printed under a section of the waist.
      ..._clauses(d, 1, only: RegExp(r'cover|crack', caseSensitive: false)),
    ];
  }
  if (upper.contains('SECTION')) {
    final f = _flightFor(plate, label);
    return <String>[
      cover,
      'Flight ${f.index}: ${f.risers} risers at ${_mm(f.riserMm)} mm and '
          '${f.goings} goings at ${_mm(f.goingMm)} mm; run '
          '${_mm(f.runMm)} mm, rise ${_mm(f.riseMm)} mm, slope '
          '${f.slopeDeg.toStringAsFixed(2)} degrees.',
      if (d.ldMm > 0) 'Development length ${_mm(d.ldMm)} mm at the support.',
      ..._clauses(d, 1),
    ];
  }
  // The plan: levels and the two things a setting-out engineer reads first.
  final risers = plate.flights.fold<int>(0, (a, f) => a + f.risers);
  final half = plate.space.riserMm * plate.flights.first.risers;
  final top = plate.space.riserMm * risers;
  return <String>[
    cover,
    'Levels: 0.000 at the floor, +${_m(half)} at the half landing, '
        '+${_m(top)} at the floor above.',
    'Flight width ${_mm(plate.flights.first.widthMm)} mm, waist '
        '${_mm(d.waistMm)} mm, ${d.marks.length} bar marks as scheduled.',
    ..._clauses(d, 1),
  ];
}

/// The clause a rule on this view comes from, as the check itself states it.
///
/// Taken from the check that was actually run, not from a note written beside
/// the drawing: a citation the drawing carries and the calculation does not is
/// a citation nobody checked.
List<String> _clauses(StairDetail d, int atMost, {RegExp? only}) {
  final out = <String>[];
  for (final c in d.checks) {
    if (out.length >= atMost) break;
    if (only != null && !only.hasMatch(c.name)) continue;
    final s = c.source.trim();
    if (s.isEmpty) continue;
    // Split on the semicolon only: a period cuts "art. 100" in half and prints
    // a citation that names no article.
    final head = s.split(';').first.trim();
    if (head.isEmpty) continue;
    // The plate prints the citation, not the caveat. A source on the screen
    // carries its own honesty - "secondary copy: the text held here came from
    // two web sources, not the official gazette" - and that sentence belongs
    // where a reader can read it, not in a margin column where a 140-character
    // note runs across the sheet. The caveat stays on the row.
    final String citation = head.split(' (secondary copy').first.trim();
    out.add('${c.name}: $citation.');
  }
  return out;
}

/// The flight a section is of, by the letter in its label: A is the first, B
/// the second. A label with no letter falls back to the first flight rather
/// than to no flight at all.
FlightGeometry _flightFor(StairPlate plate, String label) {
  final m = RegExp(r'SECTION\s+([A-Z])').firstMatch(label.toUpperCase());
  if (m == null) return plate.flights.first;
  final i = m.group(1)!.codeUnitAt(0) - 'A'.codeUnitAt(0);
  if (i < 0 || i >= plate.flights.length) return plate.flights.first;
  return plate.flights[i];
}

String _mm(double v) => v.round().toString();

String _m(double mm) => (mm / 1000).toStringAsFixed(3);
