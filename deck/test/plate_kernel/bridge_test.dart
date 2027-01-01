import 'dart:typed_data';

import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:flutter_test/flutter_test.dart';

BeamRow beam({String mark = 'B1', double depth = 600}) => BeamRow(
      mark: mark,
      spanMm: 6000,
      widthMm: 300,
      depthMm: depth,
      coverMm: 40,
      stirrupDiameterMm: 8,
      stirrupSpacingMm: 150,
      stirrupLegs: 2,
      bottomBars: const <BeamBarSet>[
        BeamBarSet(mark: '1', diameterMm: 16, count: 4, role: 'bottom'),
      ],
      topBarsSupport: const <BeamBarSet>[
        BeamBarSet(mark: '2', diameterMm: 16, count: 3, role: 'top', lengthMm: 1500),
      ],
      topBarLengthMm: 1500,
    );

void main() {
  test('a beam with no depth in the model is refused by name', () {
    final r = const PlateBridge().beamSheet(
        project: referenceProject().name,
      rows: <BeamRow>[beam(depth: 0), beam(mark: 'B2')],
      sheetNo: 'S-08',
    );
    expect(r.ok, isFalse);
    expect(r.refusals, <String>['Beam B1: no depth in the model']);
    expect(r.plates, isEmpty);
  });

  test('a column with no main bars is refused by name', () {
    final r = const PlateBridge().columnSheet(
        project: referenceProject().name,
      rows: const <ColumnRow>[
        ColumnRow(
          mark: 'C1',
          widthMm: 400,
          depthMm: 600,
          coverMm: 40,
          bars: <ColumnBarSet>[],
          tieDiameterMm: 8,
          tieSpacingMm: 200,
          tieLegs: 3,
        ),
      ],
      sheetNo: 'S-06',
    );
    expect(r.ok, isFalse);
    expect(r.refusals.single, 'Column C1: no main bars in the model');
  });

  test('a slab with no thickness is refused, not drawn empty', () {
    final r = const PlateBridge().slabPlate(
        project: referenceProject().name,
      row: const SlabRow(
        mark: 'S1',
        shortSpanMm: 4000,
        longSpanMm: 6000,
        thicknessMm: 0,
        coverMm: 20,
        bars: <SlabBarLine>[
          SlabBarLine(mark: '1', diameterMm: 12, spacingMm: 150, direction: 'x', role: 'bottom main'),
        ],
      ),
      sheetNo: 'S-09',
    );
    expect(r.ok, isFalse);
    expect(r.refusals.single, 'Slab S1: no thickness in the model');
  });

  test('a complete beam schedule composes and exports PDF and DXF', () {
    final r = const PlateBridge().beamSheet(
        project: referenceProject().name,
      rows: <BeamRow>[beam(), beam(mark: 'B3')],
      sheetNo: 'S-08',
    );
    expect(r.ok, isTrue, reason: r.message);
    final out = const PlateExporter().write(r.plates);
    expect(out.ok, isTrue, reason: out.refusals.join('\n'));
    // Two plates: S-08 carries the schedule and the elevations, S-08B the
    // sections. They were one plate until the sections declared that they may
    // not print coarser than 1:20 and the elevation turned out to need 1:50 -
    // a plate is built at one scale, so one plate could not hold both. The
    // exporter writes one PDF per composed sheet.
    expect(out.pdfs.length, r.plates.length);
    expect(out.pdfs.length, 2);
    for (final Uint8List pdf in out.pdfs) {
      expect(pdf.length, greaterThan(2000));
    }
    expect(out.dxfs, isNotEmpty);
    expect(out.dxfs.first, contains('SECTION'));
    // The sheet says what it is: paper, scale, fill, smallest printed text.
    for (final String line in out.lines) {
      expect(line, contains('1:'));
      expect(line, contains('smallest 2.5'));
    }
  });

  test('an empty plate list is refused, not exported', () {
    final out = const PlateExporter().write(const <BridgePlate>[]);
    expect(out.ok, isFalse);
    expect(out.refusals.single, 'There is no plate to draw');
  });
}
