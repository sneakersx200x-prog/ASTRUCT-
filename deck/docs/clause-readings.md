# The clauses the app cites, as the scan prints them

One row per clause: the number the app uses, the printed page it was read on,
the number as the page prints it, the clause text, what the index says, and
where the row's evidence came from.

A row is the record of a reading. A number without one stays on the pending list
in `tool/citations.txt` and the app marks it: `lib/engine/results/pending_clauses.dart`
is generated from that register, and its header says so. The generator itself
(`tool/gen_pending_clauses.py`) and the checker that read this table
(`tool/citecheck.py`) live in the private app this deck came from, not here; this
table is still the record, and a row here that the register does not call
verified is a reading nobody registered.

| number | printed page | as printed | the text | index | evidence |
| --- | --- | --- | --- | --- | --- |
| 4-2-1-1-4 | ص.٤-٢ | — | the fourth item of 4-2-1-1: the design steel stresses must satisfy the cracking limit state, pointing at cl. 2-4-3. It says nothing about minimum steel | 4-2-1-1 runs items ١ to ١١ across pp.4-1 to 4-4; 4-2-1-2 does not start until p.4-4 | register, read at 600 dpi |
| 4-2-1-2 | ص.٤-٤ | ٢-١-٢-٤ | «القطاعات المعرضة لعزوم انحناء / Sections Subjected to Flexure». Lettered sub-clauses أ to ح, pp.4-4 to 4-10, with numbered items only under a letter | the heading is the page's, read with the clause under it | page read at 600 dpi |
| جدول ٢-٢٥ | ص.٢-٣٩ (PDF ٦٧) | ٢٥-٢ | «الحد الأدنى لسمك البلاطة وسمك الغطاء الخرساني بالمليمتر للبلاطات» — fire cover by period and aggregate: siliceous 20 / 25 / 30 / 40 / 50 mm at 1, 1.5, 2, 3, 4 h; carbonate or medium weight 20 / 20 / 25 / 30 / 40; prestressed siliceous 30 / 40 / 45 / 60 / 75; prestressed carbonate 25 / 35 / 40 / 55 / 65. Slab thickness not below 100 mm up to 2 h and 150 mm at 3 and 4 h | chapter 2, the fire section; table ٢-٢٦ (beams) sits under it on the same page | read on the page image, enlarged, 2026-12-27. The siliceous row is legible in the 2025 copy and agrees with `aggregate_engine.dart`; the carbonate list there omits the 1-hour 20 mm |
| 4-2-1-2-د | ص.٤-٨ (PDF ٨٨) | ٤-٢-١-٢-٤-د | «القطاعات المستطيلة المعرضة لعزوم انحناء ذات تسليح في الشد وفي الضغط»: Eq [4-6] Mu = Rmax (f_cu/γ_c) b d² + (f_y/γ_s) A's (d − d') ≥ Mu(applied), Eq [4-7] As (f_y/γ_s) = 0.67 a_max b f_cu/γ_c + A's f_y/γ_s, with a_max the depth at the limit of 4-2-1-2-4-ج. The five conditions are printed on p.4-9 (PDF ٨٩): (١) ε_s' E_s ≥ f_y/γ_s, waived under d'/d 0.20 (mild 240), 0.15 (350), 0.10 (400, 420), and strain compatibility otherwise; (٢) bars not further apart than 15 diameters of the compressed bar; (٣) forming and deflection conditions; (٤) «يفضل» A's not above 4 % of As; (٥) «في جميع الأحوال» compression steel of at least 10 % of the tension steel in beams, against long-term deflection | the family 4-2-1-2 runs أ to ح over pp.4-4 to 4-10; the p.4-5 row above records ب and ج, whose Eq [4-4] gives a_max | read on the page images of PDF ٨٨ and ٨٩, 2026-12-27 |
| 4-2-2-3 | ص.٤-٢٥ | — | «يتم مقاومة القص الثاقب في البلاطات والقواعد وفقا لما يلي: أ. بواسطة الخرسانة فقط وبدون مشاركة من صلب التسليح…» | punching, not 4-2-4-2-3 which the code once carried | readings file |
| 4-2-5-1 | ص.٤-٥٠ | — | «طول التماسك» — the bond-length clause. Item و is the definition of the bundle's equivalent diameter φe that cl. 7-3-3-1 points at | the chapter 4 contents list prints it at p.4-50 and there is no 4-2-0 row in that index at all | index row + a 1600 dpi read of the 7-3-3-1 reference, which prints ٤ · ٢ · ٥ · ١ · و |
| 4-3-1-3 | ص.٤-٦٠ | — | «يجب أن تكون العناصر الإنشائية ذات خصائص جساءة كافية لمنع الترخيم والتشكلات التي تؤثر بالسلب على مظهر وكفاءة المنشأ…» | the span/depth family; -1 is «الكمرات والبلاطات ذات الاتجاه الواحد والكوابيل» | readings file |
| 4-3-1-3-1-2 | ص.٤-٦٢ | — | «α = ξ / (1 + 50 ρ′)» — the creep factor, Eq [4-73] printed with it | [4-73] belongs to this clause and not to 4-3-1-3-2, whose equation is [4-82] on p.4-66 | readings file |
| 4-3-1-3-2 | ص.٤-٦٦ | ٢-٣-١-٣-٤ | «يمكن الاستغناء عن حساب الترخيم للبلاطات ذات الاتجاهين… البحور أقل من ٦ متر… الحمل الحي بها لا يزيد عن ٥ كن/م²» | Eq [4-82] is printed with it | readings file |
| جدول ١-٣ | ص.١٧-٢٠ (PDF ٣٧-٤٠) | — | «الأوزان النوعية للمواد المختلفة». **الخرسانة (ص.١٧):** خرسانة مسلحة بركام سليسى ٢٥ ك.ن/م³ (٢٥٠٠)، خرسانة مسلحة بركام دولوميت ٢٥، خرسانة عادية سليسى ٢٢، عادية دولوميت ٢٢، خفيفة ١٠-٢٠، مهواة ٦-٩، ثقيلة ٢٥ فأكثر، ببازلت ٢٣-٢٥، عالية المقاومة ١٦-١٩، ممددة ٧-١٧، عازلة ٣-٦. **المونة (ص.٢٠):** مونة الأسمنت ٢١ ك.ن/م³ (٢١٠٠)، مونة الجير ١٨، مونة الأسمنت والجير ١٩، مونة الجبس ١٤-١٨، مونة البيتومين بالرمل ١٧. **الطوب (ص.١٩):** طوب طفلي مثقب ١٢-١٥ (تبعاً لنسبة الفراغات)، طوب أسمنتي مصمت ٢٠، طوب أسمنتي مفرغ ١٤-١٨، طوب جيري رملي مصمت ١٨٫٥، مفرغ ١٤، خفيف الوزن ٧-٨ | الجدول ممتد على ص.١٧ إلى ٢٦: بناء ثم معادن ثم وقود ثم سوائل ثم غذاء. ص.٢١-٢٢ ألواح ومواد بناء أخرى، ٢٣-٢٦ معادن ووقود وأغذية | قراءة على صورة الصفحة 2026-12-27، الـPDF سكان بلا طبقة نص. **تنبيه: `material_tables` بيقول الطوب الطيني ١٨، والجدول بيقول الطفلي المثقب ١٢-١٥ — الرقم في الكود أعلى من المدى كله** |
| 2-1-2-6 | ص.٦-٤ (PDF ١٩٥) | ٦-٢-١-٢ | «البلاطات المصمتة ذات الاتجاه الواحد». **تعريف ٢:** «البلاطات المصمتة المستطيلة المرتكزة على حوافها الأربع إذا كانت نسبة المستطيلية لها a طبقاً للمعادلة (١-٦) **تزيد على ٢**، تسري عليها قواعد البلاطات المصمتة ذات الاتجاه الواحد». **٢-١-٢-٦-١-٢ السمك الأدنى:** «يشترط ألا يقل سمك البلاطات بأية حال عن الآتي: للبلاطات بسيطة الارتكاز t_min = L/30، للبلاطات المستمرة من ناحية واحدة L/35، للبلاطات المستمرة من ناحيتين L/40، حيث L البحر الفعال للبلاطة ذات الاتجاه الواحد». و**البند ٣:** ٨٠ مم للمصبوبة في موضعها والمعرضة لأحمال إستاتيكية، ١٢٠ مم للمعرضة لأحمال ديناميكية أو متحركة. **والبند ٤:** «يمكن تقليل السمك عما سبق ذكره للبلاطات سابقة الصب» | الاتجاه الواحد = ٣٠/٣٥/٤٠، والحدان ٨٠/١٢٠ — وهو ما في `kOneWaySpanDepthDivisor` و`kMinThicknessStaticMm/DynamicMm` بالحرف. البند ٤ (سابقة الصب) لا يعالجه التطبيق | قراءة على صورة الصفحة 2026-12-27 (ECP 203/2025) |
| 2-1-2-6-3 | ص.٦-٧ (PDF ١٩٨) | ٦-٢-١-٢-٣ | «البلاطات المصمتة ذات الاتجاهين». **٢-١-٢-٦-٣-١ عام، البند ١:** «تعتبر البلاطات المصمتة المستطيلة المرتكزة على حوافها الأربع **ذات اتجاهين** إذا كانت نسبة المستطيلية a طبقاً للمعادلة (٦-١) **تقل عن أو تساوي ٢**». **٢-١-٢-٦-٣-١-٢ السمك الأدنى:** t_min = a/35 للبلاطات بسيطة الارتكاز [Eq. 6-6a]، وa البحر الفعال القصير. **البند ٣:** «تقتصر صلاحية طرق التصميم التالية على المباني العادية، أما بلاطات المنشآت الأخرى كالكباري أو خزانات السوائل… فتخصص طبقاً للاشتراطات الخاصة بها» | **حد ٢٫٠٠ محسوم: اتجاه واحد لما a > ٢، واتجاهين لما a ≤ ٢ — فبلاطة عند ٢٫٠٠ بالظبط اتجاهين.** كان في الكود `<` في `layout_engine:496` و`slab_engine:271` و`<=` في `slab_two_way:576` و`layout_engine:1714`؛ اتوحّدوا على `<=` (2026-12-27). **الرقم — مقروء بالترتيب:** العنوان على الورقة، من الشمال لليمين كما يُرى، «٣-١-٢-٦» وتحته «١-٣-١-٢-٦ عام». آخر رقم منطقيًا هو أقصى اليسار في سطر عربي، فالترتيب المنطقي **6-2-1-3** و«عام» = **6-2-1-3-1**، فالسمك الأدنى = **6-2-1-3-2** — وهو رقم الكود نفسه. **الاستشهاد في الكود صح ومش محتاج تصحيح** (تصحيح سابق في نفس اليوم كان مبنيًا على قراءة معكوسة) | قراءة على صورة الصفحة 2026-12-27 (ECP 203/2025)، ص.٦-٨ (PDF ١٩٩) تكمل a/40 وa/45 |
| فجوة ١ | ص.٦-٤ (البند ٤) | — | «يمكن تقليل السمك عما سبق ذكره **للبلاطات سابقة الصب**» | التطبيق بيطبّق الحد الأدنى (٣٠/٣٥/٤٠ و٨٠/١٢٠) على البلاطات سابقة الصب زي المصبوبة في موضعها. **غير مطبَّق عن قصد** — تقليل السماكة لسابقة الصب قرار منتج (محتاج نوع بلاطة وحقل «سابقة الصب») | قراءة على صورة الصفحة 2026-12-27 |
| فجوة ٢ | ص.٦-٧ (٢-١-٢-٦-٣-١ البند ٣) | — | «تقتصر صلاحية طرق التصميم التالية على **المباني العادية**، أما بلاطات المنشآت الأخرى كالكباري أو خزانات السوائل… فتخصص طبقاً للاشتراطات الخاصة بها» | التطبيق مش بيسأل عن نوع المنشأ، فبيدّي بلاطة خزان نفس معاملة بلاطة مبنى. **غير مطبَّق** — محتاج حقل نوع منشأ | قراءة على صورة الصفحة 2026-12-27 |
| 6-2-1-2-3 | ص.٦-٦ (PDF ١٩٧) | ٣-٢-١-٢-٦ | «**التسليح**» — عنوان قسم تسليح البلاطة المصمتة **ذات الاتجاه الواحد**، وتحته **البند ١:** «يجب ألا تقل نسبة التسليح في الاتجاه الرئيسي عن 0.6/f_y من مساحة القطاع الخرساني الفعلي (A_c) ولا يقل عن التالي: ٠٫٢٥ ٪ في حالة إستخدام الصلب الطري العادي، ٠٫١٥ ٪ في حالة الصلب ذو النتوءات عالي المقاومة إذا كانت f_cu ≤ 30 N/mm²، ٠٫١٨ ٪ إذا كانت f_cu ≥ 40 N/mm²». وبنوده ٢ إلى ٩ على ص.٦-٧ | القايمة ٢→٩ على ص.٦-٧ هي تسليح الاتجاه الواحد: بند ٧ فيها تسليح التوزيع (٠٫٠٠٢ b h، مسافة ≤ ٢٥٠ مم، «في الاتجاه الطويل»)، وبند ٩ آخرها | قراءة على صورة الصفحة 2026-12-27 (ECP 203/2025)، العنوان مكبَّر ٢٫٤× |
| 6-2-1-2-3 (بند ٩) | ص.٦-٧ (PDF ١٩٨) | ٩ | «يجب وضع شبكة علوية في البلاطات ذات سمك أكبر من ١٦٠ مم لا تقل عن ٢٠٪ من التسليح الرئيسي **في كل اتجاه** وبحد أدنى **٥ أسياخ ٨ مم/م**» | الشبكة العلوية = `slabTopMeshRequirement`: سماكة > ١٦٠، ٢٠ ٪ من التسليح الرئيسي، وأرضية ٥ φ٨/م = ٥ × π × ٨²/٤ = **٢٥١٫٣٢٧ مم²/م** (الكود يكتب ٢٥١٫٣٣ تقريبًا، والتست بيقارن بالثابت لا بالتقريب). النداء كان في `slab_two_way` بس؛ **بقى في `designOneWayPanel` كمان** (2026-12-27) | قراءة على صورة الصفحة 2026-12-27، البند مكبَّر ١٫٧× |
| 6-2-1-3-4 | ص.٦-٩ (PDF ٢٠٠) | ٤-٣-١-٢-٦ | «**تسليح البلاطات ذات الاتجاهين**». **أ:** «لا تزيد أكبر مسافة بين أسياخ التسليح الرئيسي في مناطق العزوم على ٢٠٠ مم، ويجب ألا تقل مساحة مقطع التسليح في الاتجاه الثانوي عن ربع مساحة مقطع التسليح الرئيسي، وألا يقل العدد في مناطق العزوم عن خمسة أسياخ في المتر. **وبالنسبة للاشتراطات الأخرى للتسليح يرجع للبند (6-2-1-2-3)**». **ب:** تخفيض التسليح الموجب المجاور للأحرف المستمرة بمقدار الربع، والعرض لا يزيد على ربع أقصر بعد، مع مراعاة (أ) | **مفيش بند في 6-2-1-3-4 مكافئ لبند ٩** (فوق ١٦٠ مم) — القسم كله أ و ب. لكن **أ بيُحيل صريح إلى 6-2-1-2-3** لكل اشتراطات التسليح الأخرى، فبند ٩ يوصل للبلاطة ذات الاتجاهين بالإحالة دي. **عشان كده النداء في `slab_two_way` يفضل مكانه** — مش لأنه كان موجود، لأنه مُحال إليه | قراءة على صورة الصفحة 2026-12-27، البندان مكبَّران ١٫٧× |
| فجوة ٣ | ص.٦-٧ (6-2-1-2-3 البند ٣) | — | «في البلاطات المستمرة التي تتساوى أو تتقارب فيها البحور بفارق لا يزيد على ٢٠٪ من البحر الأكبر، وتحت ظروف التحميل العادية يمكن أن يكبح نصف التسليح الرئيسي عند خمس البحر الخالص من وجه الركائز التي تستمر فوقها البلاطة ويمتد في البحر المجاور إلى مسافة تساوي ربع أكبر البحرين» | **تخفيض، مش منفّذ:** المحرك بيسلّح البلاطة كاملة على طول البحر. مش تطبيقه = حديد زيادة وأمان زيادة واقتصاد أقل، مش عيب بيسقط مبنى. مؤجّل لحد ما البوابة تبقى خضرا والنتايج تطلع من المحرك | قراءة على صورة الصفحة 2026-12-27، مكبَّر ١٫٦× |
| فجوة ٤ | ص.٦-٩ (6-2-1-3-4 ب) | — | «يمكن تخفيض التسليح الموجب الذي يجاور الأحرف المستمرة للبلاطة وبوازيها، عندما تكون البلاطة مستمرة في اتجاه عمودي على هذه الأحرف، ويمكن التخفيض بمقدار الربع، وفي عرض البلاطة لا يزيد على ربع أقصر بعد في الباكية مع مراعاة ما ورد بالفقر ة (أ) عليه» | **تخفيض، مش منفّذ:** نفس تصنيف فجوة ٣ — فرق فلوس مش فرق أمان | قراءة على صورة الصفحة 2026-12-27، مكبَّر ١٫٧× |
| فجوة ٥ | ص.٦-٩ (6-2-1-3-5 + جدول ٦-١٢) | — | «توزيع الأحمال في البلاطات المرتكزة على حوائط مباني»: الأحمال المنتظمة توزّع طبقًا لجدول (٦-١٢-أ) في حالة الأحمال الحية ≤ ٥ ك.ن/م²، وفي حالة الأحمال الحية الأكبر من ٥ ك.ن/م² تستخدم قيم المعاملات في جدول (٦-١٢-ب). وجدول (٦-١٢-أ) بيدي α وβ لقيم r من ١٫٠ إلى ٢٫٠ للبلاطات المصمتة المرتكزة على حوائط مباني **وللبلاطات ذات الأعصاب التي تكون فيها شفة الضغط كاملة** | **ميزة ناقصة، مش طريقة غلط مطبقة:** المحرك ماعندهوش مسار لبلاطة مرتكزة على حوائط أصلًا — كل حافة في البلاطة عند المحرك هي خط شبكة (كمرة)، والفرق الوحيد بين الحواف إن فيه بلاطة مجاورة (مستمرة) أو حد المخطط (بسيط الارتكاز)، والحمل بيتوزّع على **الكمرات** في `slab_load_distribution.dart`. فمفيش بلاطة بتتوزّع على حائط بمعاملات انحناء. **اللي محتاج انتباه:** `StructuralSystem.bearingWalls*` موجود في مدخلات الزلازل ومحدش بيقراه غير معامل R، فمشروع «حوائط حاملة» بيتصمّم بلاطة على كمرات من غير أي تحذير — مش معاملات غلط على حائط، لكن مسار مش موجود | قراءة على صورة الصفحة 2026-12-27 + جرد الكود 2026-12-27 (`slab_load_distribution.dart`، `two_way_from_model.dart`، `layout_engine.dart`، `seismic_inputs.dart`) |
| 6-2-1-1-1 | ص.٦-٣ | — | the slab's effective span: the greater of the clear span plus the slab thickness and 1.05 times the clear span, and never more than the centre-to-centre distance | 6-2-1-1 heads the effective-span family | register, read at 600 dpi |
| 6-2-1-4 | ص.٦-١٠ (PDF ٢٠١) | ٤-١-٢-٦ | «تصميم البلاطات بطريقة خطوط الكسر» — the yield-line method: the slab is designed from its behaviour at collapse, the deflection and cracking limits of 4-3-1-1 and the cracking limit state must still be met, the negative-to-positive moment ratio M′_u/M_u in one direction between 0.75 and 1.5 (Eq [6-10]), and the neutral-axis depth ratio c/d not above 0.25 | the same page carries 6-2-1-5 «الأحمال المركزة على البلاطات»; this clause is the slab bays between crossing beams, not the crossing beams of 6-2-4 | register, read at 300 dpi with the footer «صفحة رقم: ١٠-٦» on the same page |
| 6-2-4 | ص.٦-١٦ (PDF ٢٠٧) | ٤-٢-٦ | «البلاطات ذات الكمرات المتقاطعة» (Panelled Beams), items أ to و: (أ) where the two-way panels are large enough that a solid, hollow-block or ribbed slab is impractical, a system of equal-depth crossing beams in a grid carrying small panels; (ب) rectangular, skew (diagonal), triangular or four-way grids; (ج) beams parallel to the bay edges are suitable while the overall aspect ratio is 1.00 to 1.50, and above 1.50 a skew grid is more suitable; (د) the bays between crossing beams are analysed and designed to 6-2-1-2 or 6-2-2; (هـ) the interior forces of the crossing beams by theory of elasticity, equilibrium and compatibility satisfied, a simplified method allowed only if its solution matches the actual behaviour; (و) comply with 6-3-1 for the beams. No coefficients, no grid depth, no distribution factor, no continuity rule | the page also carries the tail of 6-2-3 (items ٣ and ٤) above the 6-2-4 heading and 6-2-5-1 «عام» below it; the print reverses the groups, so د shows «٢-١-٢-٦» and «٢-٢-٦» for 6-2-1-2 and 6-2-2 (the third group reads as ٣ at 900 dpi and as ٢ at 1200 dpi; 1200 governs) | register, read at 300, 900 and 1200 dpi with the footer «صفحة رقم: ٦-١٦» on the same page |
| 6-3-1-6 | ص.٦-٣٧ | ٦-١-٣-٦ | «القطاعات الحرجة للعزوم وقوى القص» — (١) the support face for negative moment and the zero-shear section for positive; (٢) the shear critical section at the support face; (٣) half the effective depth from the face where the reaction presses | the page prints its groups reversed; the number is 6-3-1-6 in the 6-3-1 family | register, read at 250 dpi |
| 6-3-1-7 | ص.٦-٣٨ | ٧-١-٣-٦ | «يجب ألا يتعدى الطول غير المركزى فى الاتجاه العرضى… أ. للكمرات بسيطة الارتكاز أو المستمرة 40b أو 200b²/d أيهما أقل. ب. للكمرات الكابولية… 20b أو 80b²/d أيهما أقل» | «حد النحافة» — the lateral slenderness limit, not the span/depth ratio. The heading is printed on p.6-38: p.6-37 carries 6-3-1-6 to its item ٣ and stops | register, read at 900 dpi with the footer «صفحة رقم: ٣٨-٦» on the same page |
| 6-3-1-8 | ص.٦-٣٨ و٦-٣٩ | — | «عند تحديد المقاومة القصوى للكمرات على شكل حرف T أو L يقدر العرض الفعال في البلاطة بأصغر قيمة مما يلي:» — Eq [6-27a] p.6-38: (16 t_s + b) and (L₂/5 + b); Eq [6-27b] p.6-39: (6 t_s + b) and (L₂/10 + b), the T limit first and the L limit second on each line. Then, on p.6-39: L₂ = 0.70 of the effective span continuous both ends, 0.80 one end; «ولا يزيد العرض الفعال لشفة القطاع على عرض الجذع b مضافاً إليه نصف المسافة بين الكمرتين المجاورتين من الجانبين» (b + s/2); and «وفي حالة مشاركة الأسقف الخرسانية المتصلة بالكمرات في مقاومة قوى القص … يجب ألا يقل سمك البلاطة عن ٨٠ مم» | one clause for both shapes, not a clause each: the L limits are Eq [6-27b] of the same clause and not 6-3-1-9, which is «شروط عامة» and prints no width. The 80 mm is conditional on the slab sharing the beam shear, not an absolute floor | register, read at 900 and 1200 dpi with the footers «صفحة رقم: ٣٨-٦» and «٣٩-٦» on the same pages |
| 6-3-1-9 | ص.٦-٣٩ | ٩-١-٣-٦ | «شروط عامة», six items. Item ٢: «يجب ألا يقل التسليح العلوى فى الشفة… عن ٠.٣٠ % من مساحة قطاع البلاطة… ولا تزيد المسافة بين أسياخ هذا التسليح على ٢٠٠ مم» | item ٢ is the one that carries a number | readings file |
| 6-5-1 | ص.٦-٥٨ | ١-٥-٦ | «تُعرف الحوائط على أنها أعضاء لوحية… البعد الأطول لقطاعها أكبر من خمسة أمثال البعد الأصغر، ولا يقل سمك الحائط عن ١٢٠ مم» | the definition clause the wall engines take the 120 mm from | readings file |
| 6-5-3 | ص.٦-٦٣ | ٣-٥-٦ | «…تُعتبر فى التصميم حوائط غير مسلحة، ويجب ألا تقل نسب التسليح بها عما هو وارد فى البند (٦-٥-٣-٧) كما يجب ألا يقل سمكها عن…» | the unreinforced-wall clause, and it points at 6-5-3-7 for the ratios | readings file |
| 6-7-1-3 | ص.٦-٦٩ | ٣-١-٧-٦ | item ٣ of 6-7-1: shrinkage and temperature steel 0.10 % of the concrete section and not less than 20 % of the main steel where the bars are perpendicular to the tension steel | 6-7-1 «اعتبارات عامة» carries items ١ to ٥ | register, read at 600 dpi |
| 6-8-2-1 | ص.٦-٨١ | ١-٢-٨-٦ | «يشترط في الإطارات المقاومة للزلازل أن تحقق عناصرها ما يلي: أ. ألا تزيد المسافة بين محور الكمرة ومنتصف قطاع العمود… على ربع بعد…» | the frame-geometry conditions, above the beam and column clauses | readings file |
| 6-8-2-2-2 | ص.٦-٨٣ و٦-٨٤ | ٢-٢-٢-٨-٦ | the beam clause of the limited-ductility grade, and it spans two pages. On ٦-٨٣: (أ) the section at the support face resists a positive moment not less than a third of the largest negative moments from the analysis, and (ب) the section capacity at any section, for either sign, not less than a fifth of the largest moment at either support face. On ٦-٨٤: (ج) design shear from the probable moments of both signs (figure 6-39), (د) first link 50 mm from the face and critical-region spacing the least of h/4, 8 d_b, 24 d_s and 200 mm, (هـ) elsewhere min(h/2, 200) | the heading and (أ)/(ب) are printed on ٦-٨٣; the 200 mm of (د) is what separates this grade from the 150 of 6-8-2-3-1 | read at 900 dpi, footer on the same page (PDF 274 = ٦-٨٣, PDF 275 = ٦-٨٤) |
| 6-8-2-2-3 | ص.٦-٨٤ | ٣-٢-٢-٨-٦ | the columns of limited-ductility frames: confinement spacing the least of 8 d_b at f_y 420 and 6 d_b at 500, 24 d_s, and half the smaller column dimension | the same page numbers the adequate grade's version | register, read at 600 dpi |
| 6-8-2-3 | ص.٦-٨٦ | ٣-٢-٨-٦ | «…ولا يسمح باستخدام البلاطات المسطحة كعنصر من عناصر الإطارات ذات المطاولية الكافية» | the page's heading, above 6-8-2-3-1 and -2 | readings file |
| 6-8-2-3-1 | ص.٦-٨٦ | ١-٣-٢-٨-٦ | the beam clause of the adequate grade: the first link within 50 mm of the support face, the spacing the least of h/4, 8 d_b at 420, 6 d_b at 500, 24 d_s and 150 mm; the rest of the span min(h/2, 200) | item (د) computes the shear from the probable moments | register, read at 250 dpi |
| 6-8-2-3-2 | ص.٦-٨٧ | ٢-٣-٢-٨-٦ | «أ. لا يقل أصغر بعد لقطاع العمود عن ٣٠٠ مم ويفضل ألا تقل نسبة البعد الأصغر إلى البعد الأكبر… عن ٠.٤» — and the strong-column weak-beam order, sum M_c ≥ 1.2 sum M_g, is Eq [6-62] under item (ج) | this is the columns clause of the adequate grade, not the joints clause 6-8-2-4 of the limited one | readings file |
| 6-9-5 | ص.٦-٩٧ | ٥-٩-٦ | «تصميم الوصلات ومناطق الارتكاز» — three sub-clauses: force transfer, capacity by analysis or test, and different materials | no lambda of 1.25 is recorded on this page | register, read on the page |
| 7-3-3-1 | ص.٧-٦ (PDF 311) | ١-٣-٣-٧ | «الحد الأدنى للمسافات بين الأسياخ» … «حيث: a = القطر المكافئ للحزمة φe … أو مرة ونصف المقاس الاعتباري الأكبر للركام أو (المقاس الاعتباري الأكبر للركام + ١٥ مم) أيها أكبر. b = القطر الأكبر للأسياخ المفردة max φ أو القطر المكافئ للحزمة φe أو مرة ونصف المقاس الاعتباري الأكبر للركام أيها أكبر. c = الغطاء الخرساني…» | 7-3-3 «الحد الأدنى والأقصى»; its sibling 7-3-3-2 «الحد الأقصى» prints ٢-٣-٣-٧ on ص.٧-٧ (PDF 312) | page read at 600 dpi |

