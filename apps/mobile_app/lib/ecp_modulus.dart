// The modulus of elasticity of concrete, in one place.
//
// ECP 203/2025, cl. 2-3-3-1 «معايير المرونة», Eq.[2-1], p.2-23:
//
//     E_c = 4400 sqrt(f_cu)     N/mm2
//
// Read off p.2-23 at 400 dpi on 27 Dec 2026. The clause is 2-3-3-1, NOT 2-3-2-1:
// p.2-21 prints 2-3-2-1 as «مقاومة الضغط للخرسانة / المقاومة المميزة (رتبة
// الخرسانة)», compressive strength. Citing 2-3-2-1 for E_c points at the wrong
// clause, and a checker that only asks whether a number exists would pass it.
//
// This file exists because the same expression was written out twice, in
// portal_frame_engine.dart and portal_frame_influence.dart, with no citation,
// while beam_design.dart and crack_width.dart said the app had no source for it.
// It has one. Three copies of one equation are three chances for one of them to
// be fixed and the others not.

import 'dart:math' as math;

/// E_c in N/mm2, from f_cu in N/mm2. ECP 203/2025 cl. 2-3-3-1, Eq.[2-1].
double ecFromFcu(double fcuMpa) => 4400 * math.sqrt(fcuMpa);

/// E_c in kN/m2, from f_cu in N/mm2, for the frame solver, which works in kN and m.
double ecFromFcuKnPerM2(double fcuMpa) => ecFromFcu(fcuMpa) * 1000;
