# Arabic batch: the row notes under the cap and the flat slab

Every sentence below is the note that prints under a check row on the pile cap
screen (`lib/screens/pile_cap_screen.dart`) and the flat slab screen. The
English is the key the engine hands to `tr`/`trf`; the Arabic is the same
sentence in the app's voice. Placeholders stay as they are: `{0}` and so on are
filled by the engine, and a sentence with a placeholder is isolated by `tr`
after the fill.

Ten of the notes on these two screens were already in the dictionary and are not
repeated here: the two `No {0} ({1})` sentences, `b_o {0} mm, {1} piles
deducted`, `b_o pi(phi + d)`, `Section at {0} mm`, the two `As {0}` rows,
`cl 7-3-3-1 floor`, `condition 1: three rows each way` and `condition 3: live
against dead`.

Register these in `lib/engine/input/text/l10n.dart`. Nothing else changes: the
engine already asks for them.

| # | key (English) | Arabic |
|---|---|---|
| 1 | `cl 4-2-4-1 with the factor of 2.` | البند ٤-٢-٤-١ بمعامل ٢. |
| 2 | `L_d against the length from the column face to the cap edge less the cover.` | L_d مقابل الطول من وش العمود لحرف الكاب ناقص الغطاء. |
| 3 | `The strut and node stress is not computed: this edition prints no strut or node stress limit, and 6-7-2-4 (item 3, printed p.6-73) permits the model without one. The tie is sized from statics only.` | إجهاد الشديلة والعقدة مش محسوب: الطبعة دي مش بتطبع حد إجهاد للشديلة ولا للعقدة، والبند ٦-٧-٢-٤ (البند الفرعي ٣، مطبوع ص.٦-٧٣) بيسمح بالموديل من غير حد. والشدادة متحسبة من الاتزان بس. |
| 4 | `3 φ against the centre spacing; the ratio printed is demand over capacity, so 1820 over 1800.` | ٣ φ مقابل المسافة بين المراكز؛ والنسبة المطبوعة طلب على سعة، يعني ١٨٢٠ على ١٨٠٠. |
| 5 | `table 6-3, p.6-18: Ln/{0} for f_y {1}, {2} {3}, on the clear span {4} mm` | جدول ٦-٣، ص.٦-١٨: Ln/‎{0}‎ لـf_y ‎{1}‎، {2} {3}، على البحر الصافي ‎{4}‎ مم |
| 6 | `6-2-5-2-b, p.6-18: the larger of a twentieth of the panel, a fifteenth of the storey height and 200 mm` | ٦-٢-٥-٢-ب، ص.٦-١٨: الأكبر من عُشر البحر، وسُدس ارتفاع الدور، و٢٠٠ مم |
| 7 | `6-2-5-6, p.6-24: three rows of panels at least in both directions` | ٦-٢-٥-٦، ص.٦-٢٤: تلات صفوف بلاطات على الأقل في الاتجاهين |
| 8 | `6-2-5-6, p.6-24: the longer side over the shorter, 1.3 at most` | ٦-٢-٥-٦، ص.٦-٢٤: الضلع الأطول على الأقصر، ١٫٣ كحد أقصى |
| 9 | `6-2-5-6, p.6-24: neighbouring panels within a tenth, and the group within a fifth` | ٦-٢-٥-٦، ص.٦-٢٤: البلاطات المتجاورة في حدود العُشر، والمجموعة في حدود الخُمس |
| 10 | `6-2-5-6, p.6-24: the bays that are not next to each other within a fifth of the larger, on top of the tenth between neighbours` | ٦-٢-٥-٦، ص.٦-٢٤: البحور اللي مش جنب بعض في حدود خُمس الأكبر، فوق العُشر بين المتجاورين |
| 11 | `6-2-5-6, p.6-24: an edge bay may be shorter than an interior one and may not be longer, so a longer edge bay is outside the method` | ٦-٢-٥-٦، ص.٦-٢٤: البحر الطرفي ممكن يبقى أقصر من الداخلي ومينفعش يبقى أطول، فبحر طرفي أطول بيخرج برة الطريقة |
| 12 | `6-2-5-6, p.6-24: the live load not over twice the dead load` | ٦-٢-٥-٦، ص.٦-٢٤: الحمل الحي مش أكتر من ضعف الميت |
| 13 | `6-2-5-5-6, p.6-31: an edge beam three slab thicknesses deep, or a slab reaching a quarter of the panel past the columns` | ٦-٢-٥-٥-٦، ص.٦-٣١: كمرة طرفية بعمق تلات سماكات بلاطة، أو بلاطة بتعدّي ربع البحر بعد الأعمدة |
| 14 | `eq 6-18, p.6-24: W L2/8 times [L1 - 2D/3] squared, on W = {0} kN/m2. D is the column's dimension along L1: the page defines L1, L2 and W and leaves D, so that is the app's reading of an undefined symbol, not a printed definition. It is a computed value, not a check: the check on it is the steel below` | معادلة ٦-١٨، ص.٦-٢٤: W L2/8 في [L1 - 2D/3] تربيع، على W = ‎{0}‎ كN/م². وD هو بعد العمود في اتجاه L1: الصفحة بتعرّف L1 وL2 وW وبتسيب D، فده قراية التطبيق لرمز غير معرّف، مش تعريف مطبوع. وهو رقم محسوب مش فحص: الفحص عليه هو الحديد اللي تحت |
| 15 | `table 6-5, p.6-24: {0} moments from the static moment, for a {1} with edge support type {2}. The type is read off the page's own definition on p.6-25: a is no edge beams, b is edge beams at least three slab thicknesses deep` | جدول ٦-٥، ص.٦-٢٤: {0} عزوم من العزم الساكن، لـ{1} بنوع سند طرفي {2}. والنوع مقروء من تعريف الصفحة نفسها على ص.٦-٢٥: أ يعني مفيش كمرات طرفية، وب يعني كمرات طرفية بعمق تلات سماكات على الأقل |
| 16 | `6-19, p.6-25 gives the moment at the middle of the span and not the length of the bar: no length is entered, so the drawing shows none rather than a number the app made up` | ٦-١٩، ص.٦-٢٥ بيدّي العزم عند منتصف البحر ومش طول السيخ: ومفيش طول مدخّل، فالرسمة بتبيّن من غير طول بدل رقم التطبيق يختلقه |
| 17 | `the tightest row: {0}, {1} in {2} ({3} kNm/m), φ{4} @ {5} mm gives {6} mm2/m against {7} asked for` | أضيق صف: {0}، {1} في {2} (‎{3}‎ كN.م/م)، φ‎{4}‎ @ ‎{5}‎ مم بيدّي ‎{6}‎ مم²/م مقابل ‎{7}‎ مطلوبة |
| 18 | `6-2-5-2-e, p.6-19: with no drop panel the column strip is half the smaller panel dimension and the middle strip is the rest` | ٦-٢-٥-٢-هـ، ص.٦-١٩: من غير بلاطة ساقطة، شريط العمود نص أصغر بعد في البحر والشريط الأوسط الباقي |
| 19 | `the column reaction against the punching capacity of the round perimeter pi (D + d) = {0} mm at d = {1} mm, through the punching engine the Punching screen uses` | رد فعل العمود مقابل سعة الثقب للمحيط الدائري pi (D + d) = ‎{0}‎ مم عند d = ‎{1}‎ مم، من محرك الثقب اللي شاشة الثقب بتستخدمه |
| 20 | `the column reaction against the punching capacity of the perimeter at d = {0} mm, through the punching engine the Punching screen uses` | رد فعل العمود مقابل سعة الثقب للمحيط عند d = ‎{0}‎ مم، من محرك الثقب اللي شاشة الثقب بتستخدمه |
| 21 | `condition 2: bays that are not adjacent` | الشرط ٢: بحور مش متجاورة |
| 22 | `condition 2: the edge bay is not longer` | الشرط ٢: البحر الطرفي مش أطول |
| 23 | `edge support: not a 6-2-5-6 condition (6-2-5-5-6, p.6-31, solid slabs)` | السند الطرفي: مش شرط من ٦-٢-٥-٦ (٦-٢-٥-٥-٦، ص.٦-٣١، بلاطات صلدة) |
