// Every note in the design engines that cites a clause: a promise to the
// engineer reading the report that the clause was applied.
//
// `tested` notes are asserted by a test; the rest are debt, counted in
// specs/findings.md. A new clause-citing note that is not added here fails
// the harness, so a promise cannot be made silently.
//
// Rebuilt on the integration base after the Arabic-Indic digits became Latin:
// the digits are part of the sentence, the sentence is the hash, so a
// conversion moves every key that carried a page. The notes are the same
// notes - the count moved because three files gained one each when a clause
// written in Arabic-Indic digits became a clause the scanner can read.
//
// 425 -> 376 on 30 December, and the drop is a correction, not a loss. The
// scanner used to hash one Dart literal at a time, so a sentence wrapped over
// two literals was counted twice: the first fragment matched the clause
// pattern on its own page number (\b[0-9]-[0-9]-[0-9]) and became an entry of
// its own. Every one of the 48 that left was a fragment of a sentence that is
// still in the sources - the scanner now joins adjacent literals before it
// hashes, which is what Dart and the report do. The two hashes that had left
// the inventory on 48bc2771d (the shrinkage sentences) are the same defect
// seen from the other side. Nothing was dropped: 376 sentences, each one
// whole.
// 396, not 397: dead-text-two-getters deleted `SteelLimit.minSentence` and
// `FlatSlabInput.supportNote`, and the note the first one carried left the
// sources with it. The floor follows the sources down; it does not follow a
// deleted getter up.
const int kNoteCountFloor = 408;
const Set<String> kClauseNoteHashes = {
  // wall_engine.dart - the same row before t, L, H and rho are entered
  '6846a88fbab0',
  // stair_detailing.dart - 6-2-1-2-1 to 6-2-1-2-3, on the cantilever moment
  '009248a3b0c6',
  // wall_engine.dart - 6-8-3-3-3, p.6-91: the row before t and L are entered
  '11e0d1306b39',
  // ribbed_slab.dart - 6-2-2-3, p.6-15 \u00b7 case (ب)(1)
  '00de04e24a72',
  // wall_engine.dart - REVIEW: enter t, L and rho | 6-8-3-3-2, p.6-91
  '073bc5525345',
  // slab_clause_checks.dart - Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3
  '0d04105e2cf4',
  // footing_seismic.dart - Overturning at the footing, 8-8-2-4
  '0d7b37ee32e8',
  // corbel_engine.dart - A_h = 0.50 (A_s - A_n), Eq [4-53], over the upper two thirds
  '0e1f57131025',
  // slab_clause_checks.dart - 6-2-1-2-3 item 2, with 4-2-5-4-1 item ب
  '10aa4049c261',
  // combined_footing_rigidity.dart - K_r = E_c I_b/(E_soil b^3), Eq [6-60a]; 0.50 or more is rigid
  '12d4cd7b9706',
  // flat_slab.dart - 6-2-5-6, p.6-24: three rows of panels at least in both directions
  '1763c03d3bdb',
  // strut_and_tie_engine.dart - T_ud = A_s f_y/gamma_s, Eq [6-72], gamma_s = 1.15
  '198ed6a7853a',
  // pile_cap_engine.dart - cl 4-2-4-1 with the factor of 2.
  '1f3b77b4aa49',
  // flat_slab.dart - 6-2-5-2-d-1, p.6-19: not thinner than a quarter of the slab
  '28e8d6a2932e',
  // footing_seismic.dart - Sliding at the footing, 8-8-2-4
  '29225ee32d8e',
  // circular_column.dart - fewer than the six bars cl 6-5-5-w asks for a circular column
  '292c646aa4d8',
  // wall_engine.dart - cl 6-8-3-6, p.6-93: state MET.
  '2a13bdbc08f1',
  // stair_detailing.dart - 4-2-5-4-1 item ${isArabic ? 
  '3016049a0c51',
  // column_seismic_detail.dart - cl 6-8-2-2-3 (أ), p.6-84, reached from cl 6-8-2-3-2 (و), p.6-87
  '322ca6191cfa',
  // column_seismic_detail.dart - Adequate ductility - cl 6-8-2-3-2, p.6-87
  '325241c3183e',
  // circular_column.dart - the longitudinal steel over the gross area, floor 0.60 % (cl 6-4-7
  '34bf3dc3e6f7',
  // seismic_engine.dart - إطار متوسط — مطاولية محدودة 6-8-2-2
  '358ddf8bf254',
  // slab_thickness_path.dart - the span/depth ratio, cl. 6-2-1-3-2
  '3d96abeb4207',
  // wall_engine.dart - the horizontal bar and spacing under 6-8-3-3-2 (b)
  '3d9ba1064646',
  // wall_engine.dart - 6-8-3-3-2 (أ) and 6-5-2-2-2
  '43a8a699cac9',
  // beam_engine.dart - cl 6-8-2-2-2, pp.6-83 and 6-84
  '44bbada71862',
  // slab_engine.dart - the absolute minimum of cl. $clause, p $page
  '47896d94c367',
  // wind_special.dart - C_e k q, the outside only; the inside is added by 7-1-3
  '48d3c1c4c738',
  // footing_engine.dart - the columns have no stated ends: the end condition at each end, cl
  '48e8a8f1a2f6',
  // column_seismic_detail.dart - cl 6-8-2-3-2 (ج), p.6-87, Eq [6-62]
  '4a47282d70c4',
  // corbel_engine.dart - the code cites 3-2-4 for the minimum side steel and no such clause
  '4c639a937797',
  // wall_engine.dart - the vertical bar and spacing under 6-8-3-3-1 (b)
  '521decadb771',
  // footing_engine.dart - reduced area: B\' = B - 2e and L\' = L - 2e, the load carried on t
  '52826034eba5',
  // slab_clause_checks.dart - Bottom steel reaching the supports, long direction, item 5 of 6-2-
  '5756ec5df321',
  // wall_engine.dart - cl 6-8-3-7: $couplingBranchEn; $couplingDetailEn
  '5b60faab4d69',
  // joint_shear.dart - Q_ujh — clause 6-6-2، PDF p. 256
  '5bd6dfb52eb3',
  // slab_engine.dart - cl. 6-2-1-2-1 and the span/depth rule that set it
  '6463c7836a1a',
  // pile_cap_engine.dart - cl 7-3-3-1 floor against the clear spacing provided, and the spaci
  '66a75a63e3a7',
  // wall_engine.dart - REVIEW: enter t, L and rho | 6-5-2-2-1, p.6-61
  '69f1a91b38d9',
  // walls_engine.dart -  · والحائط متقال إنه مش جزء من النظام المقاوم للزلازل (6-8-1)، فال
  '6ccaaf020b35',
  // stair_engine.dart - span / 40, 6-2-1-2-1 on printed 6-9 — thicker than [6-6ب], deliber
  '6d508b2b4e6e',
  // wall_engine.dart - المجموعتين القطريتين (بند ج، ص.⁦6-94⁩)
  // wall_engine.dart - الجانبية أو تفاصيل تسمح بمفصل لدن · ج. كانات عرضية طبقا لـ6-8-2-2
  // strut_and_tie_engine.dart - F_c = f_cd A_c + A_s f_y/gamma_s, Eq [6-70], gamma_s = 1.3
  '6f57bcaaed8b',
  // footing_engine.dart - the resultant is outside the kern (6 ex/B + 6 ey/L > 1), so part o
  '723556e7163a',
  // column_seismic_detail.dart - cl 6-8-1-3 (unverified: no page read carries its heading)
  '7605e386e0dd',
  // ribbed_slab.dart - 6-2-2-3, p.6-15 \u00b7 case (ب)(2)
  '78e10061b8f1',
  // circular_column.dart - six bars or more, cl 6-5-5-w
  '7db4dd4ad120',
  // layout_engine.dart - cl. 4-3-1-3-2, p. 4-66: spans under 6 m
  '81357647ffb4',
  // slab_clause_checks.dart - Bottom steel reaching the supports, short direction, item 5 of 6-2
  '81628987bbb9',
  // stair_engine.dart - the slab minimum of 6-2-1-2-3 item 1
  '81b35d22e74e',
  // slab_clause_checks.dart - Welded mesh route, item 6 of 6-2-1-2-3
  '832d6f9a82f2',
  // stair_detailing.dart - one-way slab design on the landing span, 6-2-1-2-1 to 6-2-1-2-3
  '85894dd12aae',
  // layout_engine.dart - cl. 4-3-1-3-2, p. 4-66 (Eq 4-82) and cl. 6-2-1-3-2 (p.6-7), p. 6-7
  '8a33a4c09f57',
  // wall_engine.dart - الحالة: مش منطبق — الحائط جزء من النظام المقاوم للزلازل، والبند 6-
  // slab_clause_checks.dart - Smallest main bar diameter, item 8 of 6-2-1-2-3
  '8f452951a778',
  // wall_engine.dart - 6-4-4 to 6-4-6, Eqs 6-38 and 6-39
  '8f83e3fd3a8a',
  // wall_engine.dart - REVIEW: enter t and L | 6-8-3-3-2, p.6-91
  '99fa9efb6294',
  // water_section_engine.dart - transformed section, n = 10, Eq [4-87]
  '9e7104cf3fe9',
  // circular_column.dart - a quarter of the largest bar and not less than 8 mm (cl 6-5-5-h)
  '9ff442b44de2',
  // column_seismic_detail.dart - Limited ductility - cl 6-8-2-2-3, p.6-84
  'a54a4f1cd906',
  // schedule_engine.dart - cl 4-2-5-3-1: 1.00 x (Mu/Qu) + la = {0} mm against the larger of h
  'aa321e9fc0e9',
  // circular_column.dart - not more than 15 bar diameters and not more than 200 mm (cl 6-5-5-
  'aced3cd2f2b8',
  // slab_thickness_path.dart - Eq 4-82, cl. 4-3-1-3-2, its five readable conditions standing
  'add441892275',
  // slab_clause_checks.dart - Top mesh, short direction, item 9 of 6-2-1-2-3
  'b0ff8d8d55c0',
  // wind_special.dart - min(1 + 0.75 e, 1.20), 7-6-10
  'bb564a5a801a',
  // slab_engine.dart - }/${divisor.toStringAsFixed(0)}, cl. $clause, p $page
  'bcbadfd80f71',
  // wall_engine.dart - REVIEW: enter t, L and rho | 6-8-3-3-1, p.6-91
  'c4075a134aa0',
  // beam_design.dart - cl 6-8-2-2-2: no seismic stirrup limits were computed for this row
  'd462f377e19f',
  // slab_clause_checks.dart - Bar extension past the tension zone, item 2 of 6-2-1-2-3
  'd66fa6c472ae',
  // seismic_engine.dart - إطار عادي — من غير تفاصيل 6-8-2-2
  'db0c8b95b30b',
  // wind_special.dart - 7-6-6, p. 7-98: ${ci.label}
  'e25337b58fa2',
  // wind_special.dart - the distribution rule of 7-6-8, p. 7-100
  'e27bbc433559',
  // seismic_engine.dart - إطار خاص — مطاولية كافية 6-8-2-3
  'e8e2b1721665',
  // wall_engine.dart - نسبة البحر الخالص للسمك = $couplingRatio بين 2 و4 → يجوز 6-8-3-1 أ
  // wall_engine.dart - 6-8-3-7: $couplingBranchAr · $couplingDetailAr
  'eb2a91861b70',
  // flat_slab.dart - 6-2-5-6, p.6-24: the live load not over twice the dead load
  'f297427fde01',
  // slab_clause_checks.dart - Top mesh, long direction, item 9 of 6-2-1-2-3
  'f3e6f1671175',
  // stair_engine.dart - 0.2 As, item 7 of 6-2-1-2-3 on printed 6-7
  'fbe31f18c672',
  // flat_slab.dart - 6-2-5-6, p.6-24: the longer side over the shorter, 1.3 at most
  'fcaafe6f55f4',
  // The θ that was not computed: the run's own note and the step line it
  // prints, and the row's note on the page. The clause is the one the check
  // belongs to (8-8-2-2 pp.150-151), and the sentences are debt like the rest:
  // no test asserts the wording, only that θ is null and the forces stand.
  // The θ that was not computed: the run's note, the step line it prints, and
  // the clause tail of that line. The clause is the one the check belongs to
  // (8-8-2-2 pp.150-151); the sentences are debt like the rest - no test
  // asserts the wording, only that θ is null and the forces stand.
  '01a4fdfda796',
  // bar_schedules.dart: 6-2-1-3-4-أ, p.6-9 - the two-way slab clause
  '0127fe6d2f50',
  // ribbed_slab.dart: Table (4-10) p.4-65, cl. 4-3-1-3
  '227e4100d870',
  // slab_engine.dart: Slabs!M13; the comparison is cover against the greater of the dur...
  '339a80a1eaad',
  // walls_engine.dart: s gam_c static const gamS = 1.15; // γs static const sheetCoverMm...
  'c5c60573383d',
  // joint_shear.dart: بند 6-6-2 فقرة 6، ص.6-66، وشكل (30-6) ص.6-68
  'da62a004dc5d',
  // column_seismic_detail.dart: 6-1 item ي, pp.6-1 and 6-2 \u2066(6-1-7 is not printed)\u2069
  'fb55ef4c960a',
  // joint_shear.dart: clause 6-6-2، PDF p. 256 \u2066(نص صيغة Qju لسه مش عندي)\u2069
  'e2204f7122f2',
  // seismic_engine.dart: a_g المكتوبة مطابقة لجدول \u2066(8-2-a)\u2069 ص.⁦116⁩ للمحافظة دي.
  '0d50c77feee4',
  // slab_engine.dart: cov_s = MAX\u2066(durability, fire)\u2069, بند 2-4-4-3-2-1، جدول ...
  '7aa08d23ca15',
  // stair_detailing.dart: table 4-10 clause ب, Eq [4-81], printed 4-65 \u2066(PDF 145)\u2069
  '690f4cb57959',
  // stair_engine.dart: span / 35, 6-2-1-2-1 on printed 6-9 — thicker than [6-6ج] \u2066(...
  '16b92ca5b73b',
  // stair_engine.dart: span / 30 for a simply supported slab, 6-2-1-2-1 on printed 6-9 —...
  '2dd75433070f',
  // wall_clauses.dart: ج. كانات عرضية طبقا للبند 6-8-2-2-2 أو البند 6-8-2-2-2-1 حتى يتكو...
  '9f1ecb764073',
  // slab_yield_line.dart: Eq [6-10], the section resistance in the same direction
  '00793af4bd7b',
  // slab_detailing.dart: Positive steel cut next to a continuous edge · 6-2-1-3-4-ب
  'e1a53092780e',
  // shrinkage_steel.dart: Eq [6-61-b] asks for 0.3 f_ctr/f_y and the steel grade is not held
  'b9ae75992506',
  // shrinkage_steel.dart: 0.3 f_ctr/f_y of it, Eq [6-61-b] on p.6-76, {0} mm2 a metre
  '06515d0fe7a3',
  // aggregate_engine.dart: البند 2-3-4-4 له خمسة فروع ومفيش فيهم \u2066${member.labelAr}\u20...
  'e999644c0788',
  // beam_design.dart: not checked: no section was sized, so there is no section to chec...
  'c4a9d3bdc565',
  // beam_design.dart: not checked: no section was sized, so there is no loaded area to ...
  'f1712cabdb52',
  // beam_engine.dart: not checked: the unbraced lateral length is not held (cl 6-3-1-7,...
  'f8657270674d',
  // beam_engine.dart: $head | unbraced ${l.unbracedMm.toStringAsFixed(0)} mm against ${...
  '9778e008663e',
  // beam_engine.dart: not checked: ${kBeamSupportWidthMm.labelEn} (${kBeamSupportWidthM...
  'e5c874222e06',
  // beam_engine.dart: $head | ${b.reactionKN.toStringAsFixed(1)} kN against ${b.capacit...
  '643ad8435e57',
  // beam_engine.dart: REVIEW | torsion: the beam carries ${torsionKnm.toStringAsFixed(1...
  '9198ad18f912',
  // beam_engine.dart: NOT ENTERED | torsion: no torque is entered for this beam, so the...
  '933ad5fb97bc',
  // beam_engine.dart: cl 6-8-2-2-2: the beam is not stated as part of a seismic frame, ...
  'fed59d52f978',
  // beam_engine.dart: cl 6-8-2-2-2: not a seismic beam, so the critical-region spacing ...
  '12ab30fd80f8',
  // beam_engine.dart: cl 6-8-2-2-2: needs $missing, which the section did not hold. No ...
  '05844b94f9da',
  // beam_engine.dart: the beam is stated as seismic, but the frame ductility grade is n...
  'ca6a3b2f8981',
  // beam_engine.dart: the frame is detailed below limited ductility, so neither beam cl...
  '23a5903daeb2',
  // beam_engine.dart: cl 6-8-2-2-2 (ج), p.6-84 sets the design shear from the probable ...
  'a6fb63f7eb60',
  // beam_engine.dart: not applicable: this is a column rule, cl 6-8-2-2-3(a), p.6-84; i...
  'f9d7c88bbd68',
  // beam_engine.dart: \u2066cl\u2069 4-2-1-2-4-ج: ${mm2.toStringAsFixed(0)} \u2066mm2\u...
  'bcab6a09e5eb',
  // beam_engine.dart: REVIEW | flange: a width of ${flangeWidth.toStringAsFixed(0)} mm ...
  'a07bef5c2934',
  // beam_engine.dart: REVIEW | flange: a width of ${flangeWidth.toStringAsFixed(0)} mm ...
  'b6fca5eea2a5',
  // beam_engine.dart: REVIEW | flange: the width entered is ${flangeWidth.toStringAsFix...
  '92e9431884be',
  // beam_engine.dart: T${flangeSteelDiaMm.toStringAsFixed(0)} at 200 mm, transverse to ...
  '273bba9fd075',
  // beam_engine.dart: side bars per face: not computed - the tension steel area this cl...
  'c5d2749ea1a4',
  // beam_engine.dart: side bars per face: $sideBarsPerFace of T${sideBarDiaMm.toStringA...
  '78fc676f33f9',
  // beam_engine.dart: assumed: the unbraced length was not held, so the longest span ($...
  '574209048546',
  // beam_engine.dart: REVIEW | bearing: cl 4-2-4-1 needs the length the beam bears on, ...
  'b9208b06d445',
  // beam_engine.dart: REVIEW | bearing: the check ran on ${supportWidthMm.toStringAsFix...
  'e74cbf615c0a',
  // beam_engine.dart: REVIEW | the section cannot be reinforced: ${steelProvidedMm2.toS...
  '613d469cc21f',
  // deep_beam_engine.dart: \u2066the\u2069 \u2066floor\u2069 \u2066of\u2069 4-2-2-7-1-ك \u20...
  'e9a52e414dcb',
  // deep_beam_engine.dart: the 200 mm ceiling of 4-2-2-7-1-ك governs: the steel alone would ...
  '0babc70c6cf3',
  // deep_beam_engine.dart: \u2066q_u\u2069 = \u2066Q_u\u2069/\u2066(\u2066b\u2069 \u2066g\u2...
  'bdde737cad14',
  // deep_beam_engine.dart: Eq (4-29) times delta_dc = ${deltaDc.toStringAsFixed(3)}, capped ...
  'f67e6f0fc131',
  // deep_beam_engine.dart: q_su = q_u - q_cu\u2066(cracked)\u2069, Eq [4-56-هـ], with q_cu\u...
  '87913c636cd0',
  // deep_beam_engine.dart: the concrete alone carries it, so the steel is the minimum of 4-2...
  '3cd677fac2d5',
  // deep_beam_engine.dart: q_su = q_u - q_cu\u2066(cracked)\u2069, Eq [4-56-هـ], capped at 0...
  '9f76ad6518c8',
  // deep_beam_engine.dart: $gradeNote. The two numbers are the grades of page 2-15, the ones...
  'c969bf070d61',
  // deep_beam_engine.dart: $gradeNote. The two numbers are the grades of page 2-15, the ones...
  '4c234c87a9e9',
  // doubly_reinforced.dart: p.4-8: the moment ${muKnm.toStringAsFixed(2)} kN.m is under the s...
  '469b3e543e29',
  // doubly_reinforced.dart: p.4-8 [4-6], doubly reinforced \u2066(cl 4-2-1-2-د)\u2069: Mu,max...
  'f3d85e8fa461',
  // doubly_reinforced.dart: p.4-9 item 5: the compression steel provided is at least 10 per c...
  'c376f8070949',
  // doubly_reinforced.dart: p.4-9 item 5: the compression steel provided is at least 10 per c...
  'b731809a86b4',
  // panelled_beams.dart: q_u = ${qU.toStringAsFixed(2)} N/mm2 is above the ceiling q_umax ...
  'b296f9f5415b',
  // panelled_beams.dart: PRACTICE | lecture 2 slides 20-21: w = 1.4 b t gammaC + (area/spa...
  '3fce7e674358',
  // panelled_beams.dart: PRACTICE | lecture 2 slide 19: hangers = (0.1 to 0.2) As of the c...
  '738c2daf2265',
  // panelled_beams.dart: live $live kN/m2 is at or under the lecture 5.0 (slide 7), so the...
  '3c037608b4a5',
  // panelled_beams.dart: live $live kN/m2 is above the lecture 5.0 (slide 7), so the Grash...
  '4611e62a6e84',
  // panelled_beams.dart: the app elastic solution of $bays equal spans (three-moment equat...
  'c09c444be4e1',
  // panelled_math.dart: \u2066cl\u2069 4-2-1-2-4-ج \u2066p.4\u2069-10: ${mm2.toStringAsFi...
  'e4e07c46b3eb',
  // column_seismic_detail.dart: the effective stiffness of the seismic system is taken from the e...
  '2d16216fbaf0',
  // column_seismic_detail.dart: Nobody has said whether these columns are in a seismic frame, so ...
  'f8bb487b46d2',
  // column_seismic_detail.dart: Stated as not seismic: cl 6-8-2-2-3 and cl 6-8-2-3-2 do not apply...
  'bd5bc4198648',
  // column_seismic_detail.dart: The columns are stated as seismic and the frame ductility grade i...
  '5091e8b860c2',
  // column_seismic_detail.dart: The frame is detailed below limited ductility, so neither column ...
  'caef960b33b2',
  // column_seismic_detail.dart: s0 = ${_mm(s0.s0Mm)} mm, set by ${_governorInEnglish(s0.governedB...
  '04cb556e4173',
  // column_seismic_detail.dart: item (و) on p.6-87 sends the column\'s tie requirements to the cl...
  '05d834f46e74',
  // column_seismic_detail.dart: One row per requirement cl 6-8-2-2-3 sets on a column, with the n...
  'eedd9161bd93',
  // column_seismic_detail.dart: One row per requirement cl 6-8-2-3-2 sets on a column of an adequ...
  '639bc80a4055',
  // combined_footing_rigidity.dart: beta = (K_r b/(4 E_c I))^(1/4), Eq [6-60b]; under the limit is ri...
  '2639225bd91f',
  // combined_footing_rigidity.dart: flexible: 6-7-3-3 sends the footing to a stiffness model and name...
  'db9d6d3b7dfe',
  // footing_engine.dart: tension, assumed: there is no axial load to measure an eccentrici...
  '5d87e4dbe8f3',
  // footing_engine.dart: tension: the load falls outside the kern, so the dowel is in tens...
  '255a6bbe0f56',
  // footing_engine.dart: compression: the load falls inside the kern, so the dowel is in c...
  'b843d624fd5a',
  // footing_seismic.dart: the horizontal load (by stiffness, 8-7-3-2-3 p.137, with the tors...
  'c357c77468fc',
  // footing_seismic.dart: Sliding and overturning at the footing are computed on the horizo...
  '822ef6789415',
  // pile_cap_engine.dart: A pile is in uplift by {0} kN. cl. 6-7-5-1-3 requires top steel f...
  '8a6458d1a826',
  // pile_cap_engine.dart: cl 6-11-3-4 on printed p.6-107, Eq [6-69] and [6-71]: \u2066F_c =...
  'd0a32cba1ec5',
  // pile_cap_engine.dart: cl 6-11-4-2 on printed p.6-110, Eq [6-73] and [6-74]: \u2066F_cn ...
  '656d92d15ef0',
  // pile_cap_engine.dart: cl 6-11-4-2 on printed p.6-110: the same node clause over the pil...
  '51a277801c9c',
  // pile_cap_engine.dart: The least tensile steel of cl 6-7-1 item 2 (printed p.6-69) again...
  'efee171dec5b',
  // pile_cap_engine.dart: cl 6-7-1 item 5 (printed p.6-69): 400 mm or the smaller column di...
  'eeb5a9a9eb1c',
  // pile_cap_engine.dart: Section at {0} mm from the column face in X, carrying {1} kN of p...
  'ddcba80ac365',
  // pile_cap_from_model.dart: the cap is ${(geometry.lengthMm / 1000).toStringAsFixed(2)} x ${(...
  '6bf0c4cf85f5',
  // tie_beam_engine.dart: the section governs: the moment needs ${asFlex.toStringAsFixed(0)...
  'd6915c14d100',
  // frame_joint_checks.dart: الإطار معلن محدود المطاولة، والحاكم على أعمدة ده البند 6-8-2-2-3 ...
  '7be292378539',
  // frame_joint_checks.dart: The frame is declared of limited ductility, and what governs its ...
  '53d1d1c162a5',
  // portal_frame_engine.dart: the joint shear ${joint.qUjhKN.toStringAsFixed(1)} kN is over wha...
  '33335c87da76',
  // portal_frame_engine.dart: the joint is not confined by the 0.75 condition of 6-6-2 item 7, ...
  '0afac4a51ebd',
  // portal_frame_engine.dart: the cover is under 2 phi, 4-2-5-4-1: ${input.coverMm.toStringAsFi...
  '88ddb5a37881',
  // seismic_frame_geometry.dart: cl 6-8-2-1(b) p.6-81: needs the beam width, the beam depth and th...
  'be2932e02aab',
  // seismic_frame_geometry.dart: cl 6-8-2-1(b) p.6-81: the beam width {0} against {1}, the lesser ...
  'c81534400bb5',
  // seismic_frame_geometry.dart: cl 6-8-2-1(b) p.6-81: the beam width {0} against {1}, the lesser ...
  'bd65a78a93c8',
  // seismic_frame_geometry.dart: cl 6-8-2-1(a) p.6-81: the distance between the beam axis and the ...
  '6c033885cc86',
  // seismic_frame_geometry.dart: cl 6-8-2-1(a) p.6-81: needs the column dimension perpendicular to...
  '3fc0b82fc78d',
  // seismic_frame_geometry.dart: cl 6-8-2-1(a) p.6-81: the distance {0} against {1} = a quarter of...
  '594b43373f1f',
  // layout_engine.dart: cl 4-3-2 grants the exemption only where the finishes tolerate th...
  '1e493d16a0c4',
  // layout_engine.dart: Largest short span {0} m for a {1} mm solid slab at L/S = {2} and...
  '2a0d5ee3bd97',
  // layout_engine.dart: cl 4-3-1-3-1(b) prints "divide by Eq (4-81)", and the table is di...
  'ac7f659d6931',
  // combination_engine.dart: W = D + αL/1.20 + S/1.40 — α = ${alpha.toStringAsFixed(2)} (الزلز...
  'a6f88066a7f1',
  // combination_engine.dart: في حالة زلزالية بس نوع المنشأ مش مدخل، فـα مش معروف. α = 0٫25 سكن...
  '9cf3be1483f8',
  // combination_engine.dart: α = ${alpha!.toStringAsFixed(2)} من نوع المنشأ (203 ص.⁦3⁩-3) — ون...
  'e1664ba4040b',
  // combination_engine.dart: الرياح والزلزال مش في تركيبة واحدة (203 ص.⁦3-2⁩: «ولا يجوز الجمع ...
  '84f84149dfd6',
  // column_interaction.dart: steel ${pct.toStringAsFixed(2)}% over the ${maxPct.toStringAsFixe...
  '5f40503ff020',
  // water_section_engine.dart: f_ct = f_ct(N)+f_ct(M) <= f_ctr/(eta1 eta), Eq [4-88]; t_v = ${tv...
  'c2beff28a7c8',
  // quantity_board.dart: the sheet\'s beam cutting schedule is withheld (Bars!A38: clear s...
  '2a214869d85e',
  // steel_quantities.dart: Ld ${row.ldCodeMm.toStringAsFixed(0)} mm + 0.30 d at each end tha...
  'abc2b9177440',
  // bar_schedules.dart: span + 2 x 0.75 Ld; the long direction of a two-way panel, from b...
  'e5f30b9eccd0',
  // bar_schedules.dart: T${bar.toStringAsFixed(0)} @ ${spacing.toStringAsFixed(0)} mm fro...
  'f31ec787a880',
  // bar_schedules.dart: 4-2-5-3 item أ, printed 4-54: L_d + 0.30d = ${need.toStringAsFixe...
  'c35053996a0f',
  // bar_schedules.dart: Every bond length here is above the floor the same chapter sets f...
  '7b37d6cae702',
  // bar_schedules.dart: cl 6-7-2-2-5, Eq [6-59], p.6-70: the central band of the short si...
  'b6248338f77b',
  // bar_schedules.dart: cl 6-7-2-2-5, Eq [6-59], p.6-70: the central band of the other si...
  'd85e42c6aa92',
  // bar_schedules.dart: the engine\'s own dowel count and length: the thickness less the ...
  '0bd30742f487',
  // bar_schedules.dart: {0} phi {1} at each of the two ends, {2} bars in all, a splice 1....
  'eb4d92978e05',
  // bar_schedules.dart: phi {0} closed ties at {1} mm both ways, {2} up the {3} m height,...
  'a54af668e0a4',
  // schedule_engine.dart: ld under each row is the code length against what the bar has: cl...
  '4bde7adf0da1',
  // seismic_detailing.dart: ال300 مم اللي على شيت الكمرة بتاعة العمود في البند (أ) ص.⁦6-86⁩؛ ...
  '54a0c2195b0b',
  // seismic_detailing.dart: البند 6-8-2-1 بيربط \u2066R\u2069 بالالتزام باشتراطات \u2066$clau...
  'c2d22b3083ae',
  // seismic_detailing.dart: )} مطبق في البرنامج، فالالتزام مش موجود، واللي ماحققش 6-8-2-2 بيا...
  '606e46e43c1e',
  // seismic_engine.dart: قوى العنصر من الزلزال مش محسوبة هنا: الموديول بيطلع قوى الأدوار \...
  '95507fd589a0',
  // seismic_engine.dart: المبنى غير منتظم — الطريقة المبسطة مرفوضة بالنص، والبديل تحليل مر...
  'bd5022c686b1',
  // seismic_engine.dart: جدول \u2066(8-2-b)\u2069 ص.⁦119⁩ بيطبع أكتر من منطقة للمحافظة دي،...
  'cee5d0462615',
  // seismic_engine.dart: a_g المكتوبة هي الحاكمة، وجدول \u2066(8-2-a)\u2069 ص.⁦116⁩ بيطبع ...
  '8fd0335d4f6e',
  // seismic_engine.dart: جدول \u2066(8-2-b)\u2069 ص.⁦119⁩ بيطبع أكتر من منطقة للمحافظة دي،...
  'ce37817eb219',
  // seismic_engine.dart: Table (8-2-b) p.119 prints more than one zone for this governorat...
  '6a9ec9771d1d',
  // seismic_engine.dart: المنطقة \u2066${entry?.zone ?? "—"}\u2069 ← \u2066a_g\u2069 = ${_...
  '6a85ac12bed3',
  // seismic_engine.dart: \u2066T\u2069 = ${_n(t1, 3)} ث — الكود مابيديش معادلة بعد 4 ثواني...
  'b92e5e11acc1',
  // seismic_engine.dart: الموقع ساحلي (البحر المتوسط داخل 40 كم) — الكود بيطلب النوع (1) و...
  'c8670db7ea74',
  // seismic_engine.dart: A coastal site (the Mediterranean within 40 km) — the code asks f...
  '7d628d43cf23',
  // seismic_engine.dart: \u2066T\u2069₁ = ${_n(t1, 3)} ث > 4\u2066T_C\u2069 = ${_n(4 * fac...
  'b3821ccb6099',
  // seismic_engine.dart: λ = ${_n(lambda, 2)} — \u2066T\u2069₁ ${_n(t1, 4)} ث \u2066${lamb...
  '596582269bd3',
  // seismic_engine.dart: θ = ${_n(thetaMax, 3)} > 0.20 في الدور \u2066$thetaLevel\u2069 — ...
  '54c02a3ba6e4',
  // seismic_engine.dart: θ = ${_n(thetaMax, 3)} في نطاق 0.10–0.20 = كل قوى الزلزال مضروبة ...
  '4f9433d0e22e',
  // seismic_engine.dart: θ = ${_n(thetaMax, 3)} is in the 0.10–0.20 band, so every seismic...
  'c91dd4072565',
  // seismic_engine.dart: الحركة النسبية \u2066d_r\u2069 ν = ${_n(worstDrift * 1000, 2)} مم...
  '5141e6be746a',
  // seismic_engine.dart: The relative drift d_r ν = ${_n(worstDrift * 1000, 2)} mm at a st...
  '9ed209303c45',
  // seismic_engine.dart: الانقلاب: عزم القلب ${_n(otm, 1)} \u2066kN.m\u2069 مقابل مقاومة $...
  '46a46d35ca1d',
  // seismic_engine.dart: \u2066R\u2069 الأساس = \u2066max\u2069(0.60 × ${_n(r, 2)}, 1.0) =...
  'f79931d659c7',
  // seismic_engine.dart: The stability coefficient θ is not computed: no storey carries an...
  'ec22e725dd57',
  // seismic_engine.dart: θ is not computed - no d_r, and the second-order effects are not ...
  '8d5f5ed72d9d',
  // flat_slab.dart: 6-2-5-2-b, p.6-18: the larger of a twentieth of the panel, a fift...
  'f8066aca77d9',
  // flat_slab.dart: 6-2-5-2-d-2, p.6-19: a sixth of the panel each way from the colum...
  '2dcdea6d4f4e',
  // flat_slab.dart: 6-2-5-6, p.6-24: neighbouring panels within a tenth, and the grou...
  '8b7d71756820',
  // flat_slab.dart: 6-2-5-6, p.6-24: the bays that are not next to each other within ...
  'd7dab27ca1c1',
  // flat_slab.dart: 6-2-5-6, p.6-24: an edge bay may be shorter than an interior one ...
  'e741ebea9872',
  // flat_slab.dart: edge support: not a 6-2-5-6 condition (6-2-5-5-6, p.6-31, solid s...
  'a5bceab467b0',
  // flat_slab.dart: 6-2-5-5-6, p.6-31: an edge beam three slab thicknesses deep, or a...
  'd3a76fbbee9b',
  // flat_slab.dart: the approximate method of 6-2-5-5 is not allowed on this panel: $...
  '7d46dc900d03',
  // flat_slab.dart: table 6-5 divides the static moment, and the static moment is not...
  'bd263c5cf275',
  // flat_slab.dart: 6-2-5-2-e, p.6-19 takes the column strip as the drop panel\'s own...
  '6fbb2163d50d',
  // flat_slab.dart: 6-2-5-2-e, p.6-19: with a drop panel the column strip is the drop...
  '6df5f5d2a971',
  // flat_slab.dart: 6-2-5-2-e, p.6-19: with no drop panel the column strip is half th...
  'a86a9ff1f80f',
  // ribbed_slab.dart: The blocks are not effective statically (6-2-2-1 p.6-14), so the ...
  '5351781e5e92',
  // ribbed_slab.dart: The curtailment note in 6-2-2-4 is read: it sets a solid zone over the...
  '71872db693c7',
  // ribbed_slab.dart: The curtailment note in 6-2-2-4 is read: it sets a solid zone over the...
  '7bb4b89600ea',
  // ribbed_slab.dart: }), plus the development length of ${ld.toStringAsFixed(0)} mm an...
  '078c04b3b91d',
  // ribbed_slab.dart: the design span is the effective span of 6-2-1-1-1, ${(effectiveS...
  'a78371184b72',
  // ribbed_slab.dart: CODE | 6-2-2-2 pp.6-14, 6-15: with a live load of 3 kN/m² or less...
  'a4de0306f1e5',
  // ribbed_slab.dart: the section is not enough: ${stressNmm2.toStringAsFixed(3)} N/mm2...
  'a82ba694c83a',
  // ribbed_slab.dart: flexure: the app\'s flexureAs at b = rib width; minimum: 6-2-1-2-...
  '4291fda81d54',
  // ribbed_slab.dart: 6-2-1-1-1 p.6-3: the greater of the clear span plus the slab thic...
  'dd525b17437b',
  // ribbed_slab.dart: topping: the app flexureAs on a one-metre strip spanning the clea...
  '8acc2a9f63d4',
  // ribbed_slab.dart: the bay is ${bayRatio.toStringAsFixed(2)}:1, so 6-2-1-2 p.6-4 mak...
  '53811c6cc7f2',
  // ribbed_slab.dart: the bay is two-way by 6-2-1-2 p.6-4, so the panel carries ribs in...
  'bdff99383538',
  // ribbed_slab.dart: $f. The panel is refused rather than designed: the dimensions of ...
  '098f7682c00b',
  // ribbed_slab.dart: The bearing is ${bearingMm!.toStringAsFixed(0)} mm. 6-2-2-4 p.6-1...
  'f801d452471d',
  // ribbed_slab.dart: 6-2-2-2 pp.6-14 and 6-15 is the ONE-WAY ribbed slab: its transver...
  '9cc693ee3e46',
  // slab_clause_checks.dart: item 2 read from PDF 198 (specs/findings.md #34); the lap length ...
  '157120a563ef',
  // slab_clause_checks.dart: السيخ بيمتد ${_mm(extensionBeyondTensionZoneMm)} مم بعد نهاية منط...
  '638106d094d0',
  // slab_clause_checks.dart: السيخ بيمتد ${_mm(extensionBeyondTensionZoneMm)} مم بعد نهاية منط...
  '8ffa2b7c073c',
  // slab_concentrated_load.dart: b1/a1 = ${ratio.toStringAsFixed(2)}, above 1.5: cl. 6-2-1-5-2 sen...
  'f4a637fce700',
  // slab_concentrated_load.dart: a line load on a two-way panel is cl. 6-2-1-5-1, p.6-11, which is...
  '079fc10db2d4',
  // slab_deflection.dart: E_c = {0} N/mm2, the code value 4400 sqrt(fcu): Eq 2-1, cl. 2-3-3...
  'ff0f374b74a8',
  // slab_detailing.dart: cl. 6-2-1-3-4-أ, p.6-9: not more than 200 mm between the main bar...
  '30e111d9cd0d',
  // slab_detailing.dart: cl. 6-2-1-3-4-أ, p.6-9: at least 5 bars per metre. The same limit...
  'c68363140d21',
  // slab_detailing.dart: cl. 6-2-1-3-4-أ, p.6-9: the secondary direction is at least a qua...
  'dfa01948add4',
  // slab_engine.dart: لوح اتجاهين | two-way panel \u2066(L/S < 2)\u2069: outside this m...
  '575d56e2591b',
  // slab_engine.dart: Slabs!I19; sl_k = Tables!C22, rho_s = Loads!C19; cl 6-2-1-2-3 ite...
  '809449178891',
  // slab_engine.dart: Inputs!C1886; cl 2-4-4-3-2-1, Table 2-25, pp 2-38 and 2-39. The p...
  'bd4e1297384b',
  // slab_panels_for_model.dart: the slabs are $name, slab.type = $slabKind: the solid-slab engine...
  'cea7e0e1acfa',
  // slab_thickness_path.dart: the span/depth minimum, cl. 6-2-1-3-2, which holds بأية حال; Eq 4...
  '63a6a470e201',
  // slab_thickness_path.dart: Provisional: the stiffness conditions of 6-2-1-2-1 and 6-2-1-2-2 ...
  '8628e8bd1ef7',
  // slab_thickness_path.dart: t = $t mm by Eq 4-82 (cl. $clauseRef, p $clausePage), its five re...
  '1e98901b03ce',
  // slab_thickness_path.dart: t = $t mm by the span/depth ratio (cl. $clauseRef, p $clausePage)...
  '17331fb0032b',
  // slab_top_mesh.dart: شبكة علوية بند 9 (ص.⁦6⁩-7): مطلوب ${_f(requiredMm2PerM)} مم²/م — ...
  '40d0378de3b7',
  // slab_two_way.dart: CODE-VERIFIED: plate coefficients ECP 203-2025 Table 6-1, cl 6-3-...
  'd4ce8707e5b8',
  // stair_deflection.dart: delta {0} against {1} (L/{2}, Eq [{3}]). The terms: w = {4} dead ...
  'bcea29282b7a',
  // stair_detailing.dart: As from the cantilever moment w L^2/2 on the slab clauses, 6-2-1-...
  '1eb9e4e6a149',
  // stair_detailing.dart: distribution steel: ${d.distributionGoverns} governs at ${(1000 /...
  '5658f0a68d53',
  // stair_detailing.dart: minimum steel, 6-2-1-3 item 6: the section needs it even where th...
  'e38524c2b311',
  // stair_detailing.dart: 6-2-1-2-3 item 4 on printed 6-7 (PDF 198): the greatest spacing o...
  '538c3a5b099c',
  // stair_detailing.dart: SEISMIC: the stair is not checked for seismic action. ECP 6-8-1-1...
  '6396393abac1',
  // stair_detailing.dart: As from the one-way slab design, 6-2-1-2-1 to 6-2-1-2-3; anchorag...
  '8093723d34c0',
  // stair_detailing.dart: cl. 4-2-1-2-1, Eq [4-1] on printed 4-4 (PDF 84): M_u = (A_s f_y /...
  '3a048208b15c',
  // stair_detailing.dart: 6-2-1-2-3 item 1 on printed 6-6 and 6-7 (PDF 197, 198) for the mi...
  '9f127f5ed4a0',
  // stair_detailing.dart: 6-2-1-2-3 item 5 on printed 6-7 (PDF 198): the area of the bottom...
  'f94cb8d2ae2b',
  // stair_detailing.dart: this app: the top steel over the support is taken as a third of t...
  '9505d7766e3e',
  // stair_detailing.dart: 6-2-1-2-3 item 7 on printed 6-7 (PDF 198): not less than a fifth ...
  '9beb0ae1d3f9',
  // stair_detailing.dart: ${(minPct * 100).toStringAsFixed(3)}% b t_av, item 1 of 6-2-1-2-3...
  'cf1f4e980596',
  // stair_detailing.dart: NOT CALCULATED the steel grade f_y is not in the project, and tab...
  'b3d9adec10ec',
  // stair_detailing.dart: table 4-10 on printed 4-65 (PDF 145), read on the total depth; Eq...
  'c74181b48ef0',
  // stair_detailing.dart: NOT CALCULATED {0}, so table 4-10 does not exempt this member and...
  '89e322d14634',
  // stair_detailing.dart: مش محسوب — {0}، فجدول 4-10 مش بيعفي العنصر ده والبند 4-3-1-3-1 بي...
  '0b2f8d2a83cc',
  // stair_detailing.dart: table 4-10 on printed 4-65 (PDF 145); cl. 4-3-1-3-1 on printed 4-...
  'd7dc307659d7',
  // stair_detailing.dart: {0} {1}, so table 4-10 does not exempt this member and cl. 4-3-1-...
  '2c8c89f3e676',
  // stair_detailing.dart: {0} — {1}، فجدول 4-10 مش بيعفي العنصر ده والبند 4-3-1-3-1 بيتحسب....
  '3cf3fe1a28f6',
  // stair_detailing.dart: table 4-10 on printed 4-65 (PDF 145); cl. 4-3-1-3-1 on printed 4-...
  '04f85c4a3ba1',
  // stair_detailing.dart: 4-3-2 (printed 4-66 to 4-70): Eq [4-83] w_k, Eq [4-84] s_rm, Eq [...
  '56202a9c9fb8',
  // stair_detailing.dart: مش محسوب — قطاع التعرض من جدول 4-11 (ص.4-68) مش مذكور للسلم ده، و...
  'df198525a0ec',
  // stair_detailing.dart: {0} — {1} مقابل {9} = {2} (القطاع {3} من جدول 4-11، ص.4-68)، على ...
  'bc601e9e1f2d',
  // stair_shear.dart: Shear is taken on the flight\'s inclined axis, with the effective...
  '32f4b0ea1be2',
  // stair_shear.dart: القص بيتحسب على محور الرحلة المايل، والعمق الفعال بيتقاس عمودي عل...
  'f88acf262294',
  // stair_shear.dart: a waist of {0} mm would pass - the concrete carries the shear in ...
  'a5f93d8b8ce8',
  // stair_shear.dart: سماكة {0} mm كانت هتعدي — الخرسانة هي اللي شايلة القص في البلاطة ...
  'e1de4564d6fa',
  // stair_shear.dart: {0} q_u = {1} N/mm2 against q_cu = {2} N/mm2 (0.16 sqrt(f_cu/gamm...
  'cde3c9461ca8',
  // stair_shear.dart: {0} — q_u = {1} N/mm2 مقابل q_cu = {2} N/mm2 \u2066(0.16 جذر(f_cu...
  '8bd1620bd277',
  // stair_takeoff.dart: bond length ${bond.toStringAsFixed(0)} mm for T${diameterMm.toStr...
  '42a1dd4e6392',
  // strut_and_tie_engine.dart: F_cn = A_cn f_cd, Eq [6-73]; beta_n = ${input.nodeType.betaNFor(t...
  '2cd3abc85a4f',
  // torsion_engine.dart: Table (4-5) on printed p.4-45, under cl 4-2-3-3, prints 0.06 sqrt...
  '07cf47bbcc9e',
  // torsion_engine.dart: the floor A_str/s >= (1/6)(b/f_yst). The expression is the workbo...
  '21fdc1cda14a',
  // wall_engine.dart: OK ${(asProvided / asMax * 4).toStringAsFixed(2)} of 4 % (6-5-2-2...
  '99636a5c6d0a',
  // wall_engine.dart: FAIL ${_n(asProvided)} > ${_n(asMax)} mm2 — ${(asProvided / ac! *...
  '95988e40a2ac',
  // wall_engine.dart: } ${_n(asProvided!)} vs ${_n(seismic.verticalSeismicMm2)} \u2066m...
  '02fe81912ba3',
  // wall_engine.dart: }), 6-8-3-3-1 asks 0.25 % = ${_n(seismic.verticalSeismicMm2)} mm2...
  'ad4d03a58b6f',
  // wall_engine.dart: REVIEW: enter the vertical bar diameter and spacing (mm) - 6-8-3-...
  'f60040bbe7ec',
  // wall_engine.dart: } bar ${_n(vBar)} mm, spacing ${_n(vSpace)} mm - 6-8-3-3-1, p.6-9...
  '050ca7dcc7dc',
  // wall_engine.dart: As,h >= ${_n(seismic.horizontalRequiredMm2)} mm2 - $governs gover...
  '26ef3e19a740',
  // wall_engine.dart: REVIEW: enter the horizontal bar diameter and spacing (mm) - 6-8-...
  'b649e2ba0ee7',
  // wall_engine.dart: } bar ${_n(hBar)} mm, spacing ${_n(hSpace)} mm - 6-8-3-3-2, p.6-9...
  '5cd0a2354cff',
  // wall_engine.dart: not required: the vertical distributed steel is ${(asProvided! / ...
  'f6c3e959862d',
  // wall_engine.dart: }, crossing the wall thickness at >= ${seismic.tiePointsPerM2} po...
  '6203baeec7a1',
  // wall_engine.dart: OK the distributed steel alone is ${_n(asProvided)} mm2, over the...
  '9d70592fe068',
  // wall_engine.dart: REVIEW: the distributed steel is ${_n(asProvided)} mm2 of the ${_...
  '7d37ff69ef5b',
  // wall_engine.dart: } distributed ${_n(asProvided)} + the two ends ${_n(endSteelMm2)}...
  'b8ec003280d6',
  // wall_engine.dart: FIELD MISSING: the end bars - ${_n(insideMm2)} mm2 at each end in...
  '946031049c94',
  // wall_engine.dart: } ${_n(perEnd)} mm2 at each end against ${_n(insideMm2)} mm2 insi...
  'a2f14a282646',
  // wall_engine.dart: NO SHEAR ENTERED: this wall is not designed for shear. 6-8-3-5 / ...
  '39c4f6974657',
  // wall_engine.dart: } ${demand.toStringAsFixed(2)} vs ${capacity.toStringAsFixed(2)} ...
  '8224ba5c71f2',
  // wall_engine.dart: FAIL Mcap ${_n(mCap)} < Md ${_n(md)} kN·m (6-4-4; the design mome...
  '9f5b0f0de2cd',
  // wall_engine.dart: entered by the engineer, and it governs over the analysis\'s shar...
  '8fb6f6e93a61',
  // wall_engine.dart: the wall\'s share of the shear at storey {0} - the forces at and ...
  '088abeb19413',
  // wall_engine.dart: cl 6-8-3-6, p.6-93: state NOT APPLICABLE - the wall was taken as ...
  '4d73dc3a1c16',
  // wall_engine.dart: cl 6-8-3-6, p.6-93: state UNDETERMINED - nobody has said whether ...
  'df7252fdf2bb',
  // wall_engine.dart: cl 6-8-3-6, p.6-93: state NOT VERIFIED - the wall was stated as o...
  'bdac885ef46a',
  // wall_engine.dart: }; ties per 6-8-2-2-3 and the bars run into the wall by the tensi...
  '3c5c6f13ec8b',
  // wall_engine.dart: } · وكانات كل مجموعة طبقا للبند 6-8-2-2-3 والأسياخ تمتد جوه الحائ...
  '261caed74ed8',
  // wall_engine.dart: } on Ac: the larger of 0.30 % (fy 240) or 0.25 % (fy 350 and up) ...
  '01d97087e4f9',
  // wall_engine.dart: the horizontal area over both faces against the larger of 6-5-2-2...
  'c25cee11761c',
  // walls_engine.dart: بند 6-8-3-2 مش واجب: الحائط متقال إنه مش جزء من النظام الإنشائي ا...
  '3b289efb3f59',
  // walls_engine.dart: بند 6-8-3-2 مش محسوب: محتاج الارتفاع الصافي للدور hu، والارتفاع ا...
  'f054c65c4ff8',
  // walls_engine.dart: بند 6-8-3-2 مأخوذ كبديل: محدش قال إن الحائط جزء من النظام الزلزال...
  'eebbd65b9d4a',
  // walls_engine.dart: بند 6-8-3-2 واجب: الحائط جزء من النظام الزلزالي، فسمك المنطقة الح...
  'a82828d3d07a',
  // walls_engine.dart: 6-8-3-3-1 (أ) p.6-91: الرأسي الموزع الكلي على الوشين ≥ 0٫25٪ من ا...
  '7a24cfcc18a1',
  // walls_engine.dart: محتاج: قطر الأسياخ الرأسية وتباعدها (مم) — 6-8-3-3-1 (ب) p.6-91: ...
  '944897e8d961',
  // walls_engine.dart: 6-8-3-3-1 (ب) \u2066p.6\u2069-91: القطر ${fmt(vb, 0)} مم ${m.vert...
  'e1a5971b7bd8',
  // walls_engine.dart: 6-8-3-3-2 (أ) \u2066p.6\u2069-91: الأفقي الموزع الكلي ≥ 0٫25٪ من ...
  'd994e0ac56e8',
  // walls_engine.dart: محتاج: قطر الأسياخ الأفقية وتباعدها (مم) — 6-8-3-3-2 (ب) p.6-91: ...
  '37db7c864c77',
  // walls_engine.dart: 6-8-3-3-2 (ب) \u2066p.6\u2069-91: القطر ${fmt(hb, 0)} مم ${m.hori...
  'e38fa446aac3',
  // walls_engine.dart: 6-8-3-3-2 (ج) p.6-91: كانتات الحباية مش واجبة — شرطها إن الرأسي ا...
  '2d872f7154c0',
  // walls_engine.dart: 6-8-3-3-2 (ج) \u2066p.6\u2069-91: واجبة — الرأسي الموزع ${fmt(rho...
  '3e0f0b23dd23',
  // wind_engine.dart: table (7-1) prints V against a site, and clause 7-4-2 gives a loc...
  'a665b9bce7dd',
  // wind_engine.dart: the mean level of the top storey, 7-5-5-a: ${mean.toStringAsFixed...
  'd4686a57f925',
  // wind_engine.dart: clause 7-5-5 reads the internal coefficient at the mean level of ...
  '26353b0cf818',
  // wind_special.dart: Clause 7-6-5 says in words that this force is taken into account ...
  '2d31bf381e31',
  // wind_special.dart: Clause 7-6-9 says to take the forces together or each on its own ...
  'ceb0e8cf679b',
  // circular_column.dart: lambda_D ${lambdaD.toStringAsFixed(1)} is past the short-column l...
  '7b937dcff402',
  // column_checks.dart: The effective length is read at the joint: alpha {0} at the top a...
  'fca0ac46ceaf',
  // footing_seismic.dart: the toe pressure is not computed for the lifted case: cl 6-7-2-1,...
  '56545f6af8b8',
  // seismic_engine.dart: Overturning and sliding are computed on 0.90D alone: the vertical...
  'd2de3d30bb30',
  // seismic_engine.dart: الانقلاب والانزلاق مش محسوبين: بعد المسقط في اتجاه القوة \u2066(B...
  '582eee1d3f4f',
  // seismic_engine.dart: Overturning and sliding are not computed: the plan dimension in t...
  '08a18a3778d4',
  // seismic_engine.dart: Overturning: the moment ${_n(otm, 1)} kN·m against a resistance o...
  'c9e94977dc6f',
  // seismic_engine.dart: الانزلاق: قوة أفقية ${_n(sliding, 1)} \u2066kN\u2069 مقابل احتكاك...
  '72fb4c31a694',
  // seismic_engine.dart: Sliding: the horizontal force ${_n(sliding, 1)} kN against a fric...
  'd6617c1d8544',
  // slab_deflection.dart: the short direction carries {0} of the panel load - alpha of tabl...
  '20929aacb68f',
  // beam_engine.dart: the torsion spacing ${torsionSpacing.toStringAsFixed(0)} mm gover...
  'fc694cfecd37',
  // beam_engine.dart: minimum shear reinforcement at the maximum spacing, $cap mm (cl 4...
  '16aeefdc6217',
  // beam_engine.dart: the shear asks ${asked.toStringAsFixed(0)} mm and that governs, i...
  '469e2604a6fd',
  // beam_engine.dart: the shear asks ${asked.toStringAsFixed(0)} mm, and the $cap mm ma...
  '58cd1806d885',
  // panelled_beams.dart: cl. 7-3-3-1 has no clear spacing without the nominal maximum aggr...
  'c2444c4e8700',
  // schedule_engine.dart: the top bars are not counted into layers: the nominal maximum agg...
  '7ecd5b92cdc3',
  // slab_clause_checks.dart: the same 200 mm is item 4 of 6-2-1-2-3, p.6-7, for a solid slab
  'a3c94c9fba3d',
  // slab_clause_checks.dart: Largest main-bar spacing in the moment regions, item a of 6-2-1-3-4
  '510662036ae9',
  // slab_clause_checks.dart: Secondary steel against the main direction, item a of 6-2-1-3-4
  'a8c6ff1d47ae',
  // slab_clause_checks.dart: Bars per metre in the moment regions, item a of 6-2-1-3-4
  '1e65103130dc',
  // slab_clause_checks.dart: } runs ${_mm(extensionBeyondTensionZoneMm)} mm past the end of it...
  '9959c23b2f76',
  // slab_clause_checks.dart: } runs ${_mm(extensionBeyondTensionZoneMm)} mm past the end of it...
  '480b889af124',
  // slab_schedule.dart: 6-2-1-2-3 item 2, p.6-7, with the lap of 6-2-5-4
  'c8e0845d5b66',
  // wall_engine.dart: The seismic floor of 6-8-3-3-1 (أ) is ${_n(seismic.verticalSeismi...
  '5a363a20eb83',
  // wall_engine.dart: · the seismic floor of 6-8-3-3-1 is {0} mm2 and 6-5 is above it a...
  'c0f47ad5e733',
  // wall_engine.dart: ${_n(asDetailedMm2 + (endSteelOutMm2 ?? 0))} mm2 of vertical stee...
  '07073f47375c',
  // wall_engine.dart: ${_n(asDetailedMm2 + (endSteelOutMm2 ?? 0))} mm2 of vertical stee...
  '14dc22327b74',
  // walls_engine.dart: REVIEW: 6-8-3-3-3 (أ) ص.٦-٩١ بيطلب تركيز تسليح رأسي عند كل نهاية ...
  'aeab70dcdd51',
  // walls_engine.dart: cl 6-8-3-3-3 (d), p.6-91: the concentrated vertical bars are tied...
  '0b75dbfbaf16',
  // wall_engine.dart: cl 6-8-3-3-3 (a) puts concentrated steel at the intersections and...
  '9dc551638623',
  // wall_engine.dart: every joint on this wall is an end of a wall, so 6-8-3-3-3 (c) st...
  'e985a5b06485',
  // wall_engine.dart: cl 6-8-3-3-3 (أ) puts concentrated steel at the intersections and...
  '7625a96150a5',
  // wall_engine.dart: every joint on this wall is an end of a wall, so 6-8-3-3-3 (ج) st...
  '041a0e0bc611',
  // wall_engine.dart: 0.40 % floor, 6-5-2-2-1 alone
  'a782272b1c1b',
  // wall_engine.dart: , where the wall that ends carries the steel of 6-8-3-3-3 (ج) at ...
  '6ced26344ae4',
  // wall_engine.dart: clear span / total depth = {0} >= 4, so the beam satisfies 6-8-2-3-1
  '8bb5c2bda6ca',
  // wall_engine.dart: clear span / total depth = {0} is between 2 and 4, so the beam ma...
  '22aa5e239eee',
  // footing_seismic.dart: Sliding and overturning at the footing are not computed: the row ...
  '03c73334e20a',
  // ribbed_slab.dart: the clear gap between the rib\'s bars is checked against the bar\...
  '39797c2881e4',
  // column_engine.dart: bracing not stated in direction {0}: say whether the building is ...
  'c7760fbd17a9',
  // column_engine.dart: bracing not stated in directions {0} and {1}: say whether the bui...
  '0605269b20e2',
  // column_engine.dart: braced in {0}: the five conditions of cl 6-4-2, p.6-41 are not co...
  'a92e2b7af38e',
  // column_engine.dart: braced in {0} and {1}: the five conditions of cl 6-4-2, p.6-41 ar...
  '24c21b259ab5',
  // effective_length.dart: The bracing in {0} is stated braced, and the five conditions of c...
  '1cb441b212ef',
  // effective_length.dart: The bracing in {0} and {1} is stated braced, and the five conditi...
  '3b02294435e3',
  // slab_deflection_check.dart: the deflection of this panel is not calculated: the span/depth ru...
  '6b1df201d430',
  // column_checks.dart: Longitudinal steel against the spacing ceiling, 6-4-7 item ب
  '9b9eec7addea',
  // portal_frame_engine.dart: the column is ${input.columnDepthMm.toStringAsFixed(0)} mm along ...
  'd41e6caaa510',
  // beam_checks.dart: البند 6-8-2-3-1 مكتوب لكمرة في إطار مفصّل لمطاوعة كافية، والكمرة ...
  '42fb0e5b4153',
  // beam_checks.dart: clause 6-8-2-3-1 is written for a beam in a frame detailed for ad...
  '4084423cecba',
  // beam_checks.dart: cl 4-2-4-1: not checked, the support width is not entered
  '64bd10d46728',
  // beam_checks.dart: cl 4-2-4-1: the reaction at the support against the concrete bear...
  '1082507b6795',
  // beam_checks.dart: cl 4-2-4-1: the reaction at the support against the concrete bear...
  '8b598e6662e9',
  // beam_checks.dart: cl 6-3-1-7: not checked, the unbraced lateral length is not held
  'a6f3fea245b2',
  // beam_checks.dart: cl 6-3-1-7: the unbraced length of the compression zone against t...
  'bb0a20f56ccb',
  // beam_deflection_for_line.dart: الجزء المضاف بعد التشطيبات: {8} مم، وحدّه لسه مش متحدد: البند 4-3...
  '412290dc07e4',
  // beam_deflection_for_line.dart: the part added after the finishes: {8} mm, and its limit is not c...
  '0d06f0c79996',
  // bar_schedules.dart: a LAP splice at each casting joint, two laps a bar: 1.3 L_d from ...
  '4879517ae473',
  // bar_schedules.dart: } it requires a face; two laps a bar at the casting joints, 1.3 L...
  '6f5c068706a9',
  // slab_clause_checks.dart: The clause holds the bar\'s run past its tension zone to the lap ...
  'c69c00556803',
  // slab_clause_checks.dart: البند بيحكم امتداد السيخ بعد نهاية منطقة الشد بطول الرباط من 4-2-...
  '61cefd7eebcd',
};

