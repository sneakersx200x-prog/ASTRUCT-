// The starter pile cap, for tests only.
//
// It used to be a factory on PileCapInput with 30/400 written into it, so a cap
// designed from it carried the app's grades rather than a project's. The engine
// takes its grades from the caller now, and a fixed cap belongs to the tests
// that need one.

import 'package:astruct/crack_width.dart';
import 'package:astruct/ec_modulus.dart' as ec;
import 'package:astruct/pile_cap_engine.dart';

/// 5200 square, 1500 thick, nine piles, on the grades the tests name.
///
/// The exposure section is the sheet's own: the cap was checked against
/// w_kmax 0.20 mm, which is Table 4-12 section 2. The engine takes the section
/// from the caller now instead of assuming a limit, and a cap handed none is
/// refused by name - "the exposure section of this cap is not set" - so a
/// fixture without it is not the sheet's cap, it is a cap with no crack check,
/// and every number downstream of the steel moved with it.
PileCapInput samplePileCapInput({double fcu = 30, double fy = 400}) =>
    PileCapInput(
      fcu: fcu,
      fy: fy,
      maxAggregateMm: 20,
      crackSection: ExposureSection.second,
      // Ec, Eq [2-1]: the engine refuses the crack check without it rather
      // than assuming 4400 sqrt(f_cu), and a refused crack check leaves the
      // steel on minimum - 46 bars where the sheet has 75.
      ecMpa: ec.ecMpa(fcu),
      // The sheet's own service moment: its crack block takes Mu / 1.4. The
      // app refuses to derive that ratio and asks for the service moment
      // (PileCapInput.msXKnm), so the fixture hands it the sheet's number. The
      // parity below is with the sheet, not with a derivation the engine now
      // rejects on purpose.
      msXKnm: 6840 / 1.4,
      msYKnm: 6840 / 1.4,
    );
