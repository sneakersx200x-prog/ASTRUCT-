// One span of a beam, through the deflection chain the deck already holds.
//
// The equations are not written twice. Eq 4-70 (effective inertia), 4-71 (the
// cracking moment), 4-72 (the continuous member), 4-73 (the creep factor),
// 4-74..4-79 (the limits), 4-77 (the instantaneous live part) and 4-80 (the
// part added after the finishes) live in ../slab/slab_deflection.dart, read off
// pp.4-61..4-64. This file assembles them for a beam span and returns every
// intermediate value, so a hand calculation can be checked against each step
// and not only against the last number.
//
// What this file adds to the assembly the old app carried:
//
// The section is no longer forced to be a rectangle. I_g and y_t are arguments
// with the rectangle as their default, so a T or an L comes in from the section
// properties of the I-Tsec work instead of being weighed as its web. The
// rectangle default is stated, not hidden: leave them out and the number is the
// web's, which is conservative for a T and wrong for an L.
//
// Nothing here has a default that a design needs: every load, every modulus and
// the sustained share of the live load are arguments. The two ways this goes
// wrong are a value the app made up and a value the app read off a quantity that
// looks like it - the live share of the factored load is not the fraction of the
// live load that is sustained, and a deflection computed on the first while
// meaning the second is wrong in a way only a test written for it catches.
import 'section_properties.dart';
import 'dart:math' as math;

import '../slab/slab_deflection.dart';

/// What one span of a beam needs, all of it supplied.
class BeamDeflectionInputs {
  const BeamDeflectionInputs({
    required this.widthMm,
    required this.depthMm,
    required this.effectiveDepthMm,
    required this.spanMm,
    required this.asMm2,
    required this.asDashMm2,
    required this.fcu,
    required this.fy,
    required this.eNmm2,
    required this.modularRatio,
    required this.wDeadKnm,
    required this.wLiveKnm,
    required this.sustainedLiveFraction,
    required this.zeta1,
    required this.zeta2,
    this.adjoiningAffected,
    required this.supportFactor,
    this.igMm4,
    this.ytMm,
    this.cantilever = false,
    required this.tensionFace,
  });

  /// The section. [asDashMm2] is the compression steel at the section the page
  /// names - mid-span for a span, the support for a cantilever - because Eq 4-73
  /// takes the compression ratio there and not at the section with the most
  /// tension steel.
  final double widthMm, depthMm, effectiveDepthMm, asMm2, asDashMm2;

  /// The span the limit is measured on and the length in the deflection
  /// expression. The page does not say clear, effective or centre to centre, so
  /// the caller passes one and says which; they are the same number here.
  final double spanMm;

  final double fcu, fy;

  /// The modulus of the concrete, N/mm2: a project value, supplied.
  final double eNmm2;

  /// n = E_s/E_c for the cracked-section analysis, which is a section analysis
  /// and not a code value.
  final double modularRatio;

  /// The service loads, unfactored, in kN/m.
  final double wDeadKnm, wLiveKnm;

  /// The share of the live load that is sustained. Not the live share of the
  /// factored load: that is a different quantity.
  final double sustainedLiveFraction;

  /// Whether the elements adjoining this beam are affected by its deflection:
  /// cl. 4-3-1-2 prints L/480 (Eq 4-78) where they are and L/240 (Eq 4-79)
  /// where they are not, p.4-63. **Null is "the project has not said"**, and it
  /// is not either answer: the engine took the stricter limb for every member,
  /// which is the defect this argument exists to end.
  final bool? adjoiningAffected;

  /// Eq 4-73's duration factor at the two times Eq 4-80 compares. The equation
  /// is written (alpha1 - alpha2), so alpha1 is the later of the two.
  final double zeta1, zeta2;

  /// The share of w L^4/(E I) the support condition gives: 5/384 simply
  /// supported at both ends, 1/384 fixed at both. **Not a code value** - it is
  /// structural analysis, and a screen that shows it says so.
  final double supportFactor;

  /// The gross second moment of area and the distance from the centroid to the
  /// tension fibre. Left null, the section is the rectangle b h^3/12 with
  /// y_t = h/2. A flanged section passes its own two numbers from the I-Tsec
  /// properties.
  final double? igMm4, ytMm;

  /// True for a cantilever, whose total is held to L/450 (Eq 4-75) and not to
  /// the L/250 of Eq 4-74.
  final bool cantilever;

  /// The face in tension at the section this deflection is checked at: the
  /// bottom for a span in sagging, the top for a cantilever. Required, and with
  /// no default: y_t is measured to this face, and on a flanged section the two
  /// answers differ by more than the depth of the flange.
  final TensionFace tensionFace;
}

/// Every number the calculation passed through, in the order it used them.
class BeamDeflection {
  const BeamDeflection({
    required this.igMm4,
    required this.ytMm,
    required this.icrMm4,
    required this.mCrKNm,
    required this.maDeadKNm,
    required this.maDeadLiveKNm,
    required this.ieDeadMm4,
    required this.ieDeadLiveMm4,
    required this.deltaDeadMm,
    required this.deltaDeadLiveMm,
    required this.deltaLiveMm,
    required this.deltaLiveSustainedMm,
    required this.deltaIncrementalMm,
    required this.alpha1,
    required this.alpha2,
    required this.totalCheck,
    required this.incrementalCheck,
  });

  final double igMm4, ytMm, icrMm4, mCrKNm;
  final double maDeadKNm, maDeadLiveKNm;
  final double ieDeadMm4, ieDeadLiveMm4;
  final double deltaDeadMm, deltaDeadLiveMm, deltaLiveMm;
  final double deltaLiveSustainedMm, deltaIncrementalMm;
  final double alpha1, alpha2;