## Still to settle

**4-3-1-3's page — settled 2026-12-27: printed p.4-60, which is PDF 140.** The
readings file was right and the register was wrong. The page's own footer prints
«صفحة رقم: ٤-٦٠», the section heading above the clause is «٣-٤ حالات حدود
التشغيل», and item أ of 4-3-1-3 is on it: «يجب أن تكون العناصر الإنشائية ذات
خصائص جساءة كافية لمنع الترخيم والتشكلات التي تؤثر بالسلب على مظهر وكفاءة
المنشأ». The register's p.4-64 is the page that 4-3-1-3-4-1-4 ج reaches, not the
clause's own page, and a sub-clause's page is not the family's.

**Eq [4-70], read on the same page (p.4-60 = PDF 140).** I_e = (M_cr/M_a)³ I_g +
[1 − (M_cr/M_a)³] I_cr, printed at the foot of 4-3-1-3-4-1-1 «حساب الترخيم
اللحظي». The clause sends the reader to Eq [2-1] of 2-3-3-1 for E_c, to [4-70]
for I_e, to 4-3-1-3-4-1-2 for the time-dependent part, and to 4-3-1-3-4-1-1-ب
for the load case. `lib/engine/design/slab/slab_deflection.dart` implements it
as `effectiveInertiaMm4` and the beam and stair engines call the same function,
so I_e has one implementation and three callers.

