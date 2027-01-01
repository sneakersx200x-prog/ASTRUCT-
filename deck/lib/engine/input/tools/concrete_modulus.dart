// The concrete's modulus of elasticity, from the code rather than from a form.
//
// Read at printed 2-23 (PDF 51), cl. 2-3-3-1 «معايير المرونة», Eq [2-1]:
//
//   E_c = 4400 sqrt(f_cu)   N/mm2
//
// The clause number was read three ways in this repository (2-3-3-1,
// 2-3-2-3-1, 2-3-2-3) because the page prints the parts in the reading order of
// the page and the page is right to left. A 600 dpi zoom of the two headings
// settles it: the section line prints four glyphs, ١ ٣ ٣ ٢ left to right, and
// the sub-heading line prints ١ ٣ ٣ ٢ then «معايير المرونة» - that is 2-3-3 and
// 2-3-3-1 read in the page's own direction. The number is cited with the page
// because the page is what a reader checks, and the words «معايير المرونة» are
// the part that cannot be misread.
//
// The app had no source for Ec at all: BeamDesignInputs.concreteModulusMpa was
// declared, never assigned by any screen, and the crack check of cl. 4-3-3
// refused to run without it - so no member's crack width has ever been
// computed. That is a wiring defect, not a missing input: the number is in the
// code and was never connected to it. A user told to "enter Ec" would be doing
// arithmetic the code already gives.
//
// One function, because a second copy is how two members end up with two
// moduli. A caller that has a measured Ec (a test result, a special concrete)
// may pass it in and the line then says which one was used.

import 'dart:math' as math;

import 'package:astruct/l10n/l10n.dart';

/// Eq [2-1] on printed 2-23 (PDF 51), cl. 2-3-3-1: E_c in N/mm2.
double ecMpaFromCode({required double fcu}) => 4400 * math.sqrt(fcu);

/// Where the number came from, in the words a reader checks it against.
/// The citation in the screen's language. The Arabic phrase is the page's own
/// sub-heading and it belongs in the Arabic sentence; in an English sentence it
/// is a script the reader is not in - and one Arabic word inside an English line
/// is exactly the leak the language guard is for.
const String kEcBasisEn = 'Eq [2-1], p.2-23 (PDF 51), 2-3-3-1';
const String kEcBasisAr = '\u2066Eq [2-1]\u2069, ص.⁦2-23⁩ \u2066(PDF 51)\u2069، «معايير المرونة» 2-3-3-1';
String get kEcBasis => isArabic ? kEcBasisAr : kEcBasisEn;

/// Ec for a design: the code's value unless the engineer measured one.
///
/// [measuredMpa] is the override. It is not a default and it is not required:
/// when it is absent the code's number is used and [basis] says so.
({double mpa, String basis}) ecFor({required double fcu, double? measuredMpa}) =>
    measuredMpa != null && measuredMpa > 0
    ? (mpa: measuredMpa, basis: 'measured, entered for this project')
    : (mpa: ecMpaFromCode(fcu: fcu), basis: kEcBasis);
