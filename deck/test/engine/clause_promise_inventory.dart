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
const int kNoteCountFloor = 425;
const Set<String> kClauseNoteHashes = {
  // wall_engine.dart - 6-8-3-5 (Eq 6-65), printed p.6-92: the row that says the
  // wall is not designed for shear until Q_u is entered
  'a53a7b0af5c3',
  // wall_engine.dart - the same row before t, L, H and rho are entered
  '6846a88fbab0',
  // bar_schedules.dart - 6-8-3-3-3: the end bars as a row the bill counts
  'f35ece464d7e',
  'de1352bad0b5',
  // bar_schedules.dart - 6-8-3-3-2 (ج): the ties as a row the bill counts
  '4ce78944d05f',
  // pile_cap_from_model.dart - cl. 6-7-1 item 5 (printed p.6-69) floor until
  // punching, the two shear planes and the two flexures closed
  '75aab0a32432',
  // stair_detailing.dart - 6-2-1-2-1 to 6-2-1-2-3, on the cantilever moment
  '009248a3b0c6',
  // wall_engine.dart - 6-8-3-3-3 (ب) and (ج), p.6-91: the bar floor and the two
  // ratios, printed instead of the sentence that said the clause prints none
  '823e24f8b05c',
  // wall_engine.dart - 6-8-3-3-3, p.6-91: the verdict line of the same row
  '6900df8c56e0',
  // wall_engine.dart - 6-8-3-3-3, p.6-91: the row before t and L are entered
  '11e0d1306b39',
  // ribbed_slab.dart - 6-2-2-3, p.6-15 \u00b7 case (ب)(1)
  '00de04e24a72',
  // beam_engine.dart - (cl 6-3-1-9 (5) and (6), printed p.6-39)
  '01597e59cf5f',
  // stair_shear.dart - Eq [4-29] on 4-19; slabs resist shear in the concrete alone, 4-2-2
  '018fee5b4f59',
  // ribbed_slab.dart - The note on curtailment in 6-2-2-4 is not read in this app. What i
  '028444235da4',
  // stair_shear.dart - ECP 203 4-2-2 is written for a horizontal slab: these are the assu
  '049ab41ff457',
  // stair_deflection.dart - immediate: {21} - {22} = {23} against {24} (L/360, cl. 4-3-1-2 ite
  '06e530b84194',
  // wall_engine.dart - REVIEW: enter t, L and rho | 6-8-3-3-2, p.6-91
  '073bc5525345',
  // flat_slab.dart - edge support: not a 6-2-5-6 condition (6-2-5-5-6, p.6-31, solid 
  '0791d8e443c6',
  // flat_slab.dart - 6-2-5-6, p.6-24: the bays that are not next to each other within a
  '0896d0eb3c82',
  // wall_engine.dart - 6-5-2-2-2 and 6-8-3-3-2 (a), on Ac
  '09bc717605e4',
  // beam_engine.dart - designed as a rectangle of the web width (cl 6-3-1-9 (4), 
  '0aa98267db3f',
  // portal_frame_engine.dart - the cover is under 2 phi, 4-2-5-4-1: 
  '0aed729e52ab',
  // column_seismic_detail.dart - clause it numbers 6-8-2-3-2 - the page itself. The requirements 
  '0b12efab8810',
  // bar_schedules.dart - ${l.requiredClearMm.toStringAsFixed(0)} mm cl. 7-3-3-1 asks for at
  '0b654cdea59e',
  // flat_slab.dart - 6-2-5-4 is not implemented here, so the moment is not computed
  '0cf41233c072',
  // slab_clause_checks.dart - Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3
  '0d04105e2cf4',
  // footing_seismic.dart - Overturning at the footing, 8-8-2-4
  '0d7b37ee32e8',
  // corbel_engine.dart - A_h = 0.50 (A_s - A_n), Eq [4-53], over the upper two thirds
  '0e1f57131025',
  // stair_takeoff.dart - at fcu 30, item 4-2-5-4 printed 4-57 to 4-59 and table (4-9) on 
  '0e4be5a76912',
  // stair_detailing.dart - 6-2-1-2-3 item 1 on printed 6-6 and 6-7 (PDF 197, 198) for the 
  '0ec2f6683283',
  // seismic_engine.dart - which is what clause 8-4-1-4 p.117 asks: design on the maximum 
  '10736737cc5e',
  // slab_clause_checks.dart - 6-2-1-2-3 item 2, with 4-2-5-4-1 item ب
  '10aa4049c261',
  // combined_footing_rigidity.dart - K_r = E_c I_b/(E_soil b^3), Eq [6-60a]; 0.50 or more is rigid
  '12d4cd7b9706',
  // footing_seismic.dart - torsional amplification of 8-7-3-2-4, p.138-139.
  '136d9e9c2424',
  // beam_engine.dart - (cl 6-3-1-7, p.6-38): $tail
  '164eb5d6af86',
  // panelled_beams.dart - Grashoff formulas apply. 6-2-4 p.6-16 prints no rule.
  '167fe5da1786',
  // stair_detailing.dart - 6-2-1-2-3 item 5 on printed 6-7 (PDF 198): the area of the 
  '172257b300f7',
  // stair_shear.dart - a slab (4-2-2-2), so the thickness is what moves, not shear 
  '173643dd6ade',
  // flat_slab.dart - 6-2-5-6, p.6-24: three rows of panels at least in both directions
  '1763c03d3bdb',
  // column_seismic_detail.dart - frames and cl 6-8-2-3-2 for adequate ones. cl 6-8-2-1, p.6-81 
  '1828ff872985',
  // flat_slab.dart - 6-2-5-5-6, p.6-31: an edge beam three slab thicknesses deep, or a 
  '193238634ad3',
  // strut_and_tie_engine.dart - T_ud = A_s f_y/gamma_s, Eq [6-72], gamma_s = 1.15
  '198ed6a7853a',
  // wall_engine.dart - 6-8-3-3-1 asks 0.25 % = ${_n(seismic.verticalSeismicMm2)} mm2 (p.6
  '1c8365bfb641',
  // stair_detailing.dart - {0}  {1}, so table 4-10 does not exempt this member and cl. 4-3-1-
  '1c8735a19bad',
  // beam_engine.dart - shear links on this row are not a design (torsion, cl 4-2-3, p.4-4
  '1d00e030666a',
  // deep_beam_engine.dart - the 200 mm ceiling of 4-2-2-7-1-ك governs: the steel alone would 
  '1d5f70185f1f',
  // slab_thickness_path.dart -  Provisional: the stiffness conditions of 6-2-1-2-1 and 6-2-1-2-2 
  '1d7d6a4753ee',
  // layout_engine.dart - cl 4-3-1-3-1(b) prints "divide by Eq (4-81)", and the table is div
  '1db20fdd8993',
  // pile_cap_engine.dart - cl 4-2-4-1 with the factor of 2.
  '1f3b77b4aa49',
  // bar_schedules.dart - a LAP splice at each casting joint, two laps a bar: 1.3 L_d from 4
  '21ab97733368',
  // beam_engine.dart - ${flangeLimitMm.toStringAsFixed(0)} mm (cl 6-3-1-8 / 6-3-1-9); the
  '24668d539aa6',
  // seismic_frame_geometry.dart - cl 6-8-2-1(a) p.6-81: needs the column dimension perpendicular to 
  '24b5d3e8cc59',
  // stair_detailing.dart - {0} — {1} مقابل {9} = {2} (القطاع {3} من جدول 4-11، ص.4-68)، على ع
  '24d237d5e536',
  // beam_engine.dart - (cl 4-2-4-1), $area: $tail$assumed
  '25b089831d5c',
  // torsion_engine.dart - Table (4-5) on printed p.4-45, under cl 4-2-3-3, prints 
  '25bc919030df',
  // stair_detailing.dart - loads not more than L/250 (Eq [4-74]), L/450 for a cantilever 
  '261eb97781ef',
  // water_section_engine.dart - f_ct = f_ct(N)+f_ct(M) <= f_ctr/(eta1 eta), Eq [4-88]; t_v = 
  '264cd9fec1b3',
  // wind_special.dart - Clause 7-6-5 says in words that this force is taken into account i
  '2757a392c01a',
  // flat_slab.dart - 6-2-5-2-d-1, p.6-19: not thinner than a quarter of the slab
  '28e8d6a2932e',
  // footing_seismic.dart - Sliding at the footing, 8-8-2-4
  '29225ee32d8e',
  // circular_column.dart - fewer than the six bars cl 6-5-5-w asks for a circular column
  '292c646aa4d8',
  // wall_engine.dart - cl 6-8-3-6, p.6-93: state MET.
  '2a13bdbc08f1',
  // seismic_frame_geometry.dart - cl 6-8-2-1(b) p.6-81: needs the beam width, the beam depth and the
  '2ac8b8c2cbfa',
  // stair_detailing.dart - 6-2-1-2-3 item 4 on printed 6-7 (PDF 198): the greatest spacing 
  '2af0bb957af0',
  // wall_engine.dart - and transverse ties to 6-8-2-2-2 or 6-8-2-2-2-1. None of the three
  '2b91ed4206e6',
  // slab_clause_checks.dart - from the 4-2-5-4-1 row of docs/references/ecp203-readings.md
  '2cb45c96a220',
  // torsion_engine.dart - coefficient is printed again in Eq. 4-28, p.4-18, and cl 4-2-3-2 
  '2d5f01db5c61',
  // stair_detailing.dart - 4-2-5-4-1 item ${isArabic ? 
  '3016049a0c51',
  // panelled_beams.dart - coefficients. 6-2-4 p.6-16 prints no rule.
  '30dfd7a717dd',
  // strut_and_tie_engine.dart - for ${input.nodeType.code}, Eq [6-74]
  '312a11c0b975',
  // column_seismic_detail.dart - cl 6-8-2-2-3 (أ), p.6-84, reached from cl 6-8-2-3-2 (و), p.6-87
  '322ca6191cfa',
  // column_seismic_detail.dart - Adequate ductility - cl 6-8-2-3-2, p.6-87
  '325241c3183e',
  // panelled_beams.dart - and item د sends the bays between them to 6-2-1-2 or 6-2-2, or to 
  '33bcda76e7da',
  // circular_column.dart - the longitudinal steel over the gross area, floor 0.60 % (cl 6-4-7
  '34bf3dc3e6f7',
  // seismic_engine.dart - إطار متوسط — مطاولية محدودة 6-8-2-2
  '358ddf8bf254',
  // stair_detailing.dart - 4-10 is read through Eq [4-81] (0.40 + f_y/700), so the ratio this
  '377e8faed1de',
  // pile_cap_engine.dart - The least tensile steel of cl 6-7-1 item 2 (printed p.6-69) agains
  '39a76464a577',
  // flat_slab.dart - the approximate method of 6-2-5-5 is not allowed on this panel: 
  '3a152b9df621',
  // wall_engine.dart - 6-8-3-3-1, p.6-91: bar >= 10 mm, spacing <= 200 mm
  '3aa137323a91',
  // quantity_board.dart - clear spacing below cl 7-3-3-1, bottom 36.7 and top 
  '3c0400fc0163',
  // slab_thickness_path.dart - the span/depth ratio, cl. 6-2-1-3-2
  '3d96abeb4207',
  // wall_engine.dart - the horizontal bar and spacing under 6-8-3-3-2 (b)
  '3d9ba1064646',
  // panelled_beams.dart - crossing beam. Not printed in 6-2-4 p.6-16.
  '3ea6120def16',
  // walls_engine.dart - للزلازل (6-8-3-1(ب))، فشرط السمك الوحيد هو بوابة الطريقة المبسطة 
  '3f1172f064b0',
  // slab_thickness_path.dart - t = $t mm by the span/depth ratio (cl. $clauseRef, p $clausePage):
  '3faa0f76e0be',
  // flat_slab.dart - the equivalent frame of 6-2-5-4 is not implemented
  '4245376d4fe4',
  // column_seismic_detail.dart - ${_governorInEnglish(s0.governedBy)}, reached from cl 6-8-2-3-2 
  '4269ad1822b2',
  // stair_detailing.dart - مش محسوب — قطاع التعرض من جدول 4-11 (ص.4-68) مش مذكور للسلم ده، وف
  '432cf286dad3',
  // column_seismic_detail.dart - neither cl 6-8-2-2-3 nor cl 6-8-2-3-2 is claimed. The rows carry 
  '435a30457a39',
  // wall_engine.dart - 6-8-3-3-2 (أ) and 6-5-2-2-2
  '43a8a699cac9',
  // beam_engine.dart - cl 6-8-2-2-2, pp.6-83 and 6-84
  '44bbada71862',
  // column_seismic_detail.dart - One row per requirement cl 6-8-2-3-2 sets on a column of an 
  '46cf513e9424',
  // slab_engine.dart - the absolute minimum of cl. $clause, p $page
  '47896d94c367',
  // beam_engine.dart - cl 6-8-2-2-2: not a seismic beam, so the critical-region spacing 
  '47a437bf6bc3',
  // wind_special.dart - C_e k q, the outside only; the inside is added by 7-1-3
  '48d3c1c4c738',
  // footing_engine.dart - the columns have no stated ends: the end condition at each end, cl
  '48e8a8f1a2f6',
  // flat_slab.dart - 6-2-5-2-e, p.6-19: with a drop panel the column strip is the 
  '49fe91949aef',
  // column_seismic_detail.dart - cl 6-8-2-3-2 (ج), p.6-87, Eq [6-62]
  '4a47282d70c4',
  // schedule_engine.dart - with the factors stated on the row, and the comparison of cl 4-2-5
  '4aebb70755f9',
  // corbel_engine.dart - the code cites 3-2-4 for the minimum side steel and no such clause
  '4c639a937797',
  // beam_engine.dart - stated: cl 6-8-2-2-2 (limited) caps the critical region at 200 mm 
  '4d451aa5a5e6',
  // column_seismic_detail.dart - it names are the ones printed in cl 6-8-2-2-3, so that is the 
  '4ed20e918773',
  // seismic_engine.dart - multiplied by 1/(1−θ) = ${_n(amplification, 3)} (8-8-2-2 item 3 p.
  '4eee651fb97b',
  // pile_cap_engine.dart - A pile is in uplift by {0} kN. cl. 6-7-5-1-3 requires top steel 
  '501f528733c3',
  // wall_engine.dart - 6-8-3-3-2 asks 0.25 % (p.6-91). Not checked against a provided are
  '50ccc8fd34ba',
  // bar_schedules.dart - stairs on tab 29 "Stairs", a real design sheet that cites 6-2-1-1-
  '5134b99d4327',
  // wall_engine.dart - the vertical bar and spacing under 6-8-3-3-1 (b)
  '521decadb771',
  // footing_engine.dart - reduced area: B\' = B - 2e and L\' = L - 2e, the load carried on t
  '52826034eba5',
  // slab_engine.dart - (cl. ${minThickness.clause}, p ${minThickness.page}); 
  '5286bd2f2285',
  // steel_quantities.dart - so ${laps > 0 ? "spliced at 1.3 Ld (cl 4-2-5-4-1)" : "no splice"}
  '53235c6a25ab',
  // portal_frame_engine.dart - joint carries, ${joint.qUjmaxKN.toStringAsFixed(1)} kN, Eq [6-58]
  '54c42848b0e9',
  // bar_schedules.dart - cl 6-7-2-2-5, Eq [6-59], p.6-70: the central band of the short sid
  '5544164f46aa',
  // stair_detailing.dart - 4-3-2 (printed 4-66 to 4-70): Eq [4-83] w_k, Eq [4-84] s_rm, 
  '561e0a96f63e',
  // slab_clause_checks.dart - مقابل رباط ${_mm(lap)} مم على سيخ ${_mm(barMm)} مم حسب 4-2-5 
  '5639feb8892e',
  // stair_detailing.dart - minimum; the area above it is Eq [4-1] of 4-2-1-2-1 on printed 
  '5647d51efe20',
  // stair_detailing.dart - مش محسوب — {0}، فجدول 4-10 مش بيعفي العنصر ده والبند 4-3-1-3-1 بيط
  '56e53629f26d',
  // wall_engine.dart - 6-8-3-3-2, p.6-91: bar >= 10 mm, spacing <= 200 mm
  '570d06adfcb1',
  // slab_clause_checks.dart - Bottom steel reaching the supports, long direction, item 5 of 6-2-
  '5756ec5df321',
  // beam_engine.dart - cl 6-8-2-2-2: needs $missing, which the section did not hold. No 
  '580fb15fa11e',
  // beam_design.dart - check for bearing (cl 4-2-4-1)
  '588793258a24',
  // wall_engine.dart - cl 6-8-3-7: $couplingBranchEn; $couplingDetailEn
  '5b60faab4d69',
  // joint_shear.dart - Q_ujh — clause 6-6-2، PDF p. 256
  '5bd6dfb52eb3',
  // beam_engine.dart - cl 6-8-2-2-2: the beam is not stated as part of a seismic frame, s
  '5be470007056',
  // stair_detailing.dart - and 4-3-1-3-1-2 on printed 4-62, Eq [4-73] to [4-76]; Eq [4-70] an
  '5c0222f1f6c6',
  // seismic_engine.dart - القطاع)، بالأحمال الرأسية P_tot والقوى الأفقية من 8-7-3، ويتكرر 
  '5c7869dfd8ad',
  // slab_clause_checks.dart - its tension zone, and the lap 4-2-5 puts on a ${_mm(barMm)} mm 
  '5c91da34a20a',
  // deep_beam_engine.dart - 4-2-2-7-1-ك is written for
  '5d11a381ccf1',
  // walls_engine.dart - بند 6-8-3-2 مش واجب: الحائط متقال إنه مش جزء من النظام الإنشائي ال
  '5dc381842b82',
  // stair_detailing.dart - (Eq [4-73], xi = 2.00 at five years), and the instantaneous part 
  '6210d14991d9',
  // wind_engine.dart - table (7-1) prints V against a site, and clause 7-4-2 gives a 
  '64016283c48f',
  // footing_seismic.dart - that pressure is not computed for the lifted case (6-7-2-1, p.6-69
  '64372cb080d3',
  // slab_engine.dart - cl. 6-2-1-2-1 and the span/depth rule that set it
  '6463c7836a1a',
  // seismic_engine.dart - (8-8-3-2 p.154 · ν = ${_n(driftReductionFactor, 2)} from table 8-10)
  'f3c254915597',
  // flat_slab.dart - 6-2-5-6, p.6-24: neighbouring panels within a tenth, and the group
  '657fae403f7f',
  // tie_beam_engine.dart - cl 6-7-1 item 2 (p.6-69) needs ${asMin.toStringAsFixed(0)}
  '66a26be27224',
  // pile_cap_engine.dart - cl 7-3-3-1 floor against the clear spacing provided, and the spaci
  '66a75a63e3a7',
  // stair_detailing.dart - arithmetic on Eq [4-1] at a = d: d^2 >= 2 M / (f_cd b) is the most
  '674ea185439f',
  // stair_detailing.dart - As from the one-way slab design, 6-2-1-2-1 to 6-2-1-2-3; 
  '6914e6ae0de2',
  // wall_engine.dart - REVIEW: enter t, L and rho | 6-5-2-2-1, p.6-61
  '69f1a91b38d9',
  // wall_engine.dart - vertical steel (6-5-2-2-1, p.6-61). Enter the concentrated bars at
  '6b26c73e841c',
  // walls_engine.dart -  · والحائط متقال إنه مش جزء من النظام المقاوم للزلازل (6-8-1)، فال
  '6ccaaf020b35',
  // stair_engine.dart - span / 40, 6-2-1-2-1 on printed 6-9 — thicker than [6-6ب], deliber
  '6d508b2b4e6e',
  // walls_engine.dart - بند 6-8-3-2 مش محسوب: محتاج الارتفاع الصافي للدور hu، والارتفاع ال
  '6de8433cd8bf',
  // wall_engine.dart - المجموعتين القطريتين (بند ج، ص.⁦6-94⁩)
  // wall_engine.dart - الجانبية أو تفاصيل تسمح بمفصل لدن · ج. كانات عرضية طبقا لـ6-8-2-2
  // strut_and_tie_engine.dart - F_c = f_cd A_c + A_s f_y/gamma_s, Eq [6-70], gamma_s = 1.3
  '6f57bcaaed8b',
  // torsion_engine.dart - cl 4-2-3-4, redistribution of torsion moments in statically 
  '6fc7b6fd1b56',
  // wind_engine.dart - clause 7-5-5 reads the internal coefficient at the mean level of t
  '6ffed3bb83fb',
  // panelled_beams.dart - minimum is the clause\'s: 4-2-1-2-4-ج p.4-10.
  '71f10924cd53',
  // footing_engine.dart - the resultant is outside the kern (6 ex/B + 6 ey/L > 1), so part o
  '723556e7163a',
  // walls_engine.dart - بند 6-8-3-2 مأخوذ كبديل: محدش قال إن الحائط جزء من النظام الزلزالي
  '72ff486ad437',
  // slab_clause_checks.dart - البند بيحكم امتداد السيخ بعد نهاية منطقة الشد بطول الرباط من 4-2-5
  '748832781b58',
  // footing_engine.dart - from, so the footing has no known compression face (cl 4-2-5-1, 
  '749465cf349a',
  // column_seismic_detail.dart - cl 6-8-1-3 (unverified: no page read carries its heading)
  '7605e386e0dd',
  // ribbed_slab.dart - the design span is the effective span of 6-2-1-1-1, 
  '7671d0e7f1d8',
  // stair_deflection.dart - live-load part of Eq [4-77] is the total immediate less the dead-o
  '781066609261',
  // panelled_beams.dart - p.4-72. The load factors are 3-2-1-1 p.3-2: $factors.
  '782d8395a1bc',
  // stair_detailing.dart - 4-3-1-2 فقرة (ب) على ص.4-63، والمعادلة [4-77]). {1}، ومش مفترضة: ا
  '786099d2bfdd',
  // ribbed_slab.dart - 6-2-2-3, p.6-15 \u00b7 case (ب)(2)
  '78e10061b8f1',
  // beam_engine.dart - REVIEW | bearing: cl 4-2-4-1 needs the length the beam bears on, a
  '78fc585e9112',
  // stair_detailing.dart - (item 7 of 6-2-1-2-3, printed 6-7), the module floor of five bars 
  '7a6286e1e77f',
  // walls_engine.dart - 6-8-3-3-2 (ج) p.6-91: كانتات الحباية مش واجبة — شرطها إن الرأسي ال
  '7ba87b201ee6',
  // circular_column.dart - six bars or more, cl 6-5-5-w
  '7db4dd4ad120',
  // walls_engine.dart - محتاج: قطر الأسياخ الأفقية وتباعدها (مم) — 6-8-3-3-2 (ب) p.6-91: ا
  '7f1d52aebed4',
  // seismic_engine.dart - على نفس النموذج بقساوة القطاعات المشروخة (8-7-1 p.134: أعمدة 0.70 
  '7f8ed32bdde7',
  // bar_schedules.dart - cl 6-7-2-2-5, Eq [6-59], p.6-70: the central band of the other sid
  '811e5ecbb52f',
  // layout_engine.dart - cl. 4-3-1-3-2, p. 4-66: spans under 6 m
  '81357647ffb4',
  // slab_clause_checks.dart - Bottom steel reaching the supports, short direction, item 5 of 6-2
  '81628987bbb9',
  // stair_engine.dart - the slab minimum of 6-2-1-2-3 item 1
  '81b35d22e74e',
  // ribbed_slab.dart - The note on curtailment in 6-2-2-4 is not read in this app, and a 
  '823ebff5a883',
  // slab_engine.dart - Inputs!C1886; cl 2-4-4-3-2-1, Table 2-25, pp 2-38 and 2-39. The pr
  '829ec22bd2c9',
  // walls_engine.dart - بند 6-8-3-2 واجب: الحائط جزء من النظام الزلزالي، فسمك المنطقة الحر
  '82b5a25b8fc7',
  // seismic_frame_geometry.dart - frame is outside 6-8-2, so its ductility level and its R are not 
  '82e4fe37c3e4',
  // slab_clause_checks.dart - Welded mesh route, item 6 of 6-2-1-2-3
  '832d6f9a82f2',
  // stair_detailing.dart - Eq [4-77] for the definition delta_s = delta_D+L - delta_D; 
  '8445fdb5b10f',
  // bar_schedules.dart - 6-2-1-2 and 6-2-1-3 (pages 6-3 to 6-7) and returns a verdict, so t
  '849093fe5fc9',
  // stair_detailing.dart - Ec from Eq [2-1] on printed 2-23
  '8572b7006632',
  // stair_detailing.dart - one-way slab design on the landing span, 6-2-1-2-1 to 6-2-1-2-3
  '85894dd12aae',
  // stair_detailing.dart - (ب) on printed 4-63, Eq [4-77]). {1}, and it is not assumed: 
  '85eebdabfc31',
  // stair_detailing.dart - cl. 4-3-1-3-1 requires the calculation: total deflection under all
  '86ecc8862b97',
  // doubly_reinforced.dart - Eq [4-6] asks for ${asPrime.toStringAsFixed(1)} mm2 and governs
  '887d50f75fb4',
  // column_seismic_detail.dart - not: cl 6-8-2-2-3 (limited) and cl 6-8-2-3-2 (adequate) ask for 
  '88c0f1a5347f',
  // bar_schedules.dart - 4-2-5-3 item أ, printed 4-54: L_d + 0.30d = 
  '890303b9a2b4',
  // walls_engine.dart -  · الحاكم: ${m.horizontalFromSeismic ? "الحد الزلزالي 6-8-3-3-2" :
  '89777f01d81c',
  // layout_engine.dart - cl. 4-3-1-3-2, p. 4-66 (Eq 4-82) and cl. 6-2-1-3-2 (p.6-7), p. 6-7
  '8a33a4c09f57',
  // seismic_frame_geometry.dart - cl 6-8-2-1(a) p.6-81: the distance {0} against {1} = a quarter of 
  '8b590788f9b6',
  // stair_deflection.dart - delta {0} against {1} (L/{2}, Eq [{3}]). The terms: w = {4} dead +
  '8bb325a9e66c',
  // stair_detailing.dart - table 4-10 on printed 4-65 (PDF 145); cl. 4-3-1-3-1 on printed 4-6
  '8cc988b9c09a',
  // stair_detailing.dart - and 4-3-1-3-1-2 on printed 4-62, Eq [4-73] to [4-76]; cl. 4-3-1-2 
  '8dcfdf2e91c6',
  // wall_engine.dart - الحالة: مش منطبق — الحائط جزء من النظام المقاوم للزلازل، والبند 6-
  // slab_clause_checks.dart - Smallest main bar diameter, item 8 of 6-2-1-2-3
  '8f452951a778',
  // wall_engine.dart - 6-4-4 to 6-4-6, Eqs 6-38 and 6-39
  '8f83e3fd3a8a',
  // flat_slab.dart - 6-2-5-6, p.6-24: an edge bay may be shorter than an interior one a
  '8ffac2068343',
  // stair_detailing.dart - {0} — {1}، فجدول 4-10 مش بيعفي العنصر ده والبند 4-3-1-3-1 بيتحسب. 
  '9018b93ffab7',
  // bar_schedules.dart - (4-2-5-4-1 item c, printed 4-58), and the joint level is the 
  '91e31da0c9be',
  // stair_detailing.dart - 6-2-1-2-3 item 4 on printed 6-7 (PDF 198): the greatest spacing of
  '9371b6c8d025',
  // wall_engine.dart - 1 % - 6-8-3-3-2 (ties item), p.6-91
  '9532ce5c8283',
  // panelled_beams.dart - q_umax = ${qUmax.toStringAsFixed(2)} N/mm2 of Eq [4-27] p.4-18: th
  '95a76664b235',
  // stair_detailing.dart - item ب on printed 4-63 for L/360, Eq [4-77] for the live-load 
  '17536faaca4b',
  // beam_engine.dart - bears on its narrow face, which is the case cl 4-2-4-1 warns about
  '960a8455cdcc',
  // ribbed_slab.dart - needs. The note in 6-2-2-4 that the blocks must be designed as 
  '98406ba7d7d7',
  // wall_engine.dart - FAIL Mcap ${_n(mCap)} < Md ${_n(md)} kN·m (6-4-4; the design momen
  '9846186fa943',
  // layout_engine.dart - meets both limits the code puts on it - Eq 4-82 (cl. 4-3-1-3-2, p.
  '99de0f04a5d6',
  // wall_engine.dart - REVIEW: enter t and L | 6-8-3-3-2, p.6-91
  '99fa9efb6294',
  // wall_engine.dart - vertical steel (6-5-2-2-1, p.6-61)
  '9a21437797c3',
  // slab_thickness_path.dart - t = $t mm by Eq 4-82 (cl. $clauseRef, p $clausePage), its five 
  '9aeb50efe43c',
  // water_section_engine.dart - transformed section, n = 10, Eq [4-87]
  '9e7104cf3fe9',
  // circular_column.dart - a quarter of the largest bar and not less than 8 mm (cl 6-5-5-h)
  '9ff442b44de2',
  // panelled_beams.dart - coefficients. 6-2-4 p.6-16 item هـ sends the crossing beams to a 
  'a0c7c7e8c0e5',
  // flat_slab.dart - 6-2-5-2-d-2, p.6-19: a sixth of the panel each way from the 
  'a132e27e2896',
  // walls_engine.dart - REVIEW: 6-8-3-3-3 (أ) p.6-91 بيطلب تركيز تسليح رأسي عند كل نهاية م
  'a13a5200b759',
  // seismic_engine.dart - θ = ${_n(thetaMax, 3)} في الدور $thetaLevel — ${switch (band) {   
  '1df4e5fd12d7',
  // slab_engine.dart - cl 6-2-1-2-3 item 1, pp 6-6 to 6-7. REVIEW: the steel class is tak
  'a1cea1814ad6',
  // combined_footing_rigidity.dart - beta = (K_r b/(4 E_c I))^(1/4), Eq [6-60b]; under the limit is rig
  'a3e17b62e1d9',
  // flat_slab.dart - 6-2-5-2-e, p.6-19: with no drop panel the column strip is half 
  'a426f264fc11',
  // panelled_beams.dart - 6-2-4 p.6-16 prints no coefficient for a perimeter beam. The 
  'a53a6147dfc7',
  // column_seismic_detail.dart - Limited ductility - cl 6-8-2-2-3, p.6-84
  'a54a4f1cd906',
  // walls_engine.dart - 6-5-2-1-2-ج: ${ar(gate.toStringAsFixed(0))} مم.
  'a578276fa855',
  // beam_engine.dart - design does not use it (cl 6-3-1-8 / 6-3-1-9)
  'a5cf479aad4c',
  // stair_detailing.dart - ${(minPct * 100).toStringAsFixed(3)}% b t_av, item 1 of 6-2-1-2-3;
  'a6da31618b2f',
  // ribbed_slab.dart - The bearing is ${bearingMm!.toStringAsFixed(0)} mm. 6-2-2-4 
  'a70ea0f60c4f',
  // torsion_engine.dart - that stood here is not printed: 4-2-1-2 has lettered sub-clauses 
  'a84bd1d187f7',
  // flat_slab.dart - 6-2-5-2-b, p.6-18: the larger of a twentieth of the panel, a 
  'a8cf9445038a',
  // stair_detailing.dart - SEISMIC: the stair is not checked for seismic action. ECP 6-8-1-1 
  'a8f36b6e6109',
  // panelled_beams.dart - the yield-line method of 6-2-1-4 p.6-10 (Eq [6-10]).
  'a96bf0b49282',
  // schedule_engine.dart - cl 4-2-5-3-1: 1.00 x (Mu/Qu) + la = {0} mm against the larger of h
  'aa321e9fc0e9',
  // torsion_engine.dart - only, and the item 4 on p.4-2 is 4-2-1-1-4 - design steel stresses
  'abccbbbb6e34',
  // stair_detailing.dart - for w_max; Ec from Eq [2-1] on 2-23
  'abf84b504d20',
  // circular_column.dart - not more than 15 bar diameters and not more than 200 mm (cl 6-5-5-
  'aced3cd2f2b8',
  // ribbed_slab.dart - flexure: the app\'s flexureAs at b = rib width; minimum: 6-2-1-2-3
  'adbd4768a98b',
  // slab_thickness_path.dart - Eq 4-82, cl. 4-3-1-3-2, its five readable conditions standing
  'add441892275',
  // seismic_frame_geometry.dart - cl 6-8-2-1(a) p.6-81: the distance between the beam axis and the c
  'af5e8e98debf',
  // slab_clause_checks.dart - Top mesh, short direction, item 9 of 6-2-1-2-3
  'b0ff8d8d55c0',
  // flat_slab.dart - 6-2-5-2-e, p.6-19 takes the column strip as the drop panel\'s own 
  'b190e3c1d639',
  // stair_detailing.dart - under the live load alone not more than L/360 (cl. 4-3-1-2 item 
  'b3e677472453',
  // beam_engine.dart - frames and cl 6-8-2-3-1 for adequate ones. The ordinary shear 
  'b428a2682b81',
  // beam_engine.dart - not applicable: this is a column rule, cl 6-8-2-2-3(a), 
  'b456397bdded',
  // stair_detailing.dart - 6-2-1-2-3 item 7 on printed 6-7 (PDF 198): not less than a fifth 
  'b50d053ec8d7',
  // stair_detailing.dart - the main steel. Item 5 of 6-2-1-2-3 on printed 6-7 (PDF 198) sets 
  'b523e85c2c43',
  // portal_frame_engine.dart - the joint is not confined by the 0.75 condition of 6-6-2 item 7, s
  'b68fbfe11139',
  // column_seismic_detail.dart - One row per requirement cl 6-8-2-2-3 sets on a column, with the 
  'b6b9ed2f6d32',
  // footing_engine.dart - compression and the 40 phi floor of cl 4-2-5-1-ج, p.4-51, 
  'b8481b5d8772',
  // panelled_beams.dart - grid on slide 4 and prints no coefficients; 6-2-4 p.6-16 is silent
  'b85b5a049005',
  // stair_shear.dart - معادلة [4-29] في 4-19؛ البلاطات بتقاوم القص بالخرسانة لوحدها، 4-2-
  'b87b58e93115',
  // wind_special.dart - min(1 + 0.75 e, 1.20), 7-6-10
  'bb564a5a801a',
  // wall_engine.dart - clear span / total depth = $couplingRatio >= 4, so the beam satisf
  // stair_detailing.dart - 6-2-1-2-1 to 6-2-1-2-3; anchorage into the beam Ld with a 90 deg 
  'bc8417a1dd90',
  // column_interaction.dart - minimum (cl. 6-4-7(a), p.6-55)
  'bcb370622b9b',
  // slab_engine.dart - }/${divisor.toStringAsFixed(0)}, cl. $clause, p $page
  'bcbadfd80f71',
  // beam_engine.dart - governs (cl 6-3-1-9 (5) and (6), printed p.6-39)
  'bd7661f96ab7',
  // wall_engine.dart - ; ties per 6-8-2-2-3 and the bars run into the wall by the tension
  'be2698b1e2cf',
  // wall_engine.dart - 6-8-2-2-2-1. والتلاتة دول مش حسابات والمحرك مابيتحققش منهم، 
  // beam_engine.dart - clause applies: cl 6-8-2-2-2 is written for limited ductility 
  'bfa36d6fd506',
  // stair_detailing.dart - (Eq [4-75]), the sustained part times alpha = xi/(1 + 50 mu-prime)
  'c02ef5fa7f13',
  // wall_engine.dart - cl 6-8-3-6, p.6-93: state UNDETERMINED - nobody has said whether t
  'c206de61ad93',
  // wall_engine.dart - REVIEW: enter t, L and rho | 6-8-3-3-1, p.6-91
  'c4075a134aa0',
  // seismic_engine.dart - ${_n(ro, 2)} — المعامل ده مدخل المشروع، والبند 8-8-2-4 
  'c5e4dc7308b0',
  // slab_thickness_path.dart - the span/depth minimum, cl. 6-2-1-3-2, which holds بأية حال; 
  'c7ad7ff8dfd3',
  // walls_engine.dart - بكانات حسب 6-8-2-3-2. والبند مش بيحدد نسبة ولا قطر للتركيز، والمحر
  'cb38cee16403',
  // wall_engine.dart - displacement, and transverse ties to 6-8-2-2-2 or 6-8-2-2-2-1. A 
  'cb79d4de84d2',
  // wall_engine.dart - 6-8-3-3-1, p.6-91: >= 10 mm and <= 200 mm
  'cb800dc503a4',
  // bar_schedules.dart - where 12 d gave 192). The 640 is the floor 4-2-5-1-ج sets on print
  'ccb80a203229',
  // panelled_beams.dart - The factors are 3-2-1-1 p.3-2: $factors. 6-2-4 p.6-16 prints no 
  'cdaeb0dce359',
  // wall_engine.dart - cl 6-8-3-6, p.6-93: state NOT APPLICABLE - the wall was taken as p
  'ce0944f6627f',
  // beam_design.dart - check for lateral slenderness (cl 6-3-1-7, p.6-38)
  'cecedaf60eaf',
  // panelled_beams.dart - 1/(1+g^4), g = span ratio. 6-2-4 p.6-16 prints no distribution 
  'd0136224720e',
  // slab_clause_checks.dart - its tension zone against the ${_mm(lap)} mm tension lap 4-2-5 puts
  'd149cc02ec50',
  // walls_engine.dart - محتاج: قطر الأسياخ الرأسية وتباعدها (مم) — 6-8-3-3-1 (ب) p.6-91: ا
  'd163721062a9',
  // deep_beam_engine.dart - 4-2-2-7-1-ك is written for and not a threshold the clause prints, 
  'd1bd93fad942',
  // strut_and_tie_engine.dart - F_cn = A_cn f_cd, Eq [6-73]; beta_n = 
  'd288ad1284e7',
  // beam_design.dart - cl 6-8-2-2-2: no seismic stirrup limits were computed for this row
  'd462f377e19f',
  // schedule_engine.dart - ld under each row is the code length against what the bar has: cl 
  'd4675184a06c',
  // wind_engine.dart - the mean level of the top storey, 7-5-5-a: 
  'd48490c4b2ef',
  // seismic_frame_geometry.dart - cl 6-8-2-1(b) p.6-81: the beam width {0} against {1}, the lesser o
  'd5ded4ae0a74',
  // slab_clause_checks.dart - Bar extension past the tension zone, item 2 of 6-2-1-2-3
  'd66fa6c472ae',
  // beam_engine.dart - cl 6-8-2-2-2 (ج), p.6-84 sets the design shear from the 
  'd707eb83ca8b',
  // wind_special.dart - Clause 7-6-9 says to take the forces together or each on its own i
  'd70fdbd74906',
  // beam_engine.dart - and cl 6-8-2-3-1 (adequate) at 150 mm, and the engine will not pic
  'd721615a4adf',
  // stair_detailing.dart - Eq [4-85] eps_sm; table 4-11 (4-68) for the section, table 4-12 (4
  'd824a1d01f9d',
  // seismic_engine.dart - ${agFloored ? " (أرضية 8-4-2-1-4 p.120: a_g لا تقل عن 0.15)" : ""}
  'da3dc29b2975',
  // ribbed_slab.dart - 6-2-1-1-1 p.6-3: the greater of the clear span plus the slab thick
  'da80b114faa7',
  // seismic_engine.dart - إطار عادي — من غير تفاصيل 6-8-2-2
  'db0c8b95b30b',
  // ribbed_slab.dart - The blocks are not effective statically (6-2-2-1 p.6-14), so the 
  'dc340c5773e7',
  // walls_engine.dart - 6-8-3-3-1 (أ) p.6-91: الرأسي الموزع الكلي على الوشين ≥ 0٫25٪ من ال
  'dcf348c6dbda',
  // column_seismic_detail.dart - Stated as not seismic: cl 6-8-2-2-3 and cl 6-8-2-3-2 do not apply,
  'dd2d322ff849',
  // slab_two_way.dart - CODE-VERIFIED: plate coefficients ECP 203-2025 Table 6-1, cl 6-3-1
  'dec7f3afdc33',
  // wall_engine.dart - 6-8-3-3-2, p.6-91: >= 10 mm and <= 200 mm
  'dee544687d27',
  // footing_engine.dart - tension (cl 4-2-5-1, Eq 4-66, p.4-50; beta 0.75, Table 4-8, 
  'e099ecf0f7bd',
  // steel_quantities.dart - stops (cl 4-2-5-3-a); stock ${barStockLengthM.toStringAsFixed(0)} 
  'e17e281cc8a0',
  // frame_joint_checks.dart - columns is clause 6-8-2-2-3 (p.6-84), which asks about stirrup 
  'e1f737387aeb',
  // wind_special.dart - 7-6-6, p. 7-98: ${ci.label}
  'e25337b58fa2',
  // stair_detailing.dart - Eq [4-81] for the steel grade; waiver stated in 6-2-1-2-1 item 1 o
  'e274f6977654',
  // wind_special.dart - the distribution rule of 7-6-8, p. 7-100
  'e27bbc433559',
  // frame_joint_checks.dart - الإطار معلن محدود المطاولة، والحاكم على أعمدة ده البند 6-8-2-2-3 
  'e27dfe1d7538',
  // stair_detailing.dart - a metre (the page prints four), the slab minimum of 6-2-1-2-3 
  'e444920c22a5',
  // stair_detailing.dart - cl. 4-2-1-2-1, Eq [4-1] on printed 4-4 (PDF 84): 
  'e5268f4d6ee4',
  // seismic_engine.dart - إطار خاص — مطاولية كافية 6-8-2-3
  'e8e2b1721665',
  // walls_engine.dart - البوابة الأصغر. لو الحائط اتقال إنه مش زلزالي، بيرجع لبوابة 6-5-2-
  'eaf37f0e7a51',
  // wall_engine.dart - نسبة البحر الخالص للسمك = $couplingRatio بين 2 و4 → يجوز 6-8-3-1 أ
  // wall_engine.dart - 6-8-3-7: $couplingBranchAr · $couplingDetailAr
  'eb2a91861b70',
  // stair_detailing.dart - minimum steel, 6-2-1-3 item 6: the section needs it even where 
  'ef1041837c2a',
  // beam_engine.dart - required (cl 6-3-1-9 (2), 0.30 per cent of the slab section)
  'ef15cde1850d',
  // seismic_engine.dart - and type (2) together (8-4-2-1-3 p.120). Both are computed: type (
  'efa3b5342888',
  // panelled_beams.dart - The code minimum is the ratio of 6-2-1-2-3 pp.6-6 to 6-7, which th
  'f12ccad40c32',
  // bar_schedules.dart - bar in 4-2-5-1, printed 4-51, the greater of 40 phi and 300 mm, so
  'f1fac80f8904',
  // flat_slab.dart - 6-2-5-6, p.6-24: the live load not over twice the dead load
  'f297427fde01',
  // stair_shear.dart - (4-2-2-2)، فاللي بيتحرك هو السماكة مش الكانات
  'f2ce0ca49a06',
  // slab_clause_checks.dart - Top mesh, long direction, item 9 of 6-2-1-2-3
  'f3e6f1671175',
  // panelled_beams.dart - floor is the code: 4-3-1-3-2 p.4-66. The cover is table (4-13) 
  'f490547a17d1',
  // combined_footing_rigidity.dart - flexible: 6-7-3-3 sends the footing to a stiffness model and names
  'f49e66647114',
  // ribbed_slab.dart - space between ribs, ${f.clause}; mesh: 6-2-2-2 p.6-14, 3 phi 6 per
  'f4f60b0fa18f',
  // layout_engine.dart - cl. 6-2-1-3-2 (p. 6-7, a/35 to a/45 by continuity) for a two-way p
  'f5cf25d59958',
  // wall_engine.dart - cl 6-8-3-6, p.6-93: state NOT VERIFIED - the wall was stated as ou
  'f7c159a2b859',
  // stair_deflection.dart - under the sustained part {13}, alpha = {14} (Eq [4-73], xi = 2.00,
  'f7fb6e1c0e76',
  // column_seismic_detail.dart - clause applies: cl 6-8-2-2-3 is written for limited-ductility 
  'f84eb9eed6f8',
  // stair_detailing.dart - cl. 4-3-1-2 item ب on printed 4-63 for L/360 under the live load
  'e7e88477a317',
  // wall_engine.dart - may take 6-8-3-1 or the two crossing sets (item ج, p.6-94)
  // pile_cap_engine.dart - cl 6-7-1 item 5 (printed p.6-69): 400 mm or the smaller column 
  'f8a2c4eea8d1',
  // slab_clause_checks.dart - والرباط اللي 4-2-5 بيطلبه على سيخ ${_mm(barMm)} مم مشدود = ${_mm(l
  'f924ed42fb4f',
  // walls_engine.dart -  · و6-5-2-2 طالب ${fmt(m.horizontal65Pct, 2)}٪ = ${fmt(m.horizonta
  'f9581b650d20',
  // doubly_reinforced.dart - and Eq [4-6] asks for ${asPrime.toStringAsFixed(1)} mm2 
  'fad039f9b065',
  // stair_engine.dart - 0.2 As, item 7 of 6-2-1-2-3 on printed 6-7
  'fbe31f18c672',
  // wall_engine.dart - 6-5-2-2-2 and 0.25 % from 6-8-3-3-2 (أ)
  'fc56483df99d',
  // flat_slab.dart - 6-2-5-6, p.6-24: the longer side over the shorter, 1.3 at most
  'fcaafe6f55f4',
  // wall_engine.dart - 6-5-2-2 asks ${seismic.horizontal65Pct.toStringAsFixed(2)} % (p 6-
  'fdc5b082b3a7',
  // The θ that was not computed: the run's own note and the step line it
  // prints, and the row's note on the page. The clause is the one the check
  // belongs to (8-8-2-2 pp.150-151), and the sentences are debt like the rest:
  // no test asserts the wording, only that θ is null and the forces stand.
  // The θ that was not computed: the run's note, the step line it prints, and
  // the clause tail of that line. The clause is the one the check belongs to
  // (8-8-2-2 pp.150-151); the sentences are debt like the rest - no test
  // asserts the wording, only that θ is null and the forces stand.
  '01a4fdfda796',
  'db6311d046b0',
  // wall_engine.dart: clear span / total depth = {0} >= 4, so the beam satisfies 6-8-3-1
  'e121664e7715',
  // wall_engine.dart: clear span / total depth = {0} is between 2 and 4, so the beam ma...
  '893fd4d6336f',
  // column_engine.dart: the four conditions of cl 6-4-2, p.6-41), and the column is not d...
  '90a88c22e0c6',
  // column_engine.dart: four conditions of cl 6-4-2, p.6-41), and the column is not designed
  '5f133731fa77',
  // bar_schedules.dart: 6-2-1-3-4-أ, p.6-9 - the two-way slab clause
  '0127fe6d2f50',
  // column_seismic_detail.dart: effective moments of inertia cl. 6-1 item ي prints for a cracked
  'ecd2e6c728a2',
  // ribbed_slab.dart: CODE | 6-2-2-2 pp.6-14, 6-15: with a live load of 3 kN/m² or less...
  'e21c77b18092',
  // ribbed_slab.dart: 6-2-2-4 p.6-15 sends rib shear to 6-2-1-3-1, the solid two-way
  '99035275c82a',
  // ribbed_slab.dart: metre; perpendicular steel: 6-2-2-2 p.6-14 sends it to «القيم
  '8ad789be51a1',
  // ribbed_slab.dart: المغطاة في البند (6-2-1-3-1)» and 6-2-1-3-1 p.6-7 carries no valu...
  '8d904654a69f',
  // ribbed_slab.dart: only printed numbers for that steel are 6-2-1-3-4-أ p.6-9: a quarter
  'bbba463ce3ce',
  // ribbed_slab.dart: Table (4-10) p.4-65, cl. 4-3-1-3
  '227e4100d870',
  // ribbed_slab.dart: so 6-2-1-2 p.6-4 makes it a two-way panel, and this design is one...
  '226ea80effae',
  // ribbed_slab.dart: panel is the branch of 6-2-2-3, and the long direction\'s steel is
  '5788f3bc2dfd',
  // ribbed_slab.dart: 6-2-2 are what make a panel a ribbed slab, and a panel outside them
  '4385472f26f2',
  // slab_engine.dart: Slabs!M13; the comparison is cover against the greater of the dur...
  '339a80a1eaad',
  // slab_panels_for_model.dart: designs them from the dimensions of 6-2-2 p.6-14, and that is the
  'f31dac069299',
  // walls_engine.dart: s gam_c static const gamS = 1.15; // γs static const sheetCoverMm...
  'c5c60573383d',
  // pile_cap_engine.dart: cl 6-11-3-4 on printed p.6-107, Eq [6-69] and [6-71]:
  '08c8a1b396bf',
  // pile_cap_engine.dart: cl 6-11-4-2 on printed p.6-110, Eq [6-73] and [6-74]:
  'eea87604cde0',
  // pile_cap_engine.dart: cl 6-11-4-2 on printed p.6-110: the same node clause over the
  'aaf09769d9c0',
  // beam_engine.dart: design carries no torsion steel and claims none (cl 4-2-3, p.4-43)
  'c588deb26b43',
  // joint_shear.dart: بند 6-6-2 فقرة 6، ص.6-66، وشكل (30-6) ص.6-68
  'da62a004dc5d',
  // layout_engine.dart: cl 4-3-2 grants the exemption only where the finishes tolerate the
  '538ba78939ab',
  // bar_schedules.dart: beta of the table 6-2-2-3 names
  '0651833efa4e',
  // ribbed_slab.dart: the bay is two-way by 6-2-1-2 p.6-4, so the panel carries ribs in...
  '6d8546c38a56',
  // ribbed_slab.dart: from beta of the table 6-2-2-3 names, and each direction carries its
  '2b92e3f0f278',
  // ribbed_slab.dart: aggregate is not entered for this panel, and 7-3-3-1 item ب p.7-6
  '4ad005618644',
  // ribbed_slab.dart: 6-2-2-2 pp.6-14 and 6-15 is the ONE-WAY ribbed slab: its
  '1f61a4cac73e',
  // ribbed_slab.dart: directions, designed from the alpha and beta of 6-2-2-3, so no
  'fdbb97c3df9d',
  // frame_joint_checks.dart: (ص.⁦6⁩-84)، وهو بيسأل عن مسافات الكانات مش عن الأرقام دي.
  'b0a75ba40d9e',
  // combination_engine.dart: (الزلزالي ÷ 1.40: 8-1-1-أ ص.⁦108⁩)
  '0d87d091e2e7',
  // combination_engine.dart: α = 0٫25 سكني · 0٫50 عام · 1٫00 أحمال طويلة (ص.⁦3⁩-3)،
  'f544bccca732',
  // combination_engine.dart: α = ${alpha!.toStringAsFixed(2)} من نوع المنشأ (203 ص.⁦3⁩-3) —
  '5cad76778c2f',
  // combination_engine.dart: ونفس الإجابة بتغذي ψ_EI في جدول 8-7 ص.⁦1⁩34، فالسؤال واحد.
  '42990e8d5ba0',
  // combination_engine.dart: الرياح والزلزال مش في تركيبة واحدة (203 ص.⁦3-2⁩: «ولا يجوز الجمع بين
  '3c21a16049d9',
  // seismic_detailing.dart: ال300 مم اللي على شيت الكمرة بتاعة العمود في البند (أ) ص.⁦6-86⁩؛
  '20f40a72e8f5',
  // seismic_detailing.dart: المطاولية المحدودة من جدول (8-8) ص.⁦155⁩، والنسبة من البند 6-8-2-...
  'f06fc36da879',
  // seismic_engine.dart: حق الموقع. الحساب هنا على a_g المكتوبة من الخريطة (شكل 8-1 ص.⁦118⁩).
  '983bdf3b03f5',
  // seismic_engine.dart: الحاكمة (الأعلى) من المناطق المذكورة، وده اللي 8-4-1-4 ص.⁦117⁩ بي...
  'f589f2f6f9fa',
  // seismic_engine.dart: ص.⁦151⁩ بيطلب الفحص ومابيديش معامل.
  '314e4e245ab7',
  // aggregate_engine.dart: البند 2-3-4-4 له خمسة فروع ومفيش فيهم \u2066${member.labelAr}\u20...
  '301079086e38',
  // beam_engine.dart: \u2066cl\u2069 4-2-1-2-4-ج: ${mm2.toStringAsFixed(0)} \u2066mm2\u...
  'fc53c8dba6cb',
  // beam_engine.dart: \u2066(cl 4-2-1-2-4-د, printed p.4-8, with its p.4-9 conditions)\...
  'fa8454f645bd',
  // deep_beam_engine.dart: \u2066the\u2069 \u2066floor\u2069 \u2066of\u2069 4-2-2-7-1-ك \u20...
  'f84fc62cf3bf',
  // deep_beam_engine.dart: 0.30 sqrt\u2066(f_cu/gamma_c)\u2069, Eq [4-56-د]
  'f4c471c46a77',
  // deep_beam_engine.dart: q_su = q_u - q_cu\u2066(cracked)\u2069, Eq [4-56-هـ], with q_cu\u...
  '4b58dda3f83b',
  // deep_beam_engine.dart: q_su = q_u - q_cu\u2066(cracked)\u2069, Eq [4-56-هـ], capped at 0.23
  'ff8f097322c4',
  // doubly_reinforced.dart: is the singly reinforced one \u2066(Eq [4-2])\u2069 and cl 4-2-1-...
  'b94e4d26fcd1',
  // doubly_reinforced.dart: p.4-8 [4-6], doubly reinforced \u2066(cl 4-2-1-2-د)\u2069: Mu,max...
  'eefc28e509ba',
  // panelled_math.dart: \u2066cl\u2069 4-2-1-2-4-ج \u2066p.4\u2069-10: ${mm2.toStringAsFi...
  '820bfbe5765b',
  // column_seismic_detail.dart: 6-1 item ي, pp.6-1 and 6-2 \u2066(6-1-7 is not printed)\u2069
  'fb55ef4c960a',
  // joint_shear.dart: clause 6-6-2، PDF p. 256 \u2066(نص صيغة Qju لسه مش عندي)\u2069
  'e2204f7122f2',
  // bar_schedules.dart: ${kSlabMeshMaxSpacingMm.toStringAsFixed(0)} \u2066mm\u2069 \u2066...
  '0d808a1faa7f',
  // seismic_detailing.dart: البند 6-8-2-1 بيربط \u2066R\u2069 بالالتزام باشتراطات \u2066$clau...
  '4c43c7bcb47d',
  // seismic_detailing.dart: فالالتزام مش موجود، واللي ماحققش 6-8-2-2 بياخد \u2066$percent\u20...
  'a42521eabd3a',
  // seismic_engine.dart: جدول \u2066(8-2-b)\u2069 ص.⁦119⁩ بيطبع أكتر من منطقة للمحافظة دي،...
  '3eaddb41d3d3',
  // seismic_engine.dart: a_g المكتوبة هي الحاكمة، وجدول \u2066(8-2-a)\u2069 ص.⁦116⁩ بيطبع ...
  'a0aa9af38a5e',
  // seismic_engine.dart: a_g المكتوبة مطابقة لجدول \u2066(8-2-a)\u2069 ص.⁦116⁩ للمحافظة دي.
  '0d50c77feee4',
  // seismic_engine.dart: جدول \u2066(8-2-b)\u2069 ص.⁦119⁩ بيطبع أكتر من منطقة للمحافظة دي،...
  '8ef7274c836d',
  // seismic_engine.dart: محتاج تحليل ديناميكي زمني \u2066(8-4-3 p.126)\u2069.
  '42247a9ed83f',
  // seismic_engine.dart: والنوع (2) مع بعض \u2066(8-4-2-1-3 p.120)\u2069. اتحسب الاتنين:
  'd82760870027',
  // seismic_engine.dart: وعدد الأدوار \u2066$storeyCount\u2069 \u2066(8-7-3-2-2 \u2066p.13...
  '8d56a64b175b',
  // seismic_engine.dart: 1/(1−θ) = ${_n(amplification, 3)} \u2066(8-8-2-2 بند 3 \u2066p.15...
  '17a57a5f7194',
  // seismic_engine.dart: \u2066(8-8-3-2 \u2066p.154\u2069 · ν = ${_n(driftReductionFactor,...
  '4a9735f93f86',
  // seismic_engine.dart: الخوازيق \u2066R\u2069 = ${_n(pileR, 1)} \u2066(8-8-2-6 \u2066p.1...
  '259023dcb0aa',
  // slab_clause_checks.dart: 4-2-5 puts on it (\u2066L_b\u2069 = ${_mm(lap)} mm). The schedule...
  'c93ca90526b4',
  // slab_engine.dart: cov_s = MAX\u2066(durability, fire)\u2069, بند 2-4-4-3-2-1، جدول ...
  '7aa08d23ca15',
  // slab_top_mesh.dart: شبكة علوية بند 9 (ص.⁦6⁩-7): مطلوب ${_f(requiredMm2PerM)} مم²/م — ...
  'cda7f70fd3ac',
  // stair_detailing.dart: table 4-10 clause ب, Eq [4-81], printed 4-65 \u2066(PDF 145)\u2069
  '690f4cb57959',
  // stair_engine.dart: span / 35, 6-2-1-2-1 on printed 6-9 — thicker than [6-6ج] \u2066(...
  '16b92ca5b73b',
  // stair_engine.dart: span / 30 for a simply supported slab, 6-2-1-2-1 on printed 6-9 —...
  '2dd75433070f',
  // wall_engine.dart: ${_n(seismic.verticalSeismicMm2)} \u2066mm2\u2069 - 6-8-3-3-1 (أ)...
  '00c8a7e62b89',
  // walls_engine.dart: 6-8-3-3-1 (ب) \u2066p.6\u2069-91: القطر ${fmt(vb, 0)} مم ${m.vert...
  '7f0c47b87616',
  // walls_engine.dart: 6-8-3-3-2 (أ) \u2066p.6\u2069-91: الأفقي الموزع الكلي ≥ 0٫25٪ من ...
  'b80a404ebf79',
  // walls_engine.dart: 6-8-3-3-2 (ب) \u2066p.6\u2069-91: القطر ${fmt(hb, 0)} مم ${m.hori...
  '3f785855ea16',
  // walls_engine.dart: 6-8-3-3-2 (ج) \u2066p.6\u2069-91: واجبة — الرأسي الموزع ${fmt(rho...
  '360487ac9412',
  // wall_engine.dart: cl 6-8-3-3-3 (أ) puts concentrated steel at the intersections and
  '8ce9f3b7d220',
  // wall_engine.dart: an end of this wall meets another wall: {0}. cl 6-8-3-3-3 (a) puts
  'cb1f044543f9',
  // footing_seismic.dart: the horizontal load (by stiffness, 8-7-3-2-3 p.137, with the tors...
  'b6f6a75117e7',
  // footing_seismic.dart: (8-7-3-2-3 item 5, p.137) with the torsional amplification of 8-7...
  'eeb310dc289c',
  // seismic_engine.dart: 8-8-2-4 p.152 asks for 0.90D - E_v, and the number here is higher...
  'e8c0fb1fdc11',
  // seismic_engine.dart: بالجساءات الفعلية \u2066(8-7-3-2-3 p.137)\u2069، وده مش منفذ.
  '20279c099598',
  // seismic_engine.dart: والبديل تحليل مركب متعدد الأنماط \u2066(8-7-3-3 p.139)\u2069 مش م...
  '9ba11ce0725a',
  // seismic_engine.dart: \u2066(8-7-3-3 p.139)\u2069 مش منفذ هنا.
  '829c4b3fabec',
  // seismic_engine.dart: البند 8-8-2-4 p.152 بيطلب الفحصين تحت تركيبات 8-5، فده نقص في الم...
  'd689224a14ca',
  // seismic_engine.dart: of the force (B) is not entered. Clause 8-8-2-4 p.152 asks for both
  'ce536da0f9c8',
  // seismic_engine.dart: The factor is the project\'s input: 8-8-2-4 p.152 asks for the
  '75a074ef21b0',
  // seismic_engine.dart: ${_n(rs, 2)} (8-8-2-4 p.152)
  'b14b4951dcec',
  // stair_shear.dart: المركز في شكل (4-9) مش واصلين. البند 4-2-2 في الكود مكتوب لبلاطة ...
  'dc37678a9fba',
  // wall_clauses.dart: ج. كانات عرضية طبقا للبند 6-8-2-2-2 أو البند 6-8-2-2-2-1 حتى يتكو...
  '9f1ecb764073',
  // wall_engine.dart: share of the storey shear (8-7-3-2-3 item 5, p.137)
  '3d1d7e08c57d',
  // wall_engine.dart: stiffness (8-7-3-2-3 item 5, p.137) with the torsional factor of
  '24bc61dbec53',
  // wall_engine.dart: · وكانات كل مجموعة طبقا للبند 6-8-2-2-3 والأسياخ تمتد جوه الحائط ...
  '583ecaecf56d',
  // slab_concentrated_load.dart: b1/a1 = ${ratio.toStringAsFixed(2)}, above 1.5: cl. 6-2-1-5-2 sen...
  'c79a671c685d',
  // slab_concentrated_load.dart: a line load on a two-way panel is cl. 6-2-1-5-1, p.6-11, which is...
  '361a8c7b4a07',
  // slab_deflection.dart: E_c = {0} N/mm2, the code value 4400 sqrt(fcu): Eq 2-1, cl. 2-3-3-1,
  'f0297ac71105',
  // slab_yield_line.dart: Eq [6-10], the section resistance in the same direction
  '00793af4bd7b',
  // slab_detailing.dart: cl. 6-2-1-3-4-أ, p.6-9: not more than 200 mm between the main
  'cceb5e2d9ddc',
  // slab_detailing.dart: cl. 6-2-1-3-4-أ, p.6-9: at least 5 bars per metre. The same limit
  '37980de58f47',
  // slab_detailing.dart: cl. 6-2-1-3-4-أ, p.6-9: the secondary direction is at least a
  '898d38c3920e',
  // slab_detailing.dart: Positive steel cut next to a continuous edge · 6-2-1-3-4-ب
  'e1a53092780e',
  // shrinkage_steel.dart: Eq [6-61-b] asks for 0.3 f_ctr/f_y and the steel grade is not held
  'b9ae75992506',
  // shrinkage_steel.dart: 0.3 f_ctr/f_y of it, Eq [6-61-b] on p.6-76, {0} mm2 a metre
  '06515d0fe7a3',
  // ribbed_slab.dart: shift of cl 4-2-5-4 item أ (${shift.toStringAsFixed(0)} mm at an
  'f62667d1d873',
};