**The clause that defines φe — settled 2026-12-24: 4-2-5-1 item و.** A 1600 dpi
read of the reference prints five groups, ٤ · ٢ · ٥ · ١ · و, and the chapter 4
contents list has no 4-2-0 row anywhere, so a zero in that number has nothing to
come from. `lib/aggregate_engine.dart` now cites it on the definition.

**Where the letter sits.** A clause heading prints the letter first, as
«١-٣-٣-٧» does on p.7-6; an in-text reference prints it last, as «(٤-٢-٥-١-و)»
does on the same page. Both are one rule - the letter is a level - and the
position on the line is the page's typography, not the number. Reading a
position as a digit is how 7-3-3-1 became 7-3-2-3-1.

**4-2-5-1 and 4-2-5-3.** Both are cited in code with a page - `footing_engine.dart`
says «40 phi, cl. 4-2-5-1-ج p 4-51» and `bar_schedules.dart` says «4-2-5-3 item أ,
printed 4-54» - and both sit in the register's workbook group, which says the
number came from a cell and not from a page. A page in a code comment is a claim
by that file; it becomes a row here when the page is opened.

## Chapter 4, operating limits: deflection (read 2026-12-26)

The pages below were opened because 6-2-1-3-2 (printed 6-7) sends the reader to
«الاشتراطات الواردة في البند (٣-٤)» and to «المعادلة ٤-٨٢» for the thickness that
may skip a deflection calculation. Scans read at 220 dpi, cropped, Arabic text
legible on every one.

