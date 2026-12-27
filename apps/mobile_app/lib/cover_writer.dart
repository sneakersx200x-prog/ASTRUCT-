// The cover screen's one writer, and what it is allowed to write.
//
// The screen used to write all sixteen keys on every keystroke, from a copy of
// the covers it took when it was built. Two other screens write single cover
// keys of their own - the slab sheet writes `cover/slab`, the plan writes
// `cover/fireHours` - so an edit made there was silently overwritten by the
// next keystroke on the cover screen, and the number the other screen had just
// set came back as the old one on the next build.
//
// So a keystroke writes the fields it changed and nothing else. Which fields
// those are is the difference between the covers the screen showed and the
// covers it now holds; every other key stays where it is, whichever screen put
// it there.

import 'aggregate_writer.dart';
import 'app_state.dart';
import 'cover_inputs.dart';

/// The cover keys the user just edited: the ones that differ between what the
/// screen was showing and what it now holds.
Set<String> changedCoverKeys(CoverInputs before, CoverInputs after) {
  final keys = <String>{};
  void number(String key, double a, double b) {
    if (a != b) keys.add(key);
  }

  for (final e in ['slab', 'beam', 'column', 'footing']) {
    number(e, _mm(before, e), _mm(after, e));
    // The plaster is its own key in the project: `cover/slabPlaster` beside
    // `cover/slab`, because the code's second route is a thickness of plaster,
    // not a second cover.
    number('${e}Plaster', _plaster(before, e), _plaster(after, e));
    // The plaster is a thickness and a type: 0.6 of the thickness for cement
    // mortar, capped at 25 mm for lightweight insulating plaster. The type was
    // chosen on the card and stored nowhere, so it came back as `none` on the
    // next build and the equivalent cover changed under it.
    if (_plasterType(before, e) != _plasterType(after, e)) {
      keys.add('${e}PlasterType');
    }
  }
  number('slabThickness', before.slabThicknessMm, after.slabThicknessMm);
  number(
    'columnLeast',
    before.columnLeastDimensionMm,
    after.columnLeastDimensionMm,
  );
  number('durability', before.durabilityCoverMm, after.durabilityCoverMm);
  final fhBefore = before.fireHours, fhAfter = after.fireHours;
  if (fhBefore != null && fhAfter != null) {
    number('fireHours', fhBefore, fhAfter);
  } else if (fhBefore != fhAfter) {
    keys.add('fireHours');
  }
  number('aggregateSize', before.aggregateSizeMm, after.aggregateSizeMm);
  if (before.prestressed != after.prestressed) keys.add('prestressed');
  if (before.exposure != after.exposure) keys.add('exposure');
  if (before.aggregate != after.aggregate) keys.add('aggregate');
  if (before.fireProtectivePaint != after.fireProtectivePaint) {
    keys.add('fireProtectivePaint');
  }
  return keys;
}

double _mm(CoverInputs c, String element) => switch (element) {
  'slab' => c.slabMm,
  'beam' => c.beamMm,
  'column' => c.columnMm,
  _ => c.footingMm,
};

PlasterType _plasterType(CoverInputs c, String element) => switch (element) {
  'slab' => c.slabPlasterType,
  'beam' => c.beamPlasterType,
  'column' => c.columnPlasterType,
  _ => c.footingPlasterType,
};

double _plaster(CoverInputs c, String element) => switch (element) {
  'slab' => c.slabPlasterMm,
  'beam' => c.beamPlasterMm,
  'column' => c.columnPlasterMm,
  _ => c.footingPlasterMm,
};

/// Writes the covers in [only], and returns the keys it wrote.
///
/// An empty [only] writes nothing: a rebuild that changed no field is not an
/// edit, and it must not republish the numbers the screen happens to be showing.
Set<String> writeCoverInputs(CoverInputs c, {required Set<String> only}) {
  final a = AppState.instance;
  final written = <String>{};

  void number(String key, double v) {
    if (!only.contains(key)) return;
    a.touch('cover', key, v);
    written.add(key);
  }

  void text(String key, String v) {
    if (!only.contains(key)) return;
    a.touch('cover', key, v);
    written.add(key);
  }

  number('slab', c.slabMm);
  number('beam', c.beamMm);
  number('column', c.columnMm);
  number('footing', c.footingMm);
  number('slabPlaster', c.slabPlasterMm);
  number('beamPlaster', c.beamPlasterMm);
  number('columnPlaster', c.columnPlasterMm);
  number('footingPlaster', c.footingPlasterMm);
  text('slabPlasterType', c.slabPlasterType.name);
  text('beamPlasterType', c.beamPlasterType.name);
  text('columnPlasterType', c.columnPlasterType.name);
  text('footingPlasterType', c.footingPlasterType.name);
  // Note 3's route: recorded, never counted as a reduction of the cover.
  text('fireProtectivePaint', '${c.fireProtectivePaint}');
  number('slabThickness', c.slabThicknessMm);
  number('columnLeast', c.columnLeastDimensionMm);
  number('durability', c.durabilityCoverMm);
  final fireHours = c.fireHours;
  if (fireHours != null) number('fireHours', fireHours);
  text('prestressed', '${c.prestressed}');
  text('exposure', c.exposure.name);

  // The nominal maximum size and the code's aggregate type are not cover keys.
  // They live in the aggregate module, where the aggregate screen and the
  // settings screen write them and where the fire tables read them.
  if (only.contains('aggregateSize')) {
    writeAggregateSize(c.aggregateSizeMm);
    written.add('aggregateSize');
  }
  if (only.contains('aggregate')) {
    writeAggregateKind(c.aggregate);
    written.add('aggregate');
  }

  return written;
}
