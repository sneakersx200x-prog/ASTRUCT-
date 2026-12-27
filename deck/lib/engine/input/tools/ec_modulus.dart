// E_c, for the one caller that still asks this file for it.
//
// This file used to carry a second copy of Eq [2-1] - its own `4400 sqrt(f_cu)`
// and its own citation string - beside `concrete_modulus.dart`. Two files, one
// equation, two citations is the same defect as two engines in one repository,
// one level down: the day one of them is corrected the other keeps printing the
// old number, and nothing fails.
//
// The implementation is `concrete_modulus.dart`, which carries the clause as it
// was read at 900 dpi with its printed page, the Arabic sub-heading «معايير
// المرونة», and the measured-value override. This file re-exports it and keeps
// the name its caller already uses, so there is one number and one citation.
import 'concrete_modulus.dart';

export 'concrete_modulus.dart'
    show ecMpaFromCode, ecFor, kEcBasis, kEcBasisEn, kEcBasisAr;

/// E_c in N/mm2, Eq [2-1], p.2-23 (PDF 51), cl. 2-3-3-1.
///
/// The same function as [ecMpaFromCode], under the name the slab deflection
/// was written against. A caller that needs the basis or the measured override
/// takes them from `concrete_modulus.dart` directly.
double ecMpa(double fcu) => ecMpaFromCode(fcu: fcu);

/// The citation for E_c, in the screen's language, unless the value was
/// measured for this project - in which case the clause is not its source and
/// the line says so.
String ecSourceLine({required bool overridden}) => overridden
    ? 'E_c is the project\'s own value: it overrides Eq [2-1] and is not that '
          'clause\'s number'
    : kEcBasis;