| البند | الصفحة | العنوان المطبوع | النص | ملاحظات |
| --- | --- | --- | --- | --- |
| 3-4-1-2 | ص.٤-٦٢ (PDF 142) | ٢-١-٣-٤ «زيادة مقدار الترخيم مع الزمن» | «α = ξ / (1 + 50 μ′)» — Eq[4-73]; μ′ نسبة تسليح الضغط عند منتصف البحر للكمرات وعند الركيزة للكوابيل والبلاطات المستمرة؛ ξ من شكل ٤-٣١: ٢٫٠٠ بعد خمس سنوات أو أكثر، ١٫٤٠ بعد ١٢ شهر، ١٫٢٠ بعد ٦ شهور، ١٫٠٠ بعد ٣ شهور | «قد يترتب على استخدام صلب التسليح ذو إجهادات أعلى من ٤٢٠ ن/مم٢ زيادة في قيمة الترخيم مع الزمن» |
| 3-4-1-4 أ | ص.٤-٦٣ (PDF 143) | ٤-١-٣-٤ «الحدود المسموح بها للترخيم للكمرات والبلاطات» | الترخيم الكلي (كل الأحمال شاملة الحرارة والانكماش والزحف، مقاساً من منسوب الارتكاز): الكمرات والبلاطات ذات الاتجاه الواحد والاتجاهين **L/250** Eq[4-74]؛ الكوابيل **L/450** Eq[4-75] | لا يوجد في البند حد ٣٥٠ |
| 3-4-1-4 ب | ص.٤-٦٣ | — | الترخيم اللحظي الناتج عن الأحمال الحية لعناصر غير إنشائية لا تتأثر بالترخيم: **L/360** Eq[4-76] | و Eq[4-77]: Δi = ΔD+L − ΔD |
| 3-4-1-4 ج | ص.٤-٦٣ ← ٤-٦٤ (PDF 144) | — | الجزء الإضافي بعد تنفيذ التشطيبات للكمرات والبلاطات المحملة بعناصر **تتأثر** بالترخيم (مثل الواجهات الزجاجية): **L/480** Eq[4-78]؛ ولعناصر **لا تتأثر**: **L/240** Eq[4-79] | Eq[4-80] للجزء الإضافي: Δinc = [ΔD + ΔLs](α1 − α2) + [ΔL − ΔLs] |
| جدول ٤-١٠ | ص.٤-٦٥ (PDF 145) | «نسبة البحر الخالص إلى العمق الكلي (t/h) لما لم يتم حساب الترخيم» | بلاطات مصمتة: بسيطة ٢٥، مستمرة من ناحية ٢٨، من جانبين ٣١، كابولي ١٠؛ بلاطات أعصاب وكمرات مدفونة ٢٠/٢٣/٢٤/٨؛ كمرات جائسة ١٢/١٤/١٦/٥ | تسري لصلب خضوع ٤٢٠ ن/مم²؛ لغيره تُقسم القيم على (٠٫٤٠ + f_y/700) Eq[4-81]؛ لا تسري إذا زاد البحر عن ٦ م أو الكابولي عن ٢ م |

