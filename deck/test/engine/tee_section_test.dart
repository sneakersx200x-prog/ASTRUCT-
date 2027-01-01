// The T section's centroid and second moment, against numbers worked by hand.
//
// The two answers the deflection needs from one section - I_g and y_t - come
// out of the same geometry, so a test that checked them separately could pass
// with two different centroids. This checks the pair, and checks that the same
// section with the flange in tension is the web's rectangle.
import 'package:astruct/engine/design/beam/tee_section.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // A T section: 250 mm web, 600 mm deep, 1050 mm flange, 140 mm slab.
  //
  //   flange  A_f = 1050 x 140 = 147 000 mm2,  centroid 70 mm from the top
  //   web     A_w = 250 x 460  = 115 000 mm2,  centroid 370 mm from the top
  //   A = 262 000 mm2
  //   y_bar = (147000x70 + 115000x370) / 262000 = 201.679 mm
  //   I_f = 1050 x 140^3 / 12 = 2.401e8,  d_f = 131.679
  //   I_w = 250 x 460^3 / 12  = 2.0278e9, d_w = 168.321
  //   I_g = 2.401e8 + 147000x131.679^2 + 2.0278e9 + 115000x168.321^2
  //       = 8.074994e9 mm4
  //   y_t = 600 - 201.679 = 398.321 mm, measured from the bottom face
  test('flange in compression: the whole T carries', () {
    final ({double ytMm, double igMm4, double yBarMm}) s = teeSection(
      bwMm: 250,
      hMm: 600,
      bfMm: 1050,
      hfMm: 140,
      flangeInCompression: true,
    );
    expect(s.yBarMm, closeTo(201.679, 0.001));
    expect(s.igMm4, closeTo(8.074994e9, 1e3));
    expect(s.ytMm, closeTo(398.321, 0.001));
    // The pair comes from one centroid: y_t is the depth minus y_bar.
    expect(s.ytMm, closeTo(600 - s.yBarMm, 1e-9));
  });

  test('flange in tension: the web alone carries', () {
    final ({double ytMm, double igMm4, double yBarMm}) s = teeSection(
      bwMm: 250,
      hMm: 600,
      bfMm: 1050,
      hfMm: 140,
      flangeInCompression: false,
    );
    // 250 x 600^3 / 12 = 4.5e9 mm4, and a symmetric web is h/2 from either face.
    expect(s.igMm4, closeTo(4.5e9, 1e-3));
    expect(s.yBarMm, closeTo(300, 1e-9));
    expect(s.ytMm, closeTo(300, 1e-9));
  });

  test('a flange the design would not use is a rectangle', () {
    for (final (double bf, double hf) in <(double, double)>[
      (250, 140), // no wider than the web
      (1050, 0), // no slab
      (1050, 600), // a "flange" as deep as the beam
    ]) {
      final ({double ytMm, double igMm4, double yBarMm}) s = teeSection(
        bwMm: 250,
        hMm: 600,
        bfMm: bf,
        hfMm: hf,
        flangeInCompression: true,
      );
      expect(s.igMm4, closeTo(4.5e9, 1e-3), reason: 'bf $bf hf $hf');
      expect(s.yBarMm, closeTo(300, 1e-9), reason: 'bf $bf hf $hf');
    }
  });
}