  /// Eq 4-74's limit on the total deflection under dead plus live.
  final DeflectionCheck totalCheck;

  /// Eq 4-78's or Eq 4-79's limit on the part added after the finishes, or
  /// null while the project has not said which of the two applies.
  ///
  /// cl. 4-3-1-2 prints both (p.4-63): L/480 where the adjoining elements are
  /// affected by the deflection, L/240 where they are not. L/480 is the stricter
  /// of the two - 10.4 mm on a 5 m span against L/240's 20.8 - and the engine
  /// applied it to every member, which refused beams the project's own answer
  /// would have passed, on a question the project was never asked.
  final DeflectionCheck? incrementalCheck;

  /// True only when every limb was answered and held. An unanswered limb is not
  /// a pass.
  bool get passes => totalCheck.ok && (incrementalCheck?.ok ?? false);
}

/// The deflection of one span, computed from the equations and nothing else.
BeamDeflection beamDeflection(BeamDeflectionInputs i) {
  // Eq 4-71-a: the cracking moment, from I_g and the tension fibre.
  final ig = i.igMm4 ?? i.widthMm * math.pow(i.depthMm, 3) / 12;
  // A flanged section passes its own y_t, measured to the face the caller
  // named. The rectangle falls back to h/2, which is right because a rectangle
  // is symmetric - the fallback is not a guess, it is the same number from both
  // faces.
  if (i.igMm4 != null && i.ytMm == null) {
    throw ArgumentError(
      'a flanged section passed I_g without y_t: M_cr is measured to the face '
      'in tension, and that distance is not h/2 on a section whose centroid is '
      'not at mid-depth',
    );
  }
  final yt = i.ytMm ?? i.depthMm / 2;
  final mCrNmmValue = mCrNmm(fcu: i.fcu, fy: i.fy, igMm4: ig, ytMm: yt);
  final icr = crackedInertiaMm4(
    bMm: i.widthMm,
    dMm: i.effectiveDepthMm,
    asMm2: i.asMm2,
    modularRatio: i.modularRatio,
  );

  // The service moments, from the elastic span under each load. w in kN/m is
  // N/mm, so w L^2/8 is already N.mm.
  final maDeadNmm = i.wDeadKnm * i.spanMm * i.spanMm / 8;
  final maDeadLiveNmm = (i.wDeadKnm + i.wLiveKnm) * i.spanMm * i.spanMm / 8;

  // Eq 4-70: the effective inertia at each service moment.
  final ieDead = effectiveInertiaMm4(
    mCrNmmValue: mCrNmmValue,
    maNmm: maDeadNmm,
    igMm4: ig,
    icrMm4: icr,
  );
  final ieDeadLive = effectiveInertiaMm4(
    mCrNmmValue: mCrNmmValue,
    maNmm: maDeadLiveNmm,
    igMm4: ig,
    icrMm4: icr,
  );

  final deltaDead = elasticDeflectionMm(
    wKnm2: i.wDeadKnm,
    spanMm: i.spanMm,
    eNmm2: i.eNmm2,
    inertiaMm4: ieDead,
    factor: i.supportFactor,
  );
  final deltaDeadLive = elasticDeflectionMm(
    wKnm2: i.wDeadKnm + i.wLiveKnm,
    spanMm: i.spanMm,
    eNmm2: i.eNmm2,
    inertiaMm4: ieDeadLive,
    factor: i.supportFactor,
  );

  // Eq 4-77: the instantaneous part under live load.
  final deltaLive = instantLiveDeflectionMm(
    deadPlusLiveMm: deltaDeadLive,
    deadMm: deltaDead,
  );
  final deltaLiveSustained = deltaLive * i.sustainedLiveFraction;

  // Eq 4-73 at the two times, with the compression ratio at this section.
  final muDash = i.asDashMm2 / (i.widthMm * i.effectiveDepthMm);
  final alpha1 = creepFactor(zeta: i.zeta1, muDash: muDash);
  final alpha2 = creepFactor(zeta: i.zeta2, muDash: muDash);

  // Eq 4-80: the part added after the non-structural elements are in place.
  final deltaIncr = deltaIncrementalMm(
    deltaDeadMm: deltaDead,
    deltaLiveSustainedMm: deltaLiveSustained,
    deltaLiveMm: deltaLive,
    alpha1: alpha1,
    alpha2: alpha2,
  );

  return BeamDeflection(
    igMm4: ig,
    ytMm: yt,
    icrMm4: icr,
    mCrKNm: mCrNmmValue / 1e6,
    maDeadKNm: maDeadNmm / 1e6,
    maDeadLiveKNm: maDeadLiveNmm / 1e6,
    ieDeadMm4: ieDead,
    ieDeadLiveMm4: ieDeadLive,
    deltaDeadMm: deltaDead,
    deltaDeadLiveMm: deltaDeadLive,
    deltaLiveMm: deltaLive,
    deltaLiveSustainedMm: deltaLiveSustained,
    deltaIncrementalMm: deltaIncr,
    alpha1: alpha1,
    alpha2: alpha2,
    // The total is the instantaneous part PLUS the part added after the
    // finishes: comparing the instantaneous number alone against L/250 compared
    // a smaller number with the limit and passed easily. One function for the
    // slab and the beam.
    totalCheck: totalDeflectionCheck(
      deltaDeadLiveMm: deltaDeadLive,
      deltaIncrementalMm: deltaIncr,
      spanMm: i.spanMm,
      cantilever: i.cantilever,
    ),
    incrementalCheck: i.adjoiningAffected == null
        ? null
        : DeflectionCheck(
            deltaMm: deltaIncr,
            limit: i.adjoiningAffected!
                ? kLimitAfterFinishesAffected
                : kLimitAfterFinishesFree,
            spanMm: i.spanMm,
          ),
  );
}