**Consequence for the stair.** The deemed-to-satisfy route for a flight is
table 4-10 read on the effective depth (25 for a simply supported solid slab,
28 one side continuous, 31 both), not the thickness minimum of 6-2-1-2-2, which
is a structural minimum and not a deflection exemption. The two give different
answers: a 3.15 m flight at t = 150 has d ≈ 125 and a ratio of 25.2, over the
table's 25, while it is well above span/30 = 105. Where the table's ratio is
exceeded the calculation of 3-4-1 is required, with L/250 [4-74] as the limit.

## The Ec clause number, settled by a zoom (2026-12-26)

Three readings of one heading stood in this repository: 2-3-3-1 (the register,
11 December), 2-3-2-3 (read by the coordinator off PDF 51), and 2-3-2-3-1 (what
this session first wrote into `lib/concrete_modulus.dart`). The page prints its
numbers in the page's own direction, which is right to left, so the parts appear
in the reverse of the order they are spoken.

A 600 dpi crop of the two heading lines on printed 2-23 (PDF 51) prints, left to
right, the glyphs **١ ٣ ٣ ٢** on the section line above «خواص التشكل والتغير
البعدي للخرسانة», and **١ ٣ ٣ ٢** on the line beside «معايير المرونة». Read in
the page's direction that is **2-3-3** and **2-3-3-1**, which is the register's
number. The equation under «معايير المرونة» is `E_c = 4400 √f_cu`, Eq [2-1],
E_c in N/mm².

