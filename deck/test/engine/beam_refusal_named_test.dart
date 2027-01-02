// The beam is the one element that answered a missing grade with silence.
//
// Every other element names what it is missing. A project with its geometry and
// no grades came back with `beams.length == 0` and `beamRefusals == []` - zero
// beams and zero reasons - because the whole beam block in `ProjectReading`
// sits inside `if (grades.complete)`. The refusal function already existed and
// already named the grades; nothing called it on the path that skipped the
// design.
//
// What this holds: no grades means a named refusal per line and not an empty
// list, and a complete project means beams with no phantom reason. One without
// the other would let either defect back in.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/project_reading.dart';

/// A small complete building, written as a project the way the app writes one:
/// the grid, the loads, the slab and the cover card's exposure section.
///
/// [fcu] and [fy] null is "the grades are not entered", which is the case this
/// test is about.
Project _building({double? fcu = 30, double? fy = 420}) => Project(
      name: 'مبنى',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5],
          'ySpans': <double>[6, 6],
          'floors': 1,
          'storeyHeights': <double>[3.0],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        'slab': <String, dynamic>{
          if (fcu != null) 'fcu': fcu,
          if (fy != null) 'fy': fy,
          'barDia': 12.0,
          'thickness': 140.0,
          'spanM': 5.0,
          'otherSpanM': 6.0,
          'shortContinuity': 0.0,
          'longContinuity': 0.0,
        },
        'loads': <String, dynamic>{
          'gConc': 25.0,
          'finishes': 2.0,
          'plaster': 0.4,
          'partitions': 1.0,
          'extra': 0.0,
          'live': 3.0,
          'roofLive': 1.0,
          'roofFinishes': 1.5,
        },
        // The cover card's own fields: the slab's, the column's and the beam's,
        // and the exposure section the table is read by. A project without them
        // is not complete, and the columns say so - which is what this fixture
        // is for, so they are here.
        'cover': <String, dynamic>{
          'slab': 20.0,
          'column': 25.0,
          'beam': 25.0,
          'crackSection': 'second',
        },
      },
    );

BuildingModel _model(Project p) => BuildingModel.forTests(
      xSpans: const <double>[5, 5],
      ySpans: const <double>[6, 6],
      floors: 1,
      slabThicknessM: 0.14,
      inputs: ProjectInputs(project: p),
    );

void main() {
  test('no grades: every beam line carries a named refusal, not an empty list',
      () {
    final Project p = _building(fcu: null, fy: null);
    final ProjectReading r = ProjectReading.read(project: p, model: _model(p));
    expect(r.beams, isEmpty,
        reason: 'nothing is designed without the two grades');
    expect(r.beamRefusals, isNotEmpty,
        reason: 'zero beams and zero reasons is the silence this test exists '
            'for: the board has to say why no beam is on it');
    expect(r.beamRefusals.length, _model(p).beamLines.length,
        reason: 'one refusal per line, so the board can name the lines');
    for (final ({dynamic line, String key, List<String> args}) f
        in r.beamRefusals) {
      expect(f.key, 'element.refusal.grades',
          reason: 'the reason is the one key the gate carries for every '
              'element, not a sentence composed in the reader');
    }
  });

  test('a complete project: beams are designed and no reason is invented', () {
    final Project p = _building();
    final ProjectReading r = ProjectReading.read(project: p, model: _model(p));
    expect(r.beams, isNotEmpty, reason: 'the grades, the section and the loads '
        'are all stated, so the lines are designed');
    expect(r.beamRefusals, isEmpty,
        reason: 'a reason on a designed line is a false alarm, and a board that '
            'cries wolf is read as noise');
  });

  test('no grades: the columns and the panels carry the same reason', () {
    // One gate silences four elements, so one key names the reason for all of
    // them: four keys would be four spellings of one fact, and the reader would
    // be sent to four places for one field. The footings have no list of their
    // own in this reading - that is the one element still to be wired.
    final Project p = _building(fcu: null, fy: null);
    final ProjectReading r = ProjectReading.read(project: p, model: _model(p));
    expect(r.columnsMissing, contains('element.refusal.grades'),
        reason: 'the columns name the grades, the same key the beams carry');
    expect(r.slabPanels.missing, contains('element.refusal.grades'),
        reason: 'the panels carry it too, so a sheet with no panel says why');
  });

  test('a complete project: no reason on the columns or the panels either', () {
    final Project p = _building();
    final ProjectReading r = ProjectReading.read(project: p, model: _model(p));
    expect(r.columnsMissing, isEmpty);
    expect(r.slabPanels.missing, isEmpty,
        reason: 'a reason on a designed element is a false alarm');
  });

  test('no grades: the footings carry the same reason as the rest', () {
    // Four elements, one gate, one key. Three of them had a list to carry it
    // and the footings had none: `footings` is a design and not a list, so a
    // project that could not design one answered with a null and the sheet said
    // "the footing design produced no pad" - about a design that never ran.
    final Project p = _building(fcu: null, fy: null);
    final ProjectReading r = ProjectReading.read(project: p, model: _model(p));
    expect(r.footings, isNull, reason: 'nothing is designed without the grades');
    expect(r.footingsMissing, contains('element.refusal.grades'));
  });

  test('a complete project: the footings carry no reason', () {
    final Project p = _building();
    final ProjectReading r = ProjectReading.read(project: p, model: _model(p));
    expect(r.footingsMissing, isEmpty);
  });
}
