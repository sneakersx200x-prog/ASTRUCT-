// Every question the seismic run can stop on, in the order it asks them.
//
// The run stopped at the first gate and returned only that one, so a page that
// printed `report.gates` printed one row and a count: the reader could not see
// what else the chapter asks, and a run that stopped on a missing soil class
// looked like a chapter with one condition in it. The gates are declared here
// once, the run reads its clause, page and printed line from this list instead
// of carrying its own copy, and the page prints the list with the state of each
// gate: refused the run, asked and answered, or not reached because the run
// stopped above it.
//
// The line each gate prints is the dictionary's English key, not a sentence:
// the Arabic lives in lib/l10n.dart with every other word the page shows, and
// this file carries none. A file under lib/engine that grows Arabic is a file
// the language baseline would have to absorb, and a baseline is a debt
// register: it only goes down.
//
// A gate is not a warning. A `codeRefusal` gate is the code refusing the
// building or the method; an `inputGate` is a question nobody has answered yet,
// and the sentence under it is the same for all twelve of them because the
// defect is the same: a number that is not there is not a zero.
class SeismicGateSpec {
  const SeismicGateSpec({
    required this.key,
    required this.clause,
    required this.page,
    required this.printed,
    this.codeRefusal = true,
    this.inputGate = false,
  });

  /// Stable key: the run tags the gate it stops on with this, and the page
  /// matches it against the row. A key is what a test can name.
  final String key;

  /// The clause as the print numbers it, and the printed page.
  final String clause;
  final String page;

  /// What the clause prints, as the dictionary's key. The page prints `tr()` of
  /// it, so the English page and the Arabic page read the same declaration.
  final String printed;

  /// True where the clause refuses the building or the method rather than
  /// naming an input that is not entered.
  final bool codeRefusal;

  /// True for the twelve "not entered" gates, whose message is composed from
  /// [printed] and [printedEn] instead of written twice.
  final bool inputGate;
}

/// The gates, in the order the run asks them.
const List<SeismicGateSpec> seismicGateRegister = <SeismicGateSpec>[
  SeismicGateSpec(
    key: 'baseIsolated',
    clause: '8-4-2-5',
    page: 'p.126',
    printed:
        'The design spectrum is not sufficient for a base-isolated or damped structure',
  ),
  SeismicGateSpec(
    key: 'soil',
    clause: '8-4-2-2',
    page: 'p.123',
    printed:
        'the soil class',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'spectralType',
    clause: '8-4-2-1-3',
    page: 'p.120',
    printed:
        'the spectrum type, (1) or (2)',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'importance',
    clause: 'table 8-9',
    page: 'p.149',
    printed:
        'the importance group',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'system',
    clause: 'table 8-8',
    page: 'p.155',
    printed:
        'the structural system',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'ductility',
    clause: '6-8-2-1',
    page: 'p.6-81',
    printed:
        'the ductility level (adequate / limited / less than limited)',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'use',
    clause: 'table 8-7',
    page: 'p.134',
    printed:
        "the building's use (residential / general / long-term loads) — it sets ψ_EI, α and γ_I",
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'storeys',
    clause: '8-7-1',
    page: 'p.134',
    printed:
        'the storeys with their loads',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'storeyRowsGap',
    clause: '8-7-1',
    page: 'p.134',
    printed:
        'a storey row with a number missing',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'regularInPlan',
    clause: '8-6-3-2',
    page: 'p.129',
    printed:
        'regularity in plan',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'regularInElevation',
    clause: '8-6-3-3',
    page: 'p.130',
    printed:
        'regularity in elevation',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'analysisPeriod',
    clause: '8-7-3-2-2',
    page: 'p.137',
    printed:
        'the period from the analysis',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'massRatio',
    clause: '8-4-2-6',
    page: 'p.126',
    printed:
        'the participating mass ratio',
    codeRefusal: false,
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'massRatioFloor',
    clause: '8-4-2-6',
    page: 'p.126',
    printed:
        'The period must come with a participating mass above 90 %',
  ),
  SeismicGateSpec(
    key: 'regularityMethod',
    clause: '8-7-3-2-1',
    page: 'p.136',
    printed:
        'The simplified method is permitted only for a building regular in both plans',
  ),
  SeismicGateSpec(
    key: 'zone',
    clause: '8-4-1-1',
    page: 'p.116',
    printed:
        'Seismic zones — table (8-2-a) and the map, figure (8-1) p.118',
    codeRefusal: false,
  ),
  SeismicGateSpec(
    key: 'responseFactor',
    clause: 'table 8-8',
    page: 'p.155',
    printed:
        'R for moment-resisting frames: 7.0 adequate · 5.0 limited',
    codeRefusal: false,
  ),
  SeismicGateSpec(
    key: 'flatSlab',
    clause: '6-8-2-3',
    page: 'p.6-86',
    printed:
        'A flat slab is not permitted inside a frame of adequate ductility',
  ),
  SeismicGateSpec(
    key: 'storeyHeight',
    clause: '8-b-2',
    page: 'p.156',
    printed: 'T1 = C_t H^0.75 needs a height at every storey',
    codeRefusal: false,
  ),
  SeismicGateSpec(
    key: 'periodHeight',
    clause: '8-b-2',
    page: 'p.156',
    printed:
        'Equation (B-1) for structures up to 60 m high',
  ),
  SeismicGateSpec(
    key: 'analysisPeriodCap',
    clause: '8-b-3',
    page: 'p.157',
    printed:
        'The period from an analysis may not exceed 1.2 × the (B-1) value',
  ),
  SeismicGateSpec(
    key: 'periodLimit',
    clause: '8-4-2-5',
    page: 'p.126',
    printed:
        "The spectrum's last equation ends at T ≤ 4 s",
  ),
  SeismicGateSpec(
    key: 'simplifiedMethod',
    clause: '8-7-3-2-1',
    page: 'p.136',
    printed:
        'T₁ ≤ 4T_C, or T₁ ≤ 2.0 s',
  ),
  SeismicGateSpec(
    key: 'thetaMissing',
    clause: '8-8-2-2',
    page: 'p.150',
    printed:
        'θ = P_tot d_r / (V_tot h) at every storey',
    codeRefusal: false,
  ),
  SeismicGateSpec(
    key: 'thetaNotPermitted',
    clause: '8-8-2-2',
    page: 'p.151',
    printed:
        'θ is not permitted to exceed 0.30',
  ),
  SeismicGateSpec(
    key: 'thetaPDelta',
    clause: '8-8-2-2',
    page: 'p.151',
    printed:
        'For 0.20 < θ ≤ 0.30 the analysis must be a (P-Δ) analysis',
    codeRefusal: false,
  ),
];

/// The spec a key names, or null where the key is not in the register. A null
/// is a programming error, not a state: the page and the run read the same
/// list, so a key that is not in it names nothing.
SeismicGateSpec? seismicGateSpecOf(String key) {
  for (final SeismicGateSpec s in seismicGateRegister) {
    if (s.key == key) return s;
  }
  return null;
}