Cited from now on as `Eq [2-1], p.2-23 (PDF 51), «معايير المرونة» 2-3-3-1` - the
page and the words first, the clause number beside them.

## The waiver the minimum-thickness clause itself states (read 2026-12-26)

Printed 6-4 (PDF 195), item 1 of the minimum-thickness subsection of 6-2-1-2,
reads in full:

> «١. يحدد السمك الأدنى للبلاطات بحيث لا يتجاوز حد الترخيم طبقاً للاشتراطات
> الواردة في البند (٣-٤)، كما يجوز الاستغناء عن حساب الترخيم إذا كان سمك البلاطة
> في المباني العادية لا يقل عن القيم المعطاة في الجدول (٤-١٠).»

So the clause that sets L/30, L/35, L/40 points at **table 4-10** for the waiver,
and table 4-10's own caption is «نسبة البحر الخالص إلى العمق الكلي (t/h) لما لم
يتم حساب الترخيم» - the ratio is clear span over the **total depth**, which is the
thickness, not the effective depth. The two rules differ on a real flight: at the
detailing screen's default space a 90 mm waist is above the 83 mm span/30 minimum
and 27.8 against the table's 25.7, so the thickness rule exempts it and the table
that the same clause names does not.

The subsection is numbered 6-2-1-2-1 in the chapter 6 contents (minimum thickness,
p.6-4); 6-2-1-2-2 is «عزوم الانحناء» and 6-2-1-2-3 is «التسليح» (p.6-6).

## Shrinkage and temperature steel: which clause, and for what (read 2026-12-26)

Three places print a shrinkage ratio, and only one of them is about a suspended
slab:

| البند | الصفحة | ما هو | النص |
| --- | --- | --- | --- |
| 6-2-1-2-3 item 1 | ص.٦-٦ (PDF 197) | الحد الأدنى لتسليح البلاطة في الاتجاه الرئيسي | «يجب ألا تقل نسبة التسليح في الاتجاه الرئيسي عن 0.6/f_y من مساحة القطاع الخرساني الفعلي (A_c) ولا يقل عن: ٠٫٢٥٪ في حالة الصلب الطري العادي، ٠٫١٥٪ (f_cu ≤ 30) و٠٫١٨٪ (f_cu ≥ 40) للصلب ذو النتوءات عالي المقاومة، وتؤخذ النسبة من العلاقة الخطية بين ٣٠ و٤٠» |
| 6-2-1-2-3 item 7 | ص.٦-٧ (PDF 198) | تسليح التوزيع (الانكماش والحرارة في الاتجاه التاني) | «يجب ألا تقل مساحة مقطع أسياخ التوزيع العمودية على التسليح الرئيسي عن خُمس مساحة مقطع التسليح الرئيسي، وأقل عدد لأسياخ التوزيع يمكن استعمالها هو أربعة أسياخ في المتر» |
| 6-7-1 item 3 | ص.٦-٦٩ وما بعدها (باب الأساسات) | القواعد واللبشة | تسليح الانكماش والحرارة ٠٫١٠٪ من مساحة القطاع، وألا يقل عن ٢٠٪ من التسليح الرئيسي في نفس المستوى |
| 6-7-4-3 | ص.٦-٧٥ (PDF 266) | **البلاطات الخرسانية المرتكزة على التربة** (slabs on grade) | البند ٦-٧-٤ عنوانه «البلاطات الخرسانية المرتكزة على التربة»، و٦-٧-٤-٣ هو بند البلاطات المحتوية على تسليح للانكماش والحرارة |

So for a flight - a suspended one-way solid slab under 6-2-1-2 - the steel in the
second direction is item 7 of 6-2-1-2-3: a fifth of the main steel's area, not
fewer than four bars a metre. The 0.10% figure belongs to foundations (6-7-1) and
to slabs on grade (6-7-4), not to a flight, and the app already applies it to the
footing.

In `lib/stair_engine.dart` the distribution steel carries four terms and names the
governing one. Two labels were wrong and are corrected: the fifth of the main
steel was labelled "module practice" and it is the clause; and the five-bar floor
was cited as "item 7 of 6-2-1-3", which is the two-way section. The floor stays at
five, one bar above the page's four, and now says so.

The saw-tooth schedule carried its own copy of the same percentage, hardcoded
0.0015, and so asked for 0.15% at f_cu = 35 where the page asks for 0.165%. It
now calls `slabMinPct` in `lib/stair_engine.dart`, the one copy, and its check
prints the percentage it applied. A unit test holds the five points the page
prints, and reverting the interpolation to the old hardcoded 0.0015 makes it
fail (0.0015 against 0.00165), which is the proof the guard bites.

Item 9 on the same page, read from the page image at 200 dpi: «يجب وضع شبكة
علوية في البلاطات ذات سمك أكبر من ١٦٠ مم لا تقل عن ٢٠٪ من التسليح الرئيسي في كل
اتجاه وبحد أدنى ٥ فاي ٨/م». Twenty per cent of the main steel, in each direction,
with five phi 8 a metre as the floor. The decimal point in «٠٫٢٠٪» was a rendering
artefact, not the page: `topMesh = t > 160 ? max(0.2 As, 5 phi 8/m) : 0` in
`lib/stair_engine.dart` is the clause read correctly, and the question is closed.

## The cl. 3-4-1 calculation, and the field it refuses without (2026-12-26)

When table 4-10 does not exempt the member, the row now calculates instead of
refusing outright. The missing input was the **sustained share of the live load**,
which the code does not give and no stair carried. It is now a field on the stair
screen ("Sustained share of the live load", %), empty until the project states it,
saved with the project, with no fallback: an empty field is a refusal that names
it, and a zero would be the claim that none of the live load is sustained.

