import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

const WallPlateInput _wall = WallPlateInput(
  mark: 'W1',
  lengthMm: 5000,
  heightMm: 3100,
  thicknessMm: 250,
  coverMm: 25,
  meshes: <WallMesh>[
    WallMesh(mark: 'V', diameterMm: 12, spacingMm: 150, direction: 'vertical'),
    WallMesh(mark: 'H', diameterMm: 10, spacingMm: 200, direction: 'horizontal'),
  ],
  fcu: 30,
  fy: 400,
  ldMm: 500,
  lapMm: 650,
  axisLabel: 'Y2',
  rhoPct: 0.4,
);

/// Every word the view prints, in order.
List<String> _words(PlateView v) => <String>[
      for (final Ent e in v.view.entities)
        if (e is Txt) e.text,
    ];

void main() {
  // A wall elevation with bars on it and nothing else is a rectangle with a
  // grid in it: the fixer cannot start setting out and cannot splice.
  test('the elevation says where the first bar goes and how far the lap runs',
      () {
    final PlateView v = const WallPlate(input: _wall).elevation();
    final List<String> words = _words(v);
    expect(words, contains('LAP 650 - SPLICE ZONE'));
    expect(words, contains('AXIS Y2'));
    // The leader states the number; the line it points at starts at the cover
    // plus half the bar, which is the same number in the geometry.
    expect(words.any((String w) => w.startsWith('FIRST BAR 31')), isTrue,
        reason: 'cover 25 + half of a 12 mm bar is 31 mm from the face: $words');
  });

  test('the elevation carries the starter bars below the floor line', () {
    final PlateView v = const WallPlate(input: _wall).elevation();
    final Iterable<Seg> starters = v.view.entities.whereType<Seg>().where(
        (Seg s) => s.a.y < -0.01 && s.b.y.abs() < 0.01);
    expect(starters, isNotEmpty,
        reason: 'the bars this storey laps onto are drawn, not only named');
    // They run the lap long, not some other length.
    expect(starters.first.a.y, closeTo(-650, 0.5));
  });

  test('the notes carry the cover, the lap, the ratio and the tie', () {
    final PlateView v = const WallPlate(input: _wall).elevation();
    final String notes = v.notes.join(' ');
    expect(notes, contains('COVER 25'));
    expect(notes, contains('LAP 650'));
    expect(notes, contains('0.40 PER CENT'));
    expect(notes, contains('LINKED THROUGH THE WALL THICKNESS'));
  });

  // A section with one curtain is a different wall, and a weaker one. The
  // bars are drawn on both faces and the links run between them.
  test('the section draws both curtains and the links between them', () {
    final PlateView v = const WallPlate(input: _wall).section();
    final Iterable<CircleE> bars = v.view.entities.whereType<CircleE>();
    final double near = 25 + 12 / 2;
    final double far = 250 - 25 - 12 / 2;
    expect(bars.where((CircleE c) => (c.center.x - near).abs() < 0.01).length,
        greaterThan(10));
    expect(bars.where((CircleE c) => (c.center.x - far).abs() < 0.01).length,
        greaterThan(10),
        reason: 'the second curtain is the one the old loop stopped short of');
    final Iterable<Seg> links =
        v.view.entities.whereType<Seg>().where((Seg s) => s.a.y == s.b.y);
    expect(links, isNotEmpty, reason: 'the two curtains are linked through the '
        'thickness, not left as two lines of dots');
  });

  // And a wall whose steel is on one face only draws one curtain: the fix is
  // in the face, not in a loop that always draws two.
  test('a single-face wall draws a single curtain', () {
    const WallPlateInput oneFace = WallPlateInput(
      mark: 'W7',
      lengthMm: 4000,
      heightMm: 3000,
      thicknessMm: 200,
      coverMm: 25,
      meshes: <WallMesh>[
        WallMesh(
            mark: 'V',
            diameterMm: 12,
            spacingMm: 150,
            direction: 'vertical',
            face: 'near'),
      ],
    );
    final PlateView v = const WallPlate(input: oneFace).section();
    final Iterable<CircleE> bars = v.view.entities.whereType<CircleE>();
    expect(bars.every((CircleE c) => c.center.x < 100), isTrue,
        reason: 'nothing is drawn on the far face');
  });

  // A design that has not given a lap prints no lap: an invented splice length
  // is a bar cut wrong on site.
  test('no lap in the design means no lap on the plate', () {
    const WallPlateInput bare = WallPlateInput(
      mark: 'W9',
      lengthMm: 4000,
      heightMm: 3000,
      thicknessMm: 200,
      coverMm: 25,
      meshes: <WallMesh>[
        WallMesh(mark: 'V', diameterMm: 12, spacingMm: 150, direction: 'vertical'),
      ],
    );
    final PlateView v = const WallPlate(input: bare).elevation();
    expect(_words(v).any((String w) => w.startsWith('LAP')), isFalse);
    expect(v.notes.any((String n) => n.contains('SPLICED')), isFalse);
  });
}
