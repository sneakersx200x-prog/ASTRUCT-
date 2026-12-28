// Claude's bar-schedule table, tested on the drawing it produces.
//
// The two things that went wrong twice today were numbers computed from an
// input instead of from the result: a frame counted from a constant, and a
// column width taken as fixed. These tests change the input and watch the
// drawing move - they do not read the number back from the function that
// computes it.
import 'package:astruct/plate_kernel/claude/bar_schedule_table.dart';
import 'package:astruct/plate_kernel/src/entity.dart';
import 'package:astruct/plate_kernel/src/geom.dart';
import 'package:flutter_test/flutter_test.dart';

BarRow row(int mark, String shape, {double cut = 4261, int count = 14}) => BarRow(
  mark: mark,
  diameterMm: 12,
  count: count,
  cutLengthMm: cut,
  shape: shape,
  bends: 4,
  element: 'ST1',
  spacingMm: 200,
);

/// Everything the table covers, lines and words: its title band sits above the
/// frame, and a height that left it out would be a height that is not the
/// table.
BBox drawnBox(List<Object> ents) {
  final parts = <Ent>[...ents.whereType<Seg>(), ...ents.whereType<Txt>()];
  expect(parts, isNotEmpty, reason: 'the table drew nothing');
  var box = parts.first.bounds;
  for (final e in parts.skip(1)) {
    box = box.union(e.bounds);
  }
  return box;
}

/// The frame alone: the lines, without the words above it.
BBox frameBox(List<Object> ents) {
  final segs = ents.whereType<Seg>().toList();
  var box = segs.first.bounds;
  for (final s in segs.skip(1)) {
    box = box.union(s.bounds);
  }
  return box;
}

void main() {
  test('the frame grows with the rows that are there', () {
    final two = ScheduleTable(
      rows: <BarRow>[row(1, 'straight'), row(2, 'straight')],
      title: 'BAR SCHEDULE',
    );
    final five = ScheduleTable(
      rows: <BarRow>[
        row(1, 'straight'),
        row(2, 'straight'),
        row(3, 'straight'),
        row(4, 'straight'),
        row(5, 'straight'),
      ],
      title: 'BAR SCHEDULE',
    );
    final a = drawnBox(two.entities(at: const Pt(0, 0)));
    final b = drawnBox(five.entities(at: const Pt(0, 0)));
    expect(b.h, greaterThan(a.h), reason: 'three more rows must make it taller');
    // The declared height and the drawn height are held to one rule: the table
    // may reserve more than it draws, never less. A composer that trusts a
    // number smaller than the drawing puts the view above it on top of this
    // one.
    //
    // Measured on this tree: the table declares 32.0 mm for a drawing 29.75 mm
    // tall, so it reserves 2.25 mm more than it draws - the safe direction, and
    // why the assertions below hold. The old equality failed on the 2.25 mm and
    // was skipped; the skip's reason said the numbers the other way round
    // ("declares 29.75 for a drawing 32"), which was never true of this tree.
    expect(two.heightMm, greaterThanOrEqualTo(a.h - 0.01),
        reason: 'the table declares ${two.heightMm} mm for a drawing ${a.h} mm tall');
    expect(five.heightMm, greaterThanOrEqualTo(b.h - 0.01),
        reason: 'the table declares ${five.heightMm} mm for a drawing ${b.h} mm tall');
    // And the difference is not slack: it is one number, and it has a reason.
    // The title is centred in its band - the band is headerHeightMm, 7 mm, and
    // the title text is textHeightMm x _titleScale, 2.0 x 1.25 = 2.5 mm - so
    // the top 2.25 mm of the reserved height is air above the ink. Pinned,
    // because a `>=` that allows any difference would allow 22.5 as easily as
    // 2.25, and a table that grew a wider band would pass it in silence.
    expect(two.heightMm - a.h, closeTo(2.25, 0.01),
        reason: 'the title sits centred in its band: half the band less half '
            'the title');
    expect(five.heightMm - b.h, closeTo(2.25, 0.01));
    // And the last row is inside the frame, not below it.
    final bottom = frameBox(two.entities(at: const Pt(0, 0))).minY;
    final texts = two.entities(at: const Pt(0, 0)).whereType<Txt>();
    for (final t in texts) {
      expect(t.bounds.minY, greaterThanOrEqualTo(bottom - 0.01),
          reason: '"${t.text}" is below the frame');
    }
  });

  test('a column widens when its longest word widens', () {
    final short = ScheduleTable(
      rows: <BarRow>[row(1, 'straight')],
      title: 'BAR SCHEDULE',
    );
    final long = ScheduleTable(
      rows: <BarRow>[row(1, 'two cranks with hooks and a bend')],
      title: 'BAR SCHEDULE',
    );
    final a = drawnBox(short.entities(at: const Pt(0, 0)));
    final b = drawnBox(long.entities(at: const Pt(0, 0)));
    expect(b.w, greaterThan(a.w), reason: 'the longer shape needs more room');
  });

  test('the mass is the steel the rows describe', () {
    final table = ScheduleTable(
      rows: <BarRow>[row(1, 'straight', cut: 4261, count: 14)],
      title: 'BAR SCHEDULE',
    );
    // 14 bars of 4.261 m at 12 mm: 14 * 4.261 * 144 / 162.
    expect(table.totalMassKg, closeTo(53.0, 0.1));
  });

  test('no word sits on another word, and none leaves the frame', () {
    final table = ScheduleTable(
      rows: <BarRow>[
        row(1, 'two cranks'),
        row(2, 'straight', cut: 1225),
        row(3, 'distribution', cut: 1100, count: 56),
      ],
      title: 'BAR SCHEDULE - STAIR ST1',
    );
    final ents = table.entities(at: const Pt(0, 0));
    final frame = frameBox(ents);
    final words = ents.whereType<Txt>().toList();
    // The title is above the frame by design; every other word is inside it.
    for (final w in words.where((w) => w.text != 'BAR SCHEDULE - STAIR ST1')) {
      expect(frame.expand(0.01).containsBox(w.bounds), isTrue,
          reason: '"${w.text}" is outside the frame');
    }
    for (var i = 0; i < words.length; i++) {
      for (var j = i + 1; j < words.length; j++) {
        expect(words[i].bounds.overlaps(words[j].bounds, eps: 0.1), isFalse,
            reason: '"${words[i].text}" over "${words[j].text}"');
      }
    }
  });
}
