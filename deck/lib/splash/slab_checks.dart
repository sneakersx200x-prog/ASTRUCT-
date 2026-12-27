import '../engine/design/slab/slab_two_way.dart';
import 'health.dart';

/// Slab comparisons: the engine runs on the workbook's own inputs and its
/// answer is compared with the workbook's own answer cell.
///
/// Sheet: `RC Design Suite - Professional Edition - b499pz.xlsx`
///   panel S2, `البلاطات Slabs` row 25
///     G25 = 5.00 m short span, H25 = 6.00 m long span
///     P25 = 4 (edge case, Table 6-1), R25 = 1 (one continuous edge each way)
///   `الأحمال Loads!C32` = 13.203 kN/m² factored floor load
///   `المدخلات Inputs` C27 = 30 N/mm² fcu, C28 = 400 N/mm² fy,
///                       C32 = 20 mm slab cover, C37 = 10 mm main bar
///
/// The four moments are the sheet's own outputs for that panel (AB25, AC25,
/// AE25, AF25). Clause: Table 6-1 coefficients under cl 6-3-1-2-6.
const double _slabShortM = 5.0; // Slabs!G25
const double _slabLongM = 6.0; // Slabs!H25
const double _slabWu = 13.203; // Loads!C32
const double _slabFcu = 30; // Inputs!C27
const double _slabFy = 400; // Inputs!C28
const double _slabCoverMm = 20; // Inputs!C32
const double _slabBarMm = 10; // Inputs!C37
const int _slabShortContinuity = 1; // Slabs!R25
const int _slabLongContinuity = 1; // Slabs!R25

/// One design run, shared by the four checks. Null when the engine refuses the
/// case, which leaves every slab check grey rather than green.
TwoWayDesign? _slabDesign() => designTwoWaySolid(
      shortSpan: _slabShortM,
      longSpan: _slabLongM,
      wuKnm2: _slabWu,
      wDeadKnm2: 7.145, // Loads!C28
      wLiveKnm2: 2, // Loads!C30
      fcu: _slabFcu,
      fy: _slabFy,
      coverMm: _slabCoverMm,
      barMm: _slabBarMm,
      shortContinuity: _slabShortContinuity,
      longContinuity: _slabLongContinuity,
    );

/// The workbook's saved values are stale: Excel wrote the file without
/// recalculating, so a reader that trusts the cache gets numbers from an older
/// state of the sheet (wu 12.853 instead of 13.203). Every value below is read
/// from the file after a real recalculation (LibreOffice, OOXMLRecalcMode 0).
const String _slabSource =
    'b499pz · 23 ديسمبر 2026 · بعد إعادة حساب · Slabs!row 25 + Loads!C32 + Inputs';

/// Panel S2's four design moments, each against its own cell. A disagreement is
/// a defect in the engine or in the sheet, never something this file settles:
/// the check goes red and the detail line prints both numbers.
List<HealthCheck> slabChecks() {
  final TwoWayDesign? d = _slabDesign();
  return <HealthCheck>[
    HealthCheck(
      name: 'بلاطة S2 · M+ قصير · جدول 6-1',
      expected: '17.08138125',
      run: () => d?.mPosShort,
      source: '$_slabSource · Slabs!AB25',
      tolerance: 0.01,
    ),
    HealthCheck(
      name: 'بلاطة S2 · M- قصير · جدول 6-1',
      expected: '21.166059375',
      run: () => d?.mNegShort,
      source: '$_slabSource · Slabs!AC25',
      tolerance: 0.01,
    ),
    HealthCheck(
      name: 'بلاطة S2 · M+ طويل · جدول 6-1',
      expected: '12.419071875',
      run: () => d?.mPosLong,
      source: '$_slabSource · Slabs!AE25',
      tolerance: 0.01,
    ),
    HealthCheck(
      name: 'بلاطة S2 · M- طويل · جدول 6-1',
      expected: '18.17062875',
      run: () => d?.mNegLong,
      source: '$_slabSource · Slabs!AF25',
      tolerance: 0.01,
    ),
  ];
}