const Set<String> kTestedClauseNoteHashes = {
  // Two hashes left this set: 595944acc488 and 79a83fad315d were asserted by a
  // test, and the bidi pass re-keyed the notes under them with no comment
  // recorded that said which sentence each one was. They are counted as bare
  // debt until the test that asserts them is pointed at the note again - a
  // promise cannot be left "asserted" against a hash no note produces.
  // wall_engine.dart - 6-8-3-5: the no-shear sentence and the pass/fail numbers
  // are asserted in wall_seismic_ties_ends_test
  'a53a7b0af5c3',
  // wall_engine.dart - 6-8-3-3-3: asserted in wall_seismic_ties_ends_test
  '823e24f8b05c',
  '6900df8c56e0',
  '0b654cdea59e',
  '0d7b37ee32e8',
  '0e1f57131025',
  '21ab97733368',
  '29225ee32d8e',
  '4b58dda3f83b',
  '4c639a937797',
  '91e31da0c9be',
  'ccb80a203229',
  'f1fac80f8904',
  'f4c471c46a77',
  'ff8f097322c4',
};

/// Notes that are somebody else's, with the owner and the reason.
const Map<String, ({String who, String why})> kRegisteredDebt = {
  // The seismic engine's bare promises, one by one, on 29 December. Each
  // entry names the clause and the printed page the fragment cites; the pages
  // here are the 202 edition's own numbering, which is what these sentences
  // carry.
  'e8c0fb1fdc11': (
    who: 'seismic_engine.dart',
    why: 'the comparison against 8-8-2-4 p.152\'s 0.90D - E_v, and the sentence that says the number here is higher',
  ),
  '20279c099598': (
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
  '9ba11ce0725a': (
    who: 'seismic_engine.dart',
    why: 'the modal alternative of 8-7-3-3 p.139, and that it is not implemented here',
  ),
  '3eaddb41d3d3': (
    who: 'seismic_engine.dart',
    why: 'table (8-2-b) p.119 printing more than one zone for the governorate, and the choice inside it',
  ),
  '983bdf3b03f5': (
    who: 'seismic_engine.dart',
    why: 'the computation runs on the a_g written from the map, figure 8-1 p.118',
  ),
  'a0aa9af38a5e': (
    who: 'seismic_engine.dart',
    why: 'the written a_g governing while table (8-2-a) p.116 prints another value for the governorate',
  ),
  '0d50c77feee4': (
    who: 'seismic_engine.dart',
    why: 'the written a_g matching table (8-2-a) p.116',
  ),
  '8ef7274c836d': (
    who: 'seismic_engine.dart',
    why: 'the engine taking one zone of table (8-2-b) p.119',
  ),
  'f589f2f6f9fa': (
    who: 'seismic_engine.dart',
    why: 'the governing, highest, zone of table (8-2-b), which is what 8-4-1-4 p.117 asks for',
  ),
  '10736737cc5e': (
    who: 'seismic_engine.dart',
    why: 'the same sentence in English: design on the maximum of 8-4-1-4 p.117',
  ),
  'da3dc29b2975': (
    who: 'seismic_engine.dart',
    why: 'the floor of 8-4-2-1-4 p.120: a_g not below 0.15',
  ),
  '42247a9ed83f': (
    who: 'seismic_engine.dart',
    why: 'the time-history analysis 8-4-3 p.126 requires',
  ),
  'd82760870027': (
    who: 'seismic_engine.dart',
    why: 'types (1) and (2) of 8-4-2-1-3 p.120 computed together, in Arabic',
  ),
  'efa3b5342888': (
    who: 'seismic_engine.dart',
    why: 'the same sentence in English: types (1) and (2) both computed',
  ),
  '829c4b3fabec': (
    who: 'seismic_engine.dart',
    why: 'the alternative of 8-7-3-3 p.139, and that it is not implemented here',
  ),
  '8d56a64b175b': (
    who: 'seismic_engine.dart',
    why: 'the storey count inside the 8-7-3-2-2 p.137 formula',
  ),
  '7f8ed32bdde7': (
    who: 'seismic_engine.dart',
    why: 'the cracked-section stiffnesses of 8-7-1 p.134 applied to the model',
  ),
  '5c7869dfd8ad': (
    who: 'seismic_engine.dart',
    why: 'the vertical loads and the 8-7-3 horizontal forces, and the iteration',
  ),
  '17a57a5f7194': (
    who: 'seismic_engine.dart',
    why: 'the amplification 1/(1-theta) of 8-8-2-2 item 3 p.151, in Arabic',
  ),
  '4eee651fb97b': (
    who: 'seismic_engine.dart',
    why: 'the same amplification in English: 1/(1-theta) of 8-8-2-2 item 3 p.151',
  ),
  'f3c254915597': (
    who: 'seismic_engine.dart',
    why: 'the drift reduction nu of 8-8-3-2 p.154, from table 8-10 - the note is '
        'Arabic now and the English twin left the source, so one entry stands for '
        'the one note',
  ),
  'd689224a14ca': (
    who: 'seismic_engine.dart',
    why: 'the sentence that says 8-8-2-4 p.151 asks for both checks under the 8-5 combinations, so this is a gap in the output and not a pass',
  ),
  'ce536da0f9c8': (
    who: 'seismic_engine.dart',
    why: 'the same gap in English: clause 8-8-2-4 p.151 asks for both',
  ),
  'c5e4dc7308b0': (
    who: 'seismic_engine.dart',
    why: 'the factor is the project\'s input, as 8-8-2-4 p.151 asks, in Arabic',
  ),
  '314e4e245ab7': (
    who: 'seismic_engine.dart',
    why: '8-8-2-4 p.151 asks for the check and gives no factor',
  ),
  '75a074ef21b0': (
    who: 'seismic_engine.dart',
    why: 'the same sentence in English: the factor is the project\'s input',
  ),
  'b14b4951dcec': (
    who: 'seismic_engine.dart',
    why: 'the factor\'s value against 8-8-2-4 p.151',
  ),
  '01a4fdfda796': (
    who: 'seismic_engine.dart',
    why: 'the theta band of 8-8-2-2 pp.150-151 and what each band means',
  ),
  '259023dcb0aa': (
    who: 'seismic_engine.dart',
    why: 'the pile resistance R of 8-8-2-6 p.152',
  ),
  '1df4e5fd12d7': (
    who: 'seismic_engine.dart',
    why: 'the elastic drift d_r of 8-8-2-2 p.150 and the forces below it',
  ),
  'db6311d046b0': (
    who: 'seismic_engine.dart',
    why: 'the sentence that says the drift is verified against 8-8-2-2 pp.150-151',
  ),
  // The wall's bare promises, one by one, on 29 December. The wall is the one
  // element the shear distribution does not carry yet, so its sentences are
  // read next: each entry says which clause the fragment promises and on which
  // page, and none of them is asserted.
  // The rows that cannot judge - «REVIEW: enter t, L and rho».
  //
  // A row that says it has no input is not a row that compared and failed: the
  // first says «I do not know», the second says «I know and there is no
  // evidence». Mixing them in one bucket is what empties REVIEW of meaning.
  // They stay in the debt register because the sentence is real, and each
  // carries `unstated - the row cannot judge`, so that when the check model
  // grows its third state (LimitKind.unstated, which enters no ratio at all)
  // they move in one step and in one place.
  'c4075a134aa0': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-8-3-3-1 p.6-91 cannot be judged before t, L and rho are entered',
  ),
  '00c8a7e62b89': (
    who: 'wall_engine.dart',
    why: 'the vertical steel against 6-8-3-3-1 item أ alone, and what it is judged on',
  ),
  '1c8365bfb641': (
    who: 'wall_engine.dart',
    why: 'the 0.25 % of 6-8-3-3-1 turned into an area, p.6-91',
  ),
  '3aa137323a91': (
    who: 'wall_engine.dart',
    why: 'the bar diameter and spacing limits of 6-8-3-3-1 on p.6-91',
  ),
  'cb800dc503a4': (
    who: 'wall_engine.dart',
    why: 'the same two limits of 6-8-3-3-1, second fragment',
  ),
  '99fa9efb6294': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-8-3-3-2 p.6-91 cannot be judged before t and L are entered',
  ),
  'fdc5b082b3a7': (
    who: 'wall_engine.dart',
    why: 'the horizontal steel 6-5-2-2 asks for on p.6-62',
  ),
  '50ccc8fd34ba': (
    who: 'wall_engine.dart',
    why: 'the 0.25 % of 6-8-3-3-2 on p.6-91 and the sentence that says it is not checked against a provided area',
  ),
  '570d06adfcb1': (
    who: 'wall_engine.dart',
    why: 'the bar diameter and spacing limits of 6-8-3-3-2 on p.6-91',
  ),
  'dee544687d27': (
    who: 'wall_engine.dart',
    why: 'the same two limits of 6-8-3-3-2, second fragment',
  ),
  '073bc5525345': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-8-3-3-2 p.6-91 cannot be judged before t, L and rho are entered',
  ),
  '9532ce5c8283': (
    who: 'wall_engine.dart',
    why: 'the 1 % the ties item of 6-8-3-3-2 asks for on p.6-91',
  ),
  '69f1a91b38d9': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-5-2-2-1 p.6-61 cannot be judged before t, L and rho are entered',
  ),
  '9a21437797c3': (
    who: 'wall_engine.dart',
    why: 'the vertical steel of 6-5-2-2-1 on p.6-61',
  ),
  '6b26c73e841c': (
    who: 'wall_engine.dart',
    why: 'the vertical steel of 6-5-2-2-1 and the concentrated bars the reader must enter',
  ),
  '6846a88fbab0': (
    who: 'wall_engine.dart',
    why: 'unstated - the row cannot judge: 6-8-3-5 p.6-92 cannot be judged before t, L, H and rho % are entered',
  ),
  '9846186fa943': (
    who: 'wall_engine.dart',
    why: 'the moment capacity row failing against 6-4-4 and the design moments',
  ),
  'ce0944f6627f': (
    who: 'wall_engine.dart',
    why: 'the state row of 6-8-3-6 on p.6-93: NOT APPLICABLE, and why the wall was taken as part of another element',
  ),
  'c206de61ad93': (
    who: 'wall_engine.dart',
    why: 'the state row of 6-8-3-6: UNDETERMINED, because nobody has said whether the wall carries its share',
  ),
  'cb79d4de84d2': (
    who: 'wall_engine.dart',
    why: 'the boundary element\'s ties to 6-8-2-2-2 or 6-8-2-2-2-1 and the displacement it needs',
  ),
  '2a13bdbc08f1': (
    who: 'wall_engine.dart',
    why: 'the state row of 6-8-3-6: MET',
  ),
  'f7c159a2b859': (
    who: 'wall_engine.dart',
    why: 'the state row of 6-8-3-6: NOT VERIFIED, because the wall was stated as outside its scope',
  ),
  '2b91ed4206e6': (
    who: 'wall_engine.dart',
    why: 'the same ties sentence, in the fragment that says none of the three is met',
  ),
  'e121664e7715': (
    who: 'wall_engine.dart',
    why: 'the clear span over total depth >= 4, and the beam satisfying 6-8-3-1 on that ratio',
  ),
  '893fd4d6336f': (
    who: 'wall_engine.dart',
    why: 'the same ratio between 2 and 4, where the beam may take 6-8-3-1 or the two crossing sets of item ج on p.6-94',
  ),
  'be2698b1e2cf': (
    who: 'wall_engine.dart',
    why: 'the ties of 6-8-2-2-3 and the bars running into the wall by the tension anchorage',
  ),
  '583ecaecf56d': (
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
  'fc56483df99d': (
    who: 'wall_engine.dart',
    why: '6-5-2-2-2 and the 0.25 % of 6-8-3-3-2 item أ',
  ),
  '09bc717605e4': (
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
  // The stair's bare promises, one by one, on 29 December. The stair is the
  // screen the user reads first, so its sentences are registered before the
  // rest: each entry says what the fragment promises, and none of them is
  // asserted yet. Reading the clause is the debt; a number is not what these
  // sentences carry.
  'bc8417a1dd90': (
    who: 'stair_detailing.dart',
    why: 'the anchorage sentence: Ld into the beam with a 90 degree hook, citing 6-2-1-2-1 to 6-2-1-2-3',
  ),
  '7a6286e1e77f': (
    who: 'stair_detailing.dart',
    why: 'item 7 of 6-2-1-2-3 and its five-bar module floor, as the reason the bar count is what it is',
  ),
  'e444920c22a5': (
    who: 'stair_detailing.dart',
    why: 'the bar-count sentence: the page prints four a metre and the app carries the slab minimum of 6-2-1-2-3',
  ),
  'ef1041837c2a': (
    who: 'stair_detailing.dart',
    why: 'the minimum-steel row\'s reason: 6-2-1-3 item 6 applies even where the section asks for less',
  ),
  '009248a3b0c6': (
    who: 'stair_detailing.dart',
    why: 'the same three clauses applied to the cantilever moment',
  ),
  '9371b6c8d025': (
    who: 'stair_detailing.dart',
    why: '6-2-1-2-3 item 4 on p.6-7: the greatest spacing of the main bars',
  ),
  'a8f36b6e6109': (
    who: 'stair_detailing.dart',
    why: 'the sentence that says the stair is not checked for seismic action, and names 6-8-1-1',
  ),
  '6914e6ae0de2': (
    who: 'stair_detailing.dart',
    why: 'where the main steel area comes from: the one-way slab design of 6-2-1-2-1 to -3',
  ),
  '85894dd12aae': (
    who: 'stair_detailing.dart',
    why: 'the landing\'s steel, designed as a one-way slab on the landing span by the same three clauses',
  ),
  '018fee5b4f59': (
    who: 'stair_detailing.dart',
    why: 'the shear-section rule of 4-2-2-1-3 on p.4-19',
  ),
  'b87b58e93115': (
    who: 'stair_detailing.dart',
    why: 'the concrete shear stress of Eq [4-29] and the section 4-2-2-1-1 takes it at',
  ),
  'e5268f4d6ee4': (
    who: 'stair_detailing.dart',
    why: 'the flexural steel equation of 4-2-1-2-1, Eq [4-1] on p.4-4',
  ),
  '674ea185439f': (
    who: 'stair_detailing.dart',
    why: 'the arithmetic that turns Eq [4-1] at a = d into the least depth d^2 >= 2M/(f_cd b)',
  ),
  '0ec2f6683283': (
    who: 'stair_detailing.dart',
    why: '6-2-1-2-3 item 1, read across pp.6-6 and 6-7',
  ),
  '5647d51efe20': (
    who: 'stair_detailing.dart',
    why: 'the steel above the minimum is Eq [4-1] of 4-2-1-2-1',
  ),
  '172257b300f7': (
    who: 'stair_detailing.dart',
    why: '6-2-1-2-3 item 5 on p.6-7: the area of steel it sets',
  ),
  '2af0bb957af0': (
    who: 'stair_detailing.dart',
    why: 'the same item 4 spacing, in the sentence that compares it with what is drawn',
  ),
  'b523e85c2c43': (
    who: 'stair_detailing.dart',
    why: 'item 5 setting the area against the main steel, second fragment',
  ),
  'b50d053ec8d7': (
    who: 'stair_detailing.dart',
    why: 'item 7\'s floor of a fifth of the main steel',
  ),
  'a6da31618b2f': (
    who: 'stair_detailing.dart',
    why: 'the printed minimum ratio against b t_av, item 1 of 6-2-1-2-3',
  ),
  '377e8faed1de': (
    who: 'stair_detailing.dart',
    why: 'table 4-10 read through Eq [4-81]\'s ratio 0.40 + f_y/700',
  ),
  '690f4cb57959': (
    who: 'stair_detailing.dart',
    why: 'table 4-10 clause ب and Eq [4-81] on p.4-65',
  ),
  'e274f6977654': (
    who: 'stair_detailing.dart',
    why: 'the waiver of the deflection check: Eq [4-81] by steel grade, stated in 6-2-1-2-1 item 1',
  ),
  '86ecc8862b97': (
    who: 'stair_detailing.dart',
    why: '4-3-1-3-1 requiring the deflection calculation',
  ),
  '261eb97781ef': (
    who: 'stair_detailing.dart',
    why: 'the limits of Eq [4-74]: L/250, and L/450 for a cantilever',
  ),
  'c02ef5fa7f13': (
    who: 'stair_detailing.dart',
    why: 'the sustained part of Eq [4-75] times alpha',
  ),
  '56e53629f26d': (
    who: 'stair_detailing.dart',
    why: 'the Arabic sentence of the exemption row: the member is not exempt and 4-3-1-3-1 requires the calculation',
  ),
  '8cc988b9c09a': (
    who: 'stair_detailing.dart',
    why: 'the two citations the exemption row carries: table 4-10 p.4-65 and 4-3-1-3-1 p.4-60',
  ),
  '1c8735a19bad': (
    who: 'stair_detailing.dart',
    why: 'the English sentence of the same exemption row',
  ),
  '9018b93ffab7': (
    who: 'stair_detailing.dart',
    why: 'the Arabic sentence of the exemption row\'s calculation, second fragment',
  ),
  '5c0222f1f6c6': (
    who: 'stair_detailing.dart',
    why: 'the equations behind the deflection: [4-73] to [4-76], and [4-70]/[4-71] for I_e and M_cr',
  ),
  '8572b7006632': (
    who: 'stair_detailing.dart',
    why: 'Ec from Eq [2-1] on p.2-23',
  ),
  '561e0a96f63e': (
    who: 'stair_detailing.dart',
    why: 'the crack-width clause 4-3-2 and its equations [4-83] and [4-84]',
  ),
  'd824a1d01f9d': (
    who: 'stair_detailing.dart',
    why: 'Eq [4-85] and the two tables the section and the limit come from, 4-11 and 4-12',
  ),
  'abf84b504d20': (
    who: 'stair_detailing.dart',
    why: 'the limit w_max and the Ec it is computed with',
  ),
  '432cf286dad3': (
    who: 'stair_detailing.dart',
    why: 'the Arabic sentence saying the exposure section of table 4-11 is not stated for this stair',
  ),
  '24d237d5e536': (
    who: 'stair_detailing.dart',
    why: 'the printed comparison against the table 4-11 section, on the moment',
  ),
  '3016049a0c51': (
    who: 'stair_detailing.dart',
    why: 'the lap row\'s citation of 4-2-5-4-1',
  ),
  // The one that closes the ceiling at 366 on the merged tree: 405 notes, 17
  // asserted, 21 owned, 366 bare. This sentence is debt in its own words - it
  // says the curtailment note in 6-2-2-4 is not read - so there is no number in
  // it to assert until the clause is read.
  '028444235da4': (
    who: 'ribbed_slab.dart',
    why: 'the sentence says 6-2-2-4\'s curtailment note is not read and why '
        'every bar runs the whole span; the debt is reading the clause, and no '
        'number can be asserted before that',
  ),
  // The bay-grid branch's nine clause-citing sentences, listed by the run on
  // the merged tree on 29 December. Each cites a clause with a page and none of
  // them is asserted yet: the sentences are debt with the file that prints them
  // as the owner, which is what this register is for.
  '226ea80effae': (
    who: 'ribbed_slab.dart',
    why: 'the panel is the branch of 6-2-2-3: the sentence names the branch, '
        'the number it decides is not asserted',
  ),
  '227e4100d870': (
    who: 'ribbed_slab.dart',
    why: '6-2-1-2 p.6-4 makes it a two-way panel; the sentence is the reason '
        'the row prints, and no test reads it',
  ),
  '5788f3bc2dfd': (
    who: 'ribbed_slab.dart',
    why: 'the bay is two-way by 6-2-1-2 p.6-4 - the same rule in the other '
        'direction, asserted nowhere',
  ),
  '8ad789be51a1': (
    who: 'ribbed_slab.dart',
    why: '6-2-1-3-1 p.6-7, the spacing the ribbed slab is held to',
  ),
  '8d904654a69f': (
    who: 'ribbed_slab.dart',
    why: '6-2-1-3-4-أ p.6-9, the two-way mesh cap in the ribbed panel',
  ),
  '4385472f26f2': (
    who: 'slab_engine.dart',
    why: 'Slabs!M13, the cover against the greater of two dimensions: the cell '
        'is transcribed, the sentence is not asserted',
  ),
  '339a80a1eaad': (
    who: 'slab_panels_for_model.dart',
    why: 'the dimensions of 6-2-2 p.6-14 that make a panel two-way',
  ),
  'f35ece464d7e': (
    who: 'bar_schedules.dart',
    why: 'the concentrated bars printed as a schedule row; the row is counted, '
        'the sentence about the casting joint is not asserted',
  ),
  'de1352bad0b5': (
    who: 'bar_schedules.dart',
    why: 'the same row, second fragment: 6-8-3-3-3 (د) and 6-8-2-3-2',
  ),
  '4ce78944d05f': (
    who: 'bar_schedules.dart',
    why: 'the tie row: the bar and the spacing are asserted in '
        'wall_seismic_ties_ends_test, the sentence is not',
  ),
  '11e0d1306b39': (
    who: 'wall_engine.dart',
    why: 'the REVIEW row before t and L are entered; the numbers behind it are '
        'asserted, the empty-input wording is not',
  ),
  '6210d14991d9': (
    who: 'stair_detailing.dart',
    why: 'Eq [4-73] cited in a detailing sentence, unread',
  ),
  'b3e677472453': (
    who: 'stair_detailing.dart',
    why: 'the L/360 sentence of cl. 4-3-1-2 item (ب), unread',
  ),
  '85eebdabfc31': (
    who: 'stair_detailing.dart',
    why: 'printed 4-63 and Eq [4-77] cited in one sentence, unread',
  ),
  '786099d2bfdd': (
    who: 'stair_detailing.dart',
    why: 'the Arabic wording of the same sentence, unread',
  ),
  '8dcfdf2e91c6': (
    who: 'stair_detailing.dart',
    why: '4-3-1-3-1-2 and Eq [4-73] to [4-76] cited together with cl. 4-3-1-2, '
        'unread',
  ),
  '17536faaca4b': (
    who: 'stair_detailing.dart',
    why: 'L/360 for the live load with Eq [4-77], unread',
  ),
  'e7e88477a317': (
    who: 'stair_detailing.dart',
    why: 'the same L/360 limit of cl. 4-3-1-2 stated for the live load alone, '
        'unread',
  ),
  '8445fdb5b10f': (
    who: 'stair_detailing.dart',
    why: 'Eq [4-77] defined as delta_s = delta_D+L - delta_D, unread',
  ),
  '0e4be5a76912': (
    who: 'stair_takeoff.dart',
    why: 'item 4-2-5-4 and table (4-9) are cited for the take-off number on '
        'printed 4-57 to 4-59, and no test reads the sentence that cites them',
  ),
};

/// The bare promises: no test asserts them and no owner is recorded.
const int kUnownedCeiling = 366;

