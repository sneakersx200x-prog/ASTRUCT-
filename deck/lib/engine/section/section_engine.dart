// The section engine, in one import: what a plane area comes to.
//
// geometry.dart    the six integrals, the axis moves, the cut above a line
// properties.dart  centroid, Ix, Iy, Ixy, principal axes, S, Z, r
// shapes.dart      rectangle, circle, hollow circle, T, inverted T, L, I,
//                  channel, polygon, composite, voids
// validation.dart  what is refused and what is flagged
//
// Pure Dart. No Flutter, no dart:ui, no widget binding: the whole directory is
// arithmetic, and test/engine/layer_guard_test.dart fails the build if that
// ever stops being true. That is also why the entry point takes Point2 rather
// than Offset: Offset lives in dart:ui, and an engine that needs a widget
// binding to name a point is an engine a test cannot run on its own.
//
// Units are mm, mm2, mm3, mm4 and degrees, and the field names carry them.
// There is no conversion inside this directory and none is expected of a
// caller: a metre is 1000, and the caller is where that is known.
//
// The engine knows nothing about concrete, steel or a design code. It has no
// fc, no cover, no clause. A section is a shape; what the shape is made of is
// the next layer's business.
import 'geometry.dart';
import 'properties.dart';
import 'shapes.dart';
import 'validation.dart';

export 'geometry.dart';
export 'properties.dart';
export 'shapes.dart';
export 'validation.dart';

/// A section as the caller describes it: an outer outline and the holes in it.
///
/// Built once, validated once. The two helpers below are what the concrete
/// engine needs - the area above a line and the width at a line - and they are
/// on the section rather than on the properties because they are questions
/// about the shape, not about its centroid.
class Section {
  factory Section({
    required List<Point2> outer,
    List<List<Point2>> holes = const <List<Point2>>[],
    String label = 'section',
  }) {
    final warnings = <SectionWarning>[];
    final normalisedOuter = normalisePolygon(
      outer,
      where: label,
      warnings: warnings,
    );
    checkSlenderNeck(normalisedOuter, where: label, warnings: warnings);
    final normalisedHoles = <List<Point2>>[];
    for (var i = 0; i < holes.length; i++) {
      final hole = normalisePolygon(
        holes[i],
        where: '$label hole $i',
        warnings: warnings,
      );
      checkHole(hole, normalisedOuter, index: i, warnings: warnings);
      normalisedHoles.add(hole);
    }
    checkHolesDoNotOverlap(normalisedHoles);
    return Section._(
      CompositeSection(
        label: label,
        parts: <SectionPart>[
          SectionPart(
            shape: PolygonSection(normalisedOuter, label: '$label outline'),
            label: 'solid',
          ),
          for (var i = 0; i < normalisedHoles.length; i++)
            SectionPart(
              shape: PolygonSection(normalisedHoles[i], label: 'hole $i'),
              sign: -1,
              label: 'hole $i',
            ),
        ],
      ),
      warnings,
      label,
    );
  }

  /// The same section from a shape the engine already names.
  Section.of(this.shape, {this.label = 'section'})
      : warnings = <SectionWarning>[];

  const Section._(this.shape, this.warnings, this.label);

  final String label;
  final SectionShape shape;
  final List<SectionWarning> warnings;

  /// The area above y = [yMm], mm2.
  double areaAboveMm2(double yMm) => shape.areaAboveMm2(yMm);

  /// The area left of x = [xMm], mm2.
  double areaLeftOfMm2(double xMm) => shape.momentsLeftOf(xMm).areaMm2;

  /// The width at y = [yMm], mm.
  double widthAtMm(double yMm) => shape.widthAtMm(yMm);

  SectionProperties get properties => analyseSection(shape, warnings: warnings);
}

/// The properties of a section given as an outline and its holes.
SectionProperties propertiesOf({
  required List<Point2> outer,
  List<List<Point2>> holes = const <List<Point2>>[],
  String label = 'section',
}) =>
    Section(outer: outer, holes: holes, label: label).properties;

/// The area above a horizontal line, mm2.
double areaAboveMm2(Section s, double yMm) => s.areaAboveMm2(yMm);

/// The width of a section at a horizontal line, mm.
double widthAtMm(Section s, double yMm) => s.widthAtMm(yMm);