What the calculation prints, term by term: the service moment wL²/8 (wL²/2 for a
cantilever) times cos(theta) for the cut normal to the slope; I_g = bt³/12;
M_cr by Eq [4-71]; I_cr by transformed-section analysis (the code uses I_cr in
Eq [4-70] and never defines it); I_e by Eq [4-70]; Ec = 4400 sqrt(f_cu) (Eq
[2-1]); the immediate deflection under all loads and under the sustained part with
the elastic coefficient 5/384 (1/8 for a cantilever, from analysis, not the code);
alpha = xi/(1 + 50 mu') (Eq [4-73]) with xi = 2.00 and mu' = 0, which the row
states because no compression steel is designed at mid-span; and the total
delta = immediate + (alpha - 1) x sustained against L/250 (Eq [4-74]) or L/450
(Eq [4-75]).

Worked case, default space, waist 90 mm, f_cu 25, f_y 400, share 30%: span/h 27.7
against 25.7 so the table does not exempt; w = 5.98 dead + 3.00 live; M_cr 4.0,
M_a 6.0 kNm, I_cr 10.2e6, I_e 25.6e6 mm4; immediate 8.0 mm under all loads and
6.1 mm under the sustained part; delta = 8.0 + 6.1 = 14.1 mm against 10.0 mm
(L/250) - **FAIL**, and the flight at that waist is not one to build.

## 6-2-1-2-3 «التسليح» — the one-way slab's reinforcement (read 2026-12-27)

Printed 6-6 and 6-7 (PDF 197 and 198), read at 400 and 600 dpi. The stair's
flight is a one-way member, and this is the clause family that governs its steel.
The clause the stair rows cited before — 6-2-1-3 — is the **two-way** slab
section at p.6-7, whose items print as أ، ب، ج، د.

| item | what the page prints | page |
| --- | --- | --- |
| 1 | «يجب ألا تقل نسبة التسليح في الاتجاه الرئيسي عن 0.6/f_y من مساحة القطاع الخرساني الفعلي (A_c) ولا يقل عن التالي: في حالة إستخدام الصلب الطري العادي لا تقل نسبة التسليح عن 0.25% … في حالة إستخدام الصلب ذو النتوءات عالي المقاومة … 0.15% في حالة f_cu ≤ 30 N/mm² … 0.18% في حالة f_cu ≥ 40 N/mm²» | 6-6 |
| — | «تؤخذ النسبة من العلاقة الخطية للنسب السابقة في حالة 30 < f_cu < 40» — linear between the two percentages | 6-7 |
| 4 | «لا تتعدى أكبر مسافة بين أسياخ التسليح الرئيسي في مناطق العزوم عن 200 مم» | 6-7 |
| 5 | «ألا تقل مساحة مقطع أسياخ التسليح السفلية والممتدة إلى الركائز عن ثلث مساحة مقطع التسليح الموجب المستعمل في منتصف البحر» — a third, for the **bottom** bars reaching the supports | 6-7 |
| 7 | «يجب ألا تقل مساحة مقطع أسياخ التوزيع العمودية على التسليح الرئيسي عن خُمس مساحة مقطع التسليح الرئيسي وأقل عدد لأسياخ التوزيع يمكن استعمالها أربعة أسياخ في المتر» — a fifth, and four bars a metre | 6-7 |
| 8 | «أصغر قطر للأسياخ الرئيسية هو 6 مم للأسياخ المستقيمة و 8 مم للأسياخ المكسحة» — 6 mm straight, 8 mm bent | 6-7 |
| 9 | «يجب وضع شبكة علوية في البلاطات ذات سمك أكبر من 160 مم لا تقل عن 20% من التسليح الرئيسي في كل اتجاه وبحد أدنى 5 Ø8 /م» — 20 %, floor 5 Ø8 a metre | 6-7 |

**What the engine does with each.** Item 1: `slabMinPct` returns 0.15 % at or
below f_cu 30, 0.18 % at or above 40, linear between, and the required area is
the greater of that and 0.6/f_y A_c — the page. Item 4: the spacing is capped at
200 mm. Item 5: `bottomAtSupports = As / 3`, carried to the bar schedule and the
DXF. Item 7: a fifth of the main steel, with the module's own floor of five bars
a metre where the page prints four — stricter, and named as the module's. Item 9:
`t > 160 ? max(0.2 As, 5 Ø8)`. Item 8 was **not** applied: nothing refused a
6 mm cranked bar, and a new row now does.

**One row cited item 5 for the wrong steel.** The stair's top steel is taken as
a third of the main steel, and it was cited to item 5 — but item 5 is about the
bottom bars reaching the supports. The third for the top face is this app's
choice, and the row's source now says so.

## The shear clause, the seismic definitions, and the crack clause (read 2026-12-27)

Read at 200 dpi from the same PDF. Three citations were wrong, and the pages say
what the right ones are.

**Shear — printed 4-17 (PDF 97), «٢-٢-٤ حالة حد المقاومة القصوى في القص»:**

- «١-١-٢-٢-٤ قوة القص القصوى الاعتبارية في الكمرات» — أ: the shear is taken at the
  critical section **d/2 from the face of the support**; ب: a load within 2d of
  the face is taken at d/2 from the face.
- App numbering, reversing the printed groups the way the index does: **4-2-2-1-1**,
  p.4-17.

**Shear — printed 4-19 (PDF 99), «٣-١-٢-٢-٤ القيمة الاعتبارية لمقاومة الخرسانة
القصوى لإجهاد القص»:**

> تصمم العناصر الإنشائية لمقاومة قوى القص بواسطة القطاع الخرساني فقط في حالة عدم
> تعدي قيمة إجهادات القص القصوى بها والمحسوبة وفقا للمعادلة (٢٩-٤) …
> **q_cu(uncracked) = 0.16 √(f_cu/γ_c) N/mm² — Eq [4-29]**

App numbering: **4-2-2-1-3**, p.4-19. Table 4-4 on the same page gives q_umax by
grade (0.22 at 20 to 0.38 at 60) for the shear from moments that may be ignored.

**What the stair cited before:** `4-2-3-2 on printed 4-25` — the index gives
4-2-3-2 as p.4-43, «إجهادات القص الاعتبارية الناتجة عن عزوم لي», shear from
torsion. The row now cites 4-2-2-1-1 for the section and 4-2-2-1-3 for the
capacity, both read.

**Seismic — printed 6-78 (PDF 269), «٨-٦ الاشتراطات الخاصة لمقاومة أحمال الزلازل»:**

- «١-٨-٦ عام», «١-١-٨-٦ تعريف العناصر الإنشائية»: the elements that resist seismic
  action are defined — a beam (an element mainly in bending whose axial compression
  does not exceed 0.04 A_c f_cu), a column, a frame, a shear wall (ductile, low-rise
  and coupled), and coupled walls.
- App numbering: **6-8-1-1**, p.6-78. The chapter 6 index gives 6-8-1 «عام» and
  6-8-1-1 «تعريف العناصر الإنشائية» at p.6-78.

**What the stair cited before:** `6-1-1-8-6`, which appears nowhere in the index —
a mangled form of the printed ١-١-٨-٦. The sentence it supports was right: a stair
is not one of the elements the clause defines. The number was not.

**Crack width — `4-3-3` does not exist.** Chapter 4 runs 4-3-1 (deflection), then
**4-3-2 «حالات حدود التشخير»** at p.4-66, then 4-3-2-1 … 4-3-2-7. The stair row
cites 4-3-2 now. Its equations and tables (4-83, 4-84, 4-85, tables 4-11 and 4-12)
were read on 2026-12-27 and are recorded in the section below.


## The crack clause, the section capacity, and the figure the shear cites (read 2026-12-27)

Read at 200 dpi, and re-read at 400 dpi where a subscript decides the reading.
Pages opened: PDF 84, 100, 105, 146, 147, 148, 149, 150 — printed 4-4, 4-20,
4-25, 4-66, 4-67, 4-68, 4-69, 4-70.

**4-2-1-2-1, printed 4-4 (PDF 84).** Under «٤-٢-١-٢ القطاعات المعرضة لعزوم انحناء /
Sections Subjected to Flexure» the first sub-clause is «١-٢-١-٢ القطاعات ذات تسليح
شد فقط»: for a rectangular section, a solid slab, or a T-section whose neutral
axis lies in the flange, the ultimate moment is

> **M_u = (A_s f_y / γ_s)(d − a/2) ≥ M_u(applied) — Eq [4-1]**

with the compression taken as the equivalent rectangle of item ٩ above it: a
uniform 0.67 f_cu / γ_c over a depth a = 0.8 c, c the neutral-axis depth, drawn in
«شكل (٤-٤) المستطيل المكافئ لتوزيع إجهادات الضغط». The engine's
`disc = d² − 2M/(f_cd b)`, `A_s = f_cd b (d − √disc)/f_yd` is Eq [4-1] solved for
A_s. The row that compares M against `f_cd b d²/2` compares it against Eq [4-1]
at a = d: that limit is the module's arithmetic on the equation, not a limit the
page prints, and the row's source now says so.

**Figure 4-9, printed 4-20 (PDF 100).** The figure that carries the critical
section d/2 from the face, with its three cases, is captioned «شكل (٤-٩) توزيع
إجهادات القص والقطاعات الحرجة في الكمرات». Its cases are (a) a distributed load,
(b) a concentrated load at d/2 ≤ a ≤ 2d, (c) a concentrated load at a < d/2. The
shear module cited it as fig (4-6) in its header and in both language versions of
its four assumptions; all four now say fig (4-9). Item ب on the same page is the
rule the module follows: the shear stress shall not exceed q_cu of Eq [4-29],
with the concrete's strength after cracking taken per Eq [4-30].

**4-2-2-2 «البلاطات والقواعد» / Slabs and Footings, printed 4-25 (PDF 105).**

> «تصمم البلاطات والقواعد ويحدد سمكها على أساس أن تتم مقاومة القص بواسطة
> الخرسانة فقط وطبقاً للمعادلة (٤-٢٩).»

and 4-2-2-3 «القص الثاقب» follows on the same page: punching is resisted «بواسطة
الخرسانة فقط وبدون مشاركة من صلب التسليح» for solid slabs and flat slabs under
250 mm thick at the critical perimeter. **The stair cited this as 4-2-3-2**, which
the register records as torsion at p.4-43 («إجهادات القص الاعتبارية الناتجة عن
عزوم لي», q_tu = M_tu/(2 A_o t_e)). The number printed on p.4-25 is 4-2-2-2, and
every occurrence in `lib/engine/design/stair/stair_shear.dart` and its test now
says so, in both languages.

**4-3-2 «حالات حدود التشخير» / Limit States of Cracking, printed 4-66 to 4-70.**

- 4-3-2-1 «العوامل التي تؤثر على عرض الشروخ» — the factors: the concrete cover,
  the type and diameter of the steel, the distribution and the value of the
  stress in the tension steel.
- 4-3-2-2 «استيفاء حالة حد التشخير» — the equations, on p.4-67:

> **w_k = β · s_rm · ε_sm — Eq [4-83]**
> **s_rm = 50 + 0.25 k₁ k₂ (φ / ρ_r) — Eq [4-84]**
> **ε_sm = (f_s / E_s) [1 − β₁ β₂ (f_sr / f_s)²] — Eq [4-85]**

> «بشرط أن تكون قيم w_k أقل من أو تساوي القيم القصوى w_kmax المعطاة بالجدول (٤-١٢).»

  At 200 dpi the subscripts of [4-85] are not readable; at 400 dpi the equation is
  f_s/E_s multiplied by the bracket. p.4-70 defines f_s and f_sr: both are the
  steel stress on the cracked section, f_s under the service loads and f_sr under
  the loads that caused the first crack, so f_sr/f_s is M_cr/M, the ratio
  `lib/engine/input/tools/crack_width.dart` computes. The module's note that
  called this a reading of the equation's shape now records it as printed.
- The factors, p.4-69 and p.4-70: β = 1.70 for load-induced cracks, 1.30 for
  imposed deformation at a restrained section of depth ≤ 300 mm, 1.70 above
  800 mm; β₁ = 0.80 deformed bars, 0.50 mild; β₂ = 1.00 short-term, 0.50 sustained;
  k₁ = 0.80 deformed, 1.60 mild; k₂ = 0.5 in bending, 1.00 in pure tension, and
  (ε₁ + ε₂)/(2 ε₁) in biaxial bending (Eq [4-86]).
- ρ_r = A_s / A_cef, A_cef the effective tension area: the width times t_cef, and
  t_cef twice and a half the distance from the tension face to the centroid of the
  tension steel, **and in slabs not more than (t − c)/3**. The module uses the
  2.5 d′ and reports that it does not apply the slab cap, because c at the
  cracking stage is not computed there.
- **Table 4-11, printed 4-68:** «تقسيم عناصر المنشآت حسب تعرض أسطح الشد بها
  للعوامل البيئية» — four sections, protected / unprotected / harmful / rust-causing,
  each with the members it covers.
- **Table 4-12, printed 4-69:** w_kmax = 0.30 / 0.20 / 0.15 / 0.10 mm for
  sections 1 to 4.
- **A defect in the print, not in the app:** p.4-70 says f_s «يشترط ألا تزيد عن
  القيمة المعطاة في جدول (٤-١١)» — but table 4-11 is the exposure classification
  and prints no stress. The module applies no stress cap and carries the sentence
  as an open note, which is what the page supports.

**What the badges do now.** The crack row, the section-capacity row and the main
steel row all stand on pages read and recorded here. The main steel row is
CODE-VERIFIED for the first time: the area above the minimum is Eq [4-1] of
4-2-1-2-1, not a clause nobody opened. A new row prints the bottom steel at the
supports (item 5 of 6-2-1-2-3) with both areas, which the audit table listed as a
value the engine carried and no row showed.

## The doubly reinforced section, recorded 2026-12-27

`lib/engine/design/beam/doubly_reinforced.dart` implements cl 4-2-1-2-4-د. What
it takes from the clause, and what it does not:

- **The limit is the app's own** (`kKlimFor`), not a constant. The block depth at
  the limit is a_max = 0.8 (c/d)_lim d, which is d(1 - sqrt(1 - 2 kKlim)) and not
  kKlim d: at f_y 420 those are 0.248 d and 0.217 d, and the shallow one caps the
  block 12 per cent early. The parked test that came in from the withdrawn branch
  had worked cases A and D against the f_y 400 row for every grade; the restored
  test uses the grade's own row, and the difference on case D is 27 kN.m of
  capacity the section does not have.
- **Item 1 (p.4-9)** is the strain check at x_max: f_s' = 0.003 (x_max - d')/x_max
  E_s against f_y/gamma_s, waived under d'/d of 0.20 (mild), 0.15 (<=350) and
  0.10 (<=420), and never waived above 420.