const Set<String> kTestedClauseNoteHashes = {
  // Two hashes left this set: 595944acc488 and 79a83fad315d were asserted by a
  // test, and the bidi pass re-keyed the notes under them with no comment
  // recorded that said which sentence each one was. They are counted as bare
  // debt until the test that asserts them is pointed at the note again - a
  // promise cannot be left "asserted" against a hash no note produces.
  // wall_engine.dart - 6-8-3-5: the no-shear sentence and the pass/fail numbers
  // are asserted in wall_seismic_ties_ends_test
  '39c4f6974657',
  // wall_engine.dart - 6-8-3-3-3: asserted in wall_seismic_ties_ends_test
  '946031049c94',
  'a2f14a282646',
  '0d7b37ee32e8',
  '0e1f57131025',
  '21698b905ab2',
  '29225ee32d8e',
  '87913c636cd0',
  '4c639a937797',
  '0bd30742f487',
  '7b37d6cae702',
  'f67e6f0fc131',
  '9f76ad6518c8',
};

/// Notes that are somebody else's, with the owner and the reason.
const Map<String, ({String who, String why})> kRegisteredDebt = {
  'd2de3d30bb30': (
    who: 'seismic_engine.dart',
    why: 'the comparison against 8-8-2-4 p.151\'s 0.90D - E_v, and the sentence that says the number here is higher',
  ),
  '95507fd589a0': (
    who: 'seismic_engine.dart',
    why: 'the effective-stiffness analysis of 8-7-3-2-3 p.137, and that it is not implemented',
  ),
  'db0c8b95b30b': (
    who: 'seismic_engine.dart',
    why: 'the ordinary frame, with no detailing, under 6-8-2-2',
  ),
  '358ddf8bf254': (
    who: 'seismic_engine.dart',
    why: 'the intermediate frame: limited ductility, 6-8-2-2',
  ),
  'e8e2b1721665': (
    who: 'seismic_engine.dart',
    why: 'the special frame: adequate ductility, 6-8-2-3',
  ),
  'bd5022c686b1': (
    who: 'seismic_engine.dart',
    why: 'the modal alternative of 8-7-3-3 p.139, and that it is not implemented here',
  ),
  'cee5d0462615': (
    who: 'seismic_engine.dart',
    why: 'two fragments of one sentence, one debt: table (8-2-b) p.119 printing more '
        'than one zone for the governorate and the choice inside it, and the '
        'computation running on the a_g written from the map, figure 8-1 p.118',
  ),
  '8fd0335d4f6e': (
    who: 'seismic_engine.dart',
    why: 'the written a_g governing while table (8-2-a) p.116 prints another value for the governorate',
  ),
  '0d50c77feee4': (
    who: 'seismic_engine.dart',
    why: 'the written a_g matching table (8-2-a) p.116',
  ),
  'ce37817eb219': (
    who: 'seismic_engine.dart',
    why: 'the engine taking one zone of table (8-2-b) p.119',
    // second fragment of the same sentence: why: 'the governing, highest, zone of table (8-2-b), which is what 8-4-1-4 p.117 asks for',
  ),
  '6a9ec9771d1d': (
    who: 'seismic_engine.dart',
    why: 'the same sentence in English: design on the maximum of 8-4-1-4 p.117',
  ),
  '6a85ac12bed3': (
    who: 'seismic_engine.dart',
    why: 'the floor of 8-4-2-1-4 p.120: a_g not below 0.15',
  ),
  'b92e5e11acc1': (
    who: 'seismic_engine.dart',
    why: 'the time-history analysis 8-4-3 p.126 requires',
  ),
  'c8670db7ea74': (
    who: 'seismic_engine.dart',
    why: 'types (1) and (2) of 8-4-2-1-3 p.120 computed together, in Arabic',
  ),
  '7d628d43cf23': (
    who: 'seismic_engine.dart',
    why: 'the same sentence in English: types (1) and (2) both computed',
  ),
  'b3821ccb6099': (
    who: 'seismic_engine.dart',
    why: 'the alternative of 8-7-3-3 p.139, and that it is not implemented here',
  ),
  '596582269bd3': (
    who: 'seismic_engine.dart',
    why: 'the storey count inside the 8-7-3-2-2 p.137 formula',
  ),
  '54c02a3ba6e4': (
    who: 'seismic_engine.dart',
    why: 'the cracked-section stiffnesses of 8-7-1 p.134 applied to the model',
    // second fragment of the same sentence: why: 'the vertical loads and the 8-7-3 horizontal forces, and the iteration',
  ),
  '4f9433d0e22e': (
    who: 'seismic_engine.dart',
    why: 'the amplification 1/(1-theta) of 8-8-2-2 item 3 p.151, in Arabic',
  ),
  'c91dd4072565': (
    who: 'seismic_engine.dart',
    why: 'the same amplification in English: 1/(1-theta) of 8-8-2-2 item 3 p.151',
  ),
  '9ed209303c45': (
    who: 'seismic_engine.dart',
    why: 'the drift reduction nu of 8-8-3-2 p.154, from table 8-10 - the note is '
        'Arabic now and the English twin left the source, so one entry stands for '
        'the one note',
  ),
  '582eee1d3f4f': (
    who: 'seismic_engine.dart',
    why: 'the sentence that says 8-8-2-4 p.151 asks for both checks under the 8-5 combinations, so this is a gap in the output and not a pass',
  ),
  '08a18a3778d4': (
    who: 'seismic_engine.dart',
    why: 'the same gap in English: clause 8-8-2-4 p.151 asks for both',
  ),
  '46a46d35ca1d': (
    who: 'seismic_engine.dart',
    why: 'the factor is the project\'s input, as 8-8-2-4 p.151 asks, in Arabic',
    // second fragment of the same sentence: why: '8-8-2-4 p.151 asks for the check and gives no factor',
  ),
  'c9e94977dc6f': (
    who: 'seismic_engine.dart',
    why: 'the same sentence in English: the factor is the project\'s input',
  ),
  '01a4fdfda796': (
    who: 'seismic_engine.dart',
    why: 'the theta band of 8-8-2-2 pp.150-151 and what each band means',
  ),
  'f79931d659c7': (
    who: 'seismic_engine.dart',
    why: 'the pile resistance R of 8-8-2-6 p.152',
  ),
  'ec22e725dd57': (
    who: 'seismic_engine.dart',
    why: 'the elastic drift d_r of 8-8-2-2 p.150 and the forces below it',
  ),
  '8d5f5ed72d9d': (
    who: 'seismic_engine.dart',
    why: 'the sentence that says the drift is verified against 8-8-2-2 pp.150-151',
  ),
  'c4075a134aa0': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-8-3-3-1 p.6-91 cannot be judged before t, L and rho are entered',
  ),
  '02fe81912ba3': (
    who: 'wall_engine.dart',
    why: 'the vertical steel against 6-8-3-3-1 item أ alone, and what it is judged on',
  ),
  'ad4d03a58b6f': (
    who: 'wall_engine.dart',
    why: 'the 0.25 % of 6-8-3-3-1 turned into an area, p.6-91',
  ),
  'f60040bbe7ec': (
    who: 'wall_engine.dart',
    why: 'the bar diameter and spacing limits of 6-8-3-3-1 on p.6-91',
  ),
  '050ca7dcc7dc': (
    who: 'wall_engine.dart',
    why: 'the same two limits of 6-8-3-3-1, second fragment',
  ),
  '99fa9efb6294': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-8-3-3-2 p.6-91 cannot be judged before t and L are entered',
  ),
  '26ef3e19a740': (
    who: 'wall_engine.dart',
    why: 'the horizontal steel 6-5-2-2 asks for on p.6-62',
    // second fragment of the same sentence: why: 'the 0.25 % of 6-8-3-3-2 on p.6-91 and the sentence that says it is not checked against a provided area',
  ),
  'b649e2ba0ee7': (
    who: 'wall_engine.dart',
    why: 'the bar diameter and spacing limits of 6-8-3-3-2 on p.6-91',
  ),
  '5cd0a2354cff': (
    who: 'wall_engine.dart',
    why: 'the same two limits of 6-8-3-3-2, second fragment',
  ),
  '073bc5525345': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-8-3-3-2 p.6-91 cannot be judged before t, L and rho are entered',
  ),
  'f6c3e959862d': (
    who: 'wall_engine.dart',
    why: 'the 1 % the ties item of 6-8-3-3-2 asks for on p.6-91',
  ),
  '69f1a91b38d9': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-5-2-2-1 p.6-61 cannot be judged before t, L and rho are entered',
  ),
  '7d37ff69ef5b': (
    who: 'wall_engine.dart',
    why: 'the vertical steel of 6-5-2-2-1 and the concentrated bars the reader must enter',
  ),
  '6846a88fbab0': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-8-3-5 p.6-92 cannot be judged before t, L, H and rho % are entered',
  ),
  '9f5b0f0de2cd': (
    who: 'wall_engine.dart',
    why: 'the moment capacity row failing against 6-4-4 and the design moments',
  ),
  '4d73dc3a1c16': (
    who: 'wall_engine.dart',
    why: 'the state row of 6-8-3-6 on p.6-93: NOT APPLICABLE, and why the wall was taken as part of another element',
  ),
  'df7252fdf2bb': (
    who: 'wall_engine.dart',
    why: 'the state row of 6-8-3-6: UNDETERMINED, because nobody has said whether the wall carries its share',
    // second fragment of the same sentence: why: 'the boundary element\'s ties to 6-8-2-2-2 or 6-8-2-2-2-1 and the displacement it needs',
  ),
  '2a13bdbc08f1': (
    who: 'wall_engine.dart',
    why: 'the state row of 6-8-3-6: MET',
  ),
  'bdac885ef46a': (
    who: 'wall_engine.dart',
    why: 'the state row of 6-8-3-6: NOT VERIFIED, because the wall was stated as outside its scope',
    // second fragment of the same sentence: why: 'the same ties sentence, in the fragment that says none of the three is met',
  ),
  '8bb5c2bda6ca': (
    who: 'wall_engine.dart',
    why: 'the clear span over total depth >= 4, and the beam satisfying 6-8-2-3-1 on that ratio',
  ),
  '22aa5e239eee': (
    who: 'wall_engine.dart',
    why: 'the same ratio between 2 and 4, where the beam may take 6-8-2-3-1 or the two crossing sets of item ج on p.6-94',
  ),
  '3c5c6f13ec8b': (
    who: 'wall_engine.dart',
    why: 'the ties of 6-8-2-2-3 and the bars running into the wall by the tension anchorage',
  ),
  '261caed74ed8': (
    who: 'wall_engine.dart',
    why: 'the same sentence in Arabic: the ties of 6-8-2-2-3 and the bars into the wall',
  ),
  '8f83e3fd3a8a': (
    who: 'wall_engine.dart',
    why: '6-4-4 to 6-4-6 and Eqs 6-38 and 6-39, the moment capacity of the section',
  ),
  '521decadb771': (
    who: 'wall_engine.dart',
    why: 'the vertical bar and its spacing under 6-8-3-3-1 item ب',
  ),
  '43a8a699cac9': (
    who: 'wall_engine.dart',
    why: '6-8-3-3-2 item أ together with 6-5-2-2-2',
  ),
  '01d97087e4f9': (
    who: 'wall_engine.dart',
    why: '6-5-2-2-2 and the 0.25 % of 6-8-3-3-2 item أ',
  ),
  'c25cee11761c': (
    who: 'wall_engine.dart',
    why: '6-5-2-2-2 and 6-8-3-3-2 item أ, on the concrete area A_c',
  ),
  '3d9ba1064646': (
    who: 'wall_engine.dart',
    why: 'the horizontal bar and its spacing under 6-8-3-3-2 item ب',
  ),
  '5b60faab4d69': (
    who: 'wall_engine.dart',
    why: 'the coupling branch of 6-8-3-7, in English',
  ),
  'eb2a91861b70': (
    who: 'wall_engine.dart',
    why: 'the coupling branch of 6-8-3-7, in Arabic',
  ),
  '1eb9e4e6a149': (
    who: 'stair_detailing.dart',
    why: 'the anchorage sentence: Ld into the beam with a 90 degree hook, citing 6-2-1-2-1 to 6-2-1-2-3',
  ),
  '5658f0a68d53': (
    who: 'stair_detailing.dart',
    why: 'item 7 of 6-2-1-2-3 and its five-bar module floor, as the reason the bar count is what it is',
    // second fragment of the same sentence: why: 'the bar-count sentence: the page prints four a metre and the app carries the slab minimum of 6-2-1-2-3',
  ),
  'e38524c2b311': (
    who: 'stair_detailing.dart',
    why: 'the minimum-steel row\'s reason: 6-2-1-3 item 6 applies even where the section asks for less',
  ),
  '009248a3b0c6': (
    who: 'stair_detailing.dart',
    why: 'the same three clauses applied to the cantilever moment',
  ),
  '538c3a5b099c': (
    who: 'stair_detailing.dart',
    why: '6-2-1-2-3 item 4 on p.6-7: the greatest spacing of the main bars',
    // second fragment of the same sentence: why: 'the same item 4 spacing, in the sentence that compares it with what is drawn',
  ),
  '6396393abac1': (
    who: 'stair_detailing.dart',
    why: 'the sentence that says the stair is not checked for seismic action, and names 6-8-1-1',
  ),
  '8093723d34c0': (
    who: 'stair_detailing.dart',
    why: 'where the main steel area comes from: the one-way slab design of 6-2-1-2-1 to -3',
  ),
  '85894dd12aae': (
    who: 'stair_detailing.dart',
    why: 'the landing\'s steel, designed as a one-way slab on the landing span by the same three clauses',
  ),
  'cde3c9461ca8': (
    who: 'stair_detailing.dart',
    why: 'the shear-section rule of 4-2-2-1-3 on p.4-19',
  ),
  '8bd1620bd277': (
    who: 'stair_detailing.dart',
    why: 'the concrete shear stress of Eq [4-29] and the section 4-2-2-1-1 takes it at',
  ),
  '3a048208b15c': (
    who: 'stair_detailing.dart',
    why: 'the flexural steel equation of 4-2-1-2-1, Eq [4-1] on p.4-4',
    // second fragment of the same sentence: why: 'the arithmetic that turns Eq [4-1] at a = d into the least depth d^2 >= 2M/(f_cd b)',
  ),
  '9f127f5ed4a0': (
    who: 'stair_detailing.dart',
    why: '6-2-1-2-3 item 1, read across pp.6-6 and 6-7',
    // second fragment of the same sentence: why: 'the steel above the minimum is Eq [4-1] of 4-2-1-2-1',
  ),
  'f94cb8d2ae2b': (
    who: 'stair_detailing.dart',
    why: '6-2-1-2-3 item 5 on p.6-7: the area of steel it sets',
  ),
  '9505d7766e3e': (
    who: 'stair_detailing.dart',
    why: 'item 5 setting the area against the main steel, second fragment',
  ),
  '9beb0ae1d3f9': (
    who: 'stair_detailing.dart',
    why: 'item 7\'s floor of a fifth of the main steel',
  ),
  'cf1f4e980596': (
    who: 'stair_detailing.dart',
    why: 'the printed minimum ratio against b t_av, item 1 of 6-2-1-2-3',
  ),
  'b3d9adec10ec': (
    who: 'stair_detailing.dart',
    why: 'table 4-10 read through Eq [4-81]\'s ratio 0.40 + f_y/700',
  ),
  '690f4cb57959': (
    who: 'stair_detailing.dart',
    why: 'table 4-10 clause ب and Eq [4-81] on p.4-65',
  ),
  'c74181b48ef0': (
    who: 'stair_detailing.dart',
    why: 'the waiver of the deflection check: Eq [4-81] by steel grade, stated in 6-2-1-2-1 item 1',
  ),
  '89e322d14634': (
    who: 'stair_detailing.dart',
    why: '4-3-1-3-1 requiring the deflection calculation',
    // second fragment of the same sentence: why: 'the limits of Eq [4-74]: L/250, and L/450 for a cantilever',
    // second fragment of the same sentence: why: 'the sustained part of Eq [4-75] times alpha',
    // second fragment of the same sentence: why: 'Eq [4-73] cited in a detailing sentence, unread',
    // second fragment of the same sentence: why: 'the L/360 sentence of cl. 4-3-1-2 item (ب), unread',
    // second fragment of the same sentence: why: 'printed 4-63 and Eq [4-77] cited in one sentence, unread',
  ),
  '0b2f8d2a83cc': (
    who: 'stair_detailing.dart',
    why: 'the Arabic sentence of the exemption row: the member is not exempt and 4-3-1-3-1 requires the calculation',
    // second fragment of the same sentence: why: 'the Arabic wording of the same sentence, unread',
  ),
  '2c8c89f3e676': (
    who: 'stair_detailing.dart',
    why: 'the English sentence of the same exemption row',
  ),
  '3cf3fe1a28f6': (
    who: 'stair_detailing.dart',
    why: 'the Arabic sentence of the exemption row\'s calculation, second fragment',
  ),
  '04f85c4a3ba1': (
    who: 'stair_detailing.dart',
    why: 'the equations behind the deflection: [4-73] to [4-76], and [4-70]/[4-71] for I_e and M_cr',
    // second fragment of the same sentence: why: 'Ec from Eq [2-1] on p.2-23',
    // second fragment of the same sentence: why: 'the same L/360 limit of cl. 4-3-1-2 stated for the live load alone, '
    // second fragment of the same sentence: why: 'Eq [4-77] defined as delta_s = delta_D+L - delta_D, unread',
  ),
  '56202a9c9fb8': (
    who: 'stair_detailing.dart',
    why: 'the crack-width clause 4-3-2 and its equations [4-83] and [4-84]',
    // second fragment of the same sentence: why: 'Eq [4-85] and the two tables the section and the limit come from, 4-11 and 4-12',
    // second fragment of the same sentence: why: 'the limit w_max and the Ec it is computed with',
  ),
  'df198525a0ec': (
    who: 'stair_detailing.dart',
    why: 'the Arabic sentence saying the exposure section of table 4-11 is not stated for this stair',
  ),
  'bc601e9e1f2d': (
    who: 'stair_detailing.dart',
    why: 'the printed comparison against the table 4-11 section, on the moment',
  ),
  '3016049a0c51': (
    who: 'stair_detailing.dart',
    why: 'the lap row\'s citation of 4-2-5-4-1',
  ),
  '7bb4b89600ea': (
    who: 'ribbed_slab.dart',
    why: 'the sentence says 6-2-2-4\'s curtailment note is read and what the '
        'solid zone is taken as; the debt is a number to assert beside it',
  ),
  '53811c6cc7f2': (
    who: 'ribbed_slab.dart',
    why: 'the panel is the branch of 6-2-2-3: the sentence names the branch, '
        'the number it decides is not asserted',
    // second fragment of the same sentence: why: 'the bay is two-way by 6-2-1-2 p.6-4 - the same rule in the other '
  ),
  '227e4100d870': (
    who: 'ribbed_slab.dart',
    why: '6-2-1-2 p.6-4 makes it a two-way panel; the sentence is the reason '
        'the row prints, and no test reads it',
  ),
  '8acc2a9f63d4': (
    who: 'ribbed_slab.dart',
    why: '6-2-1-3-1 p.6-7, the spacing the ribbed slab is held to',
    // second fragment of the same sentence: why: '6-2-1-3-4-أ p.6-9, the two-way mesh cap in the ribbed panel',
  ),
  '098f7682c00b': (
    who: 'slab_engine.dart',
    why: 'Slabs!M13, the cover against the greater of two dimensions: the cell '
        'is transcribed, the sentence is not asserted',
  ),
  '339a80a1eaad': (
    who: 'slab_panels_for_model.dart',
    why: 'the dimensions of 6-2-2 p.6-14 that make a panel two-way',
  ),
  'eb4d92978e05': (
    who: 'bar_schedules.dart',
    why: 'the concentrated bars printed as a schedule row; the row is counted, '
        'the sentence about the casting joint is not asserted',
    // second fragment of the same sentence: why: 'the same row, second fragment: 6-8-3-3-3 (د) and 6-8-2-3-2',
  ),
  'a54af668e0a4': (
    who: 'bar_schedules.dart',
    why: 'the tie row: the bar and the spacing are asserted in '
        'wall_seismic_ties_ends_test, the sentence is not',
  ),
  '11e0d1306b39': (
    who: 'wall_engine.dart',
    why: 'the REVIEW row before t and L are entered; the numbers behind it are '
        'asserted, the empty-input wording is not',
  ),
  'd7dc307659d7': (
    who: 'stair_detailing.dart',
    why: '4-3-1-3-1-2 and Eq [4-73] to [4-76] cited together with cl. 4-3-1-2, '
        'unread',
    // second fragment of the same sentence: why: 'L/360 for the live load with Eq [4-77], unread',
  ),
  '42a1dd4e6392': (
    who: 'stair_takeoff.dart',
    why: 'item 4-2-5-4 and table (4-9) are cited for the take-off number on '
        'printed 4-57 to 4-59, and no test reads the sentence that cites them',
  ),
};

/// The bare promises: no test asserts them and no owner is recorded.
const int kUnownedCeiling = 366;