- **Item 2** is 15 d_b of the compressed bar; the beam's stirrup spacing is capped
  by it, and the note fails when a spacing the caller supplies is over it.
- **Item 3** is named and not evaluated: the page prints no limit for the forming
  and buckling of the compression bars, and a check that did not run is not a
  pass.
- **Item 4** is a preference (A's <= 4 per cent of As) and never moves a number;
  **item 5** is the floor (A's >= 10 per cent of As) and is reported beside the
  equation's own A's rather than folded into it. **Settled on the page
  2026-12-27:** p.4-9 prints «يفضل» for the 4 per cent and «في جميع الأحوال» for
  the 10 per cent, so the 40 per cent cap an earlier note carried is not this
  clause.
- **Table 4-2, printed p.4-7 (PDF ٨٧), read:** the four columns are the grade,
  c_max/d, μ_max and R_max, and the last two are printed per grade:
  R_max = 0.180 / 0.161 / 0.150 / 0.146 / 0.137 / 0.128 / 0.120 for 240 to 700,
  μ_max = 6.85 / 4.11 / 3.29 / 3.03 / 2.38 / 1.83 / 1.46 x 10⁻⁴ f_cu. The engine
  designs on c_max/d through kKlim (R_max = 0.67 kKlim to the print's rounding)
  and does not carry a second coefficient that nothing reads.
- **Where the clause does not reach, the refusal stands**: the equations are for
  a rectangle, so a flanged section past its limit keeps the refusal, and a
  section whose two faces need more than 4 per cent of its gross area is refused
  as unbuildable rather than returned with a caveat.
