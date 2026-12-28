# ASTRUCT — المعمارية الهدف: ما هو موجود اليوم، وأين يجب أن يذهب

**المرحلة ١ من برومت التنفيذ المعدّل** (رسالة المستخدم 281154590 و281154593 و281154599 و281155013). لا سطر كود تغيّر في هذا العمل: هذا المستند هو المخرج الوحيد.

- الفرع `deck-main`، الالتزام `d743da0` بتاريخ 2026-12-28 00:06 +0200.
- كل رقم وكل ادعاء هنا مأخوذ من ملف ورقم سطر في هذا الالتزام. ما لم أفتحه لا أصفه.
- **لم يُشغَّل `dart analyze` ولا `flutter test`**، ولا يُدَّعى غير ذلك: بيئة العمل هنا فيها SDK 3.6.0 والمشروع يطلب 3.12 أو أعلى، فأي ادعاء عن نتيجة تشغيل سيكون ادعاءً لا سند له. القراءة من الكود، والحصر بالعدّ.

---

## ٠. الأرقام في سطر واحد

| البند | العدد | من أين |
| --- | ---: | --- |
| ملفات طبقة المحركات | 160 | `find lib/engine -name '*.dart'` |
| أسطر طبقة المحركات | 67,931 | مجموع `wc -l` |
| أسطر `lib/` خارج المحركات | 26,631 | منها `l10n` 4,845 و`dxf` 2,044 و`report` 3,538 و`painters` 2,157 |
| ملفات محرك تستورد Flutter أو `dart:ui` | **0** | محروس باختبار: `test/engine/layer_guard_test.dart:55` |
| ملفات محرك تستورد قاموس الواجهة `l10n` | **22** | 25 سطر استيراد |
| ملفات اختبار للمحركات | 91 (14,187 سطرًا) | `test/engine/**` |
| ملفات محرك بلا اختبار مباشر | **73** | من 160، بعد ستة اختبارات أُضيفت في ٢٨ ديسمبر (كانت ٨٢) |
| ملفات محرك لا يلمسها أي اختبار رقمي ولو بالوراثة | **42** | إغلاق الاستيراد من كل اختبار فيه رقم (كانت ٤٩) |
| إشارات بند كود في تعليقات المحرك | 360 | `cl.`/`بند`/`Eq` |
| منها يمر عبر `SourceRef.code` | 43 (و1 عبر `code201`) | أي أن نسبة صغيرة فقط من البنود مُعلَّمة بنيويًا |

الخلاصة في سطر: المحرك كبير (68 ألف سطر) ونظيف من الواجهة (صفر استيراد Flutter)، و**٤٢ ملفًا منه لا يلمسه أي اختبار فيه رقم**. الستة التي كانت في رأس القائمة — `line_solver` و`geotech_engine` و`seismic_engine` و`combination_engine` و`flat_slab` و`ribbed_slab` — بقى لكل واحد منها اختبار بحل مقفول مكتوب بجانب توقّعه، وما زال **الرياح والإطار المستقل و`beam_solver`** بلا رقم يمسكها.

---

## ١. حصر طبقة المحركات كما هي اليوم

الشجرة الحالية ثلاث طبقات، وهذا مكتوب في `lib/engine/README.md:1-45` ومحروس في `test/engine/layer_guard_test.dart`:

- `input/` — القيم التي تقرأها النماذج، والأدوات المشتركة (جداول الكود، أطوال التثبيت، المسافات، مقيّم معادلات المصنف).
- `design/` — النماذج التي تُخرج النتائج، دليل لكل عنصر.
- `results/` — شكل الحكم والاستشهاد الذي يعيده التصميم.

وهذا هو الحصر الكامل، مجموعة كما هي في الشجرة لا كما يريدها البرومت: 21 مجلدًا تحت `design/`، و7 تحت `input/`، و`results/`.


**`design/aggregate/`** — 1 ملف، 1,244 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/aggregate/aggregate_engine.dart` | 1244 | المقاس الأقصى للركام وحدوده: جدولا ٢-٢٨ (الحريق) و٢-٢٩، والتفريغ الكيميائي، وحد المقاس لكل عنصر. |

**`design/analysis/`** — 5 ملف، 2,190 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/analysis/closed_form.dart` | 287 | الحلول المغلقة (عزم، قص، ترخيم) التي تتحقق الشاشة بها من نفسها، محسوبة من مدخلات الشاشة لا مكتوبة بجانبها. |
| `design/analysis/free_shape.dart` | 250 | خط يرسمه المهندس: عقد وأعضاء وركائز وأحمال، يُبنى منه نموذج الخط. |
| `design/analysis/line_envelope.dart` | 295 | مظروف N وQ وM لكل مقطع على حالات الأحمال التي يُصمَّم عليها. |
| `design/analysis/line_shapes.dart` | 294 | الأشكال الجاهزة (بسيط، كابولي، مستمر) كإعدادات للنموذج الحر نفسه. |
| `design/analysis/line_solver.dart` | 1064 | حلّال إزاحة مباشرة ثنائي الأبعاد: كمرة وكابولي وكمرة مستمرة وإطار وجمالون في نموذج واحد، بـDart خالص. |

**`design/beam/`** — 14 ملف، 5,910 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/beam/beam_crack.dart` | 150 | عرض الشرخ على مقطع التصميم: بند ٤-٣-٢ ومعادلات ٤-٨٣..٤-٨٥. |
| `design/beam/beam_deflection.dart` | 228 | ترخيم بحر واحد عبر سلسلة الترخيم القائمة: عزم القصور الفعّال ومعادلتا ٤-٧٠ و٤-٧١. |
| `design/beam/beam_design.dart` | 908 | المسار الذي يجمعه المحرك للشاشة: يربط المدخلات بالمحرك ويبني الصفوف، ويحمل فحص الحريق. |
| `design/beam/beam_engine.dart` | 1419 | قلب تصميم الكمرة المستطيلة: الانحناء والقص والحد الأدنى والتسليح الجانبي والاستقرار الجانبي (٦-٣-١-٧). |
| `design/beam/beam_interaction.dart` | 240 | مخططا العزم-الانحناء والقص للكمرة، من حساب المحرك نفسه. |
| `design/beam/beam_patterns.dart` | 231 | توزيع الحمل الحي على بحور الكمرة المستمرة لأقصى عزم. |
| `design/beam/continuous_beam.dart` | 308 | تحليل الكمرة المستمرة بمعادلة الثلاث عزوم معاملات ثابتة. |
| `design/beam/corbel_engine.dart` | 325 | الكوربل: ٤-٢-٢-٥ من تعريف الكوربل حتى التسليح، ومعاملات الاحتكاك الثلاثة. |
| `design/beam/deep_beam_engine.dart` | 265 | الكمرة العميقة: ٤-٢-٢-٧-١، حدود l/d ومعاملات δ ومعادلات ٤-٥٦. |
| `design/beam/doubly_reinforced.dart` | 392 | المقطع المستطيل مزدوج التسليح: بند ٤-٢-١-٢-٤-د وشروط ص.٤-٨ و٤-٩. |
| `design/beam/moment_redistribution.dart` | 104 | إعادة توزيع عزوم الركائز كما يطبّقها الشيت على صفوف «تحليل Calc». |
| `design/beam/panelled_beams.dart` | 1035 | الكمرات المتقاطعة: توزيع حمل البلاطة بين الاتجاهين وتصميم الكمرات والكمرات المحيطية. |
| `design/beam/panelled_math.dart` | 156 | حساب الحد الأدنى لتسليح الكمرات المتقاطعة، في ملف مستقل لا يستورد إلا dart:math. |
| `design/beam/section_properties.dart` | 149 | خصائص مقطع T أو L: المساحة والمركز وعزم القصور. هندسة لا بند. |

**`design/column/`** — 5 ملف، 3,468 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/column/circular_column.dart` | 466 | العمود الدائري: تصميم وفحص كما يفعل محرك العمود المستطيل. |
| `design/column/column_biaxial_check.dart` | 206 | اتساق الانفعالات لاتجاه واحد من المقطع، وهو أساس فحص العمود ثنائي المحور. |
| `design/column/column_engine.dart` | 2048 | تصميم الأعمدة كما في شيت Columns: تفاعل P-M، النحافة، الحد الأدنى، ثم التفاصيل. |
| `design/column/column_seismic_detail.dart` | 539 | تفاصيل العمود الزلزالية حسب درجة مطاوعة الإطار: بندان والدرجة تحددهما. |
| `design/column/effective_length.dart` | 209 | الطول الفعّال للعمود من بند ٦-٤-٥-١ وجدول ٦-١. |

**`design/foundation/`** — 7 ملف، 4,082 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/foundation/bearing_engine.dart` | 109 | فحص الارتكاز ٤-٢-٤: المعامل 0.67 وحدّ الاحتواء وشكل الانتشار. |
| `design/foundation/combined_footing_engine.dart` | 479 | القاعدة المشتركة لعمودين، وكمرة الربط عندما يطلبها. |
| `design/foundation/combined_footing_rigidity.dart` | 135 | اختبار الجساءة النسبية ٦-٧-٣-٢: K_r لا تقل عن 0.50. |
| `design/foundation/fence_pad_engine.dart` | 175 | قاعدة عمود سور: ضغط التربة تحتها والطبقة العادية أسفلها. |
| `design/foundation/footing_engine.dart` | 1808 | تصميم القاعدة المنفصلة كاملًا: الأبعاد والقص والانحناء والتسليح وعدد الأشرطة. |
| `design/foundation/footing_from_columns.dart` | 144 | توليد القواعد من الأعمدة التي صمّمها التطبيق، لا من قائمة مكتوبة في الملف. |
| `design/foundation/pile_cap_engine.dart` | 1232 | قاعدة الخوازيق: السماكة الدنيا والقص الثاقب والتسليح والحد الأدنى. |

**`design/frame/`** — 17 ملف، 5,711 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/frame/beam_model.dart` | 192 | نموذج كمرة لشاشة القوى الداخلية وخطوط التأثير. |
| `design/frame/beam_solver.dart` | 572 | حلّال كمرة أويلر-برنولي بالإزاحة المباشرة وتكامل غاوس ثلاثي النقاط. |
| `design/frame/frame3d.dart` | 684 | عقد وأعضاء وأحمال الإطار الفراغي، ست درجات حرية للعقدة. |
| `design/frame/frame_envelope.dart` | 187 | مظروف قوى نهايات الأعضاء على كل الحالات المحلولة، مع اسم الحالة. |
| `design/frame/frame_joint_checks.dart` | 634 | بند ٦-٨-٢-٣-٢: عمود الإطار ذي المطاوعة الكافية كمقارنات، كل واحدة برقمها وحدّها. |
| `design/frame/frame_solver.dart` | 435 | حلّال الإطار المستوي بالإزاحة المباشرة. |
| `design/frame/influence_line.dart` | 189 | خطوط التأثير: حمل وحدة يسير على البحر ويعطي رد الفعل والقص والعزم. |
| `design/frame/joint_design.dart` | 270 | وصلة كمرة-عمود واحدة مُصمَّمة: القص والاحتواء والتثبيت والكانات في قيمة واحدة. |
| `design/frame/joint_shear.dart` | 422 | فحص وصلة مونوليث (باب ٦، بند ٦-٦) بأرقام منقولة ومعلَّمة REVIEW. |
| `design/frame/load_cases.dart` | 219 | حالات الأحمال والمظروف التصميمي مع اسم الحالة الحاكمة. |
| `design/frame/load_path.dart` | 80 | مسار الحمل على خط التأثير. |
| `design/frame/load_train.dart` | 86 | عربة أحمال متحركة بمسافات ثابتة على خط التأثير. |
| `design/frame/member_graph.dart` | 134 | أي أعمدة يصلها عضو مرسوم، وأين الفراغات. |
| `design/frame/portal_frame_engine.dart` | 1074 | إطار جامد مستقل: بحر واحد ودور واحد ووصلات مونوليث. |
| `design/frame/seismic_frame_geometry.dart` | 101 | شروط الهندسة الزلزالية ٦-٨-٢-١ قبل أي حديث عن المطاوعة. |
| `design/frame/truss_model.dart` | 64 | جمالون مستوٍ: عقد بدرجتي حرية وأعضاء قضيبين. |
| `design/frame/truss_solver.dart` | 368 | حلّال جمالون بالإزاحة المباشرة مع فحص اتزان عقدة بعقدة يُبلَّغ مع الجواب. |

**`design/geotech/`** — 1 ملف، 1,838 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/geotech/geotech_engine.dart` | 1838 | مدخلات التربة والتوصية بالقاعدة وأنواع الخوازيق وسعتها، مع تصريح بأن الكود ٢٠٣ لا بنود جيوتقنية له. |

**`design/layout/`** — 1 ملف، 2,206 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/layout/layout_engine.dart` | 2206 | تخطيط الموقع: قطعة أرض فارغة تدخل، شبكة أعمدة مقترحة وسماكات تخرج. |

**`design/loads/`** — 3 ملف، 1,434 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/loads/beam_loads.dart` | 548 | أحمال الكمرات الخطية: من البلاطة والحوائط والوزن الذاتي. |
| `design/loads/combination_engine.dart` | 654 | توليد توليفات الأحمال: بند ٣-٢-١-١ فرع (ب) والمعادلات ٣-١ إلى ٣-١٤. |
| `design/loads/loads_engine.dart` | 232 | سلسلة الحمل المساحي كما في الشيت، معاد بناؤها في التطبيق ليحسبها لا ليقرأها. |

**`design/misc/`** — 5 ملف، 2,911 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/misc/column_interaction.dart` | 853 | مخطط تفاعل M-N للعمود، مأخوذ من نموذج المقطع الذي يحمله مسار التصميم. |
| `design/misc/frame3_for_model.dart` | 794 | ربط الإطار الفراغي بالنموذج: عزوم الأعمدة الفراغية ومظروفها. |
| `design/misc/frame_loads.dart` | 426 | كل حمل يصل الإطار، سطرًا سطرًا، قبل أي توليف. |
| `design/misc/line_frame.dart` | 582 | قراءة قوى نهايات الأعضاء الرأسية من الإطار إلى الأعمدة، ورفض العضو غير الرأسي. |
| `design/misc/water_section_engine.dart` | 256 | فحص مقطع خزان: ٤-٣-٢-٧، n=10، وجدول ٤-١٦، وحدود التسليح ٠٫١٥٪ و٠٫٣٠٪. |

**`design/model/`** — 3 ملف، 1,414 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/model/building_model.dart` | 1227 | نموذج المشروع: الهندسة والأحمال في مكان واحد يقرأه كل شيء، وهو مركز الاعتماديات في الشجرة. |
| `design/model/model_footings.dart` | 140 | القواعد التي يحملها النموذج، من القواعد التي صمّمها التطبيق. |
| `design/model/model_walls.dart` | 47 | الحوائط كما يحتاجها الرسم، لا كما تحتاجها الحسابات. |

**`design/punching/`** — 1 ملف، 280 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/punching/punching_engine.dart` | 280 | القص الثاقب: نقل خلية بخلية من Inputs 270..295، معادلة ٤-٤٦ وشكل ٤-١٣ ومعادلة ٦-٢٥. |

**`design/quantities/`** — 7 ملف، 1,629 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/quantities/concrete_quantities.dart` | 345 | كميات الخرسانة: رقم لكل عنصر، ومكان واحد يقيس البلاطات والكمرات. |
| `design/quantities/material_takeoff.dart` | 199 | بنود مواد المتر المكعب والطوب: أسمنت ورمل وزنك وماء وطوب. |
| `design/quantities/mix_design.dart` | 182 | تصميم الخلطة بالحجم المطلق من شيت الخلطة ومدخلاتها. |
| `design/quantities/project_cost.dart` | 181 | تكلفة مواد المشروع: الكميات المطبوعة × الأسعار المُدخلة. |
| `design/quantities/project_materials.dart` | 143 | تجميع مدخلات بنود المواد لمشروع واحد من المبنى وكمية الخرسانة. |
| `design/quantities/quantity_board.dart` | 418 | جدول الكميات: ما تجمعه تصاميم المشروع نفسها، عائلة عائلة. |
| `design/quantities/wall_quantities.dart` | 161 | مساحات الحوائط والمحارة والأرضيات من الهندسة، كما في صفوف الكميات. |

**`design/schedule/`** — 1 ملف، 382 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/schedule/schedule_engine.dart` | 382 | جدول حديد التسليح: صف لكل عضو، من التصاميم القائمة لا معادًا حسابه. |

**`design/seismic/`** — 2 ملف، 2,224 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/seismic/seismic_detailing.dart` | 331 | ما تطلبه كل درجة مطاوعة بندًا بندًا، وهل يحسبه هذا البناء فعلًا. |
| `design/seismic/seismic_engine.dart` | 1893 | الزلازل: ECP 201 (2012) باب ٨ من المنطقة إلى القص القاعدي، ثم P-Delta ومعامل الأساس. |

**`design/slab/`** — 11 ملف، 5,671 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/slab/flat_slab.dart` | 1367 | البلاطة المسطحة: بند ٦-٢-٥، توزيع العزوم والشرائح والقص الثاقب، في ملف مستقل لا يمسّ محرك البلاطة. |
| `design/slab/ribbed_slab.dart` | 1422 | البلاطات المعصبة والهوردي والوافل: حدود ٦-٢-٢ وجدولا α/β ومسار التصميم. |
| `design/slab/slab_deflection.dart` | 457 | ترخيم البلاطة: المعادلات ٤-٧٤ إلى ٤-٧٩ وحدودها حسب نوع العنصر. |
| `design/slab/slab_engine.dart` | 616 | الحد الأدنى لسماكة البلاطة المصمتة من بندين، والتحقق من التصميم. |
| `design/slab/slab_load_distribution.dart` | 234 | تحويل حمل البلاطة إلى كمراتها: خلايا Beams!P وBeams!Q منقولة. |
| `design/slab/slab_panel_continuity.dart` | 74 | أي حواف البلاطة يشترك فيها بلاطة أخرى، وما يعطيه ذلك لكل اتجاه. |
| `design/slab/slab_schedule.dart` | 274 | جدول حديد بلاطة واحدة كما في شيت Bars، بترتيبه وأعمدته. |
| `design/slab/slab_self_weight.dart` | 173 | الوزن الذاتي للبلاطة حسب نوع الأرضية التي يملكها المبنى فعلًا. |
| `design/slab/slab_thickness_path.dart` | 315 | السماكة كمسار شروط: معادلة ٤-٨٢ وشروطها الخمسة المقروءة، مع بدائلها. |
| `design/slab/slab_top_mesh.dart` | 91 | الشبكة العلوية: بند ٩ ص.٦-٧، ونسبة ٢٠٪ وحدّ φ8. |
| `design/slab/slab_two_way.dart` | 648 | البلاطة ذات الاتجاهين: المساران (الكود والجدول) والتصميم والترخيم. |

**`design/stair/`** — 6 ملف، 5,443 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/stair/stair_bars.dart` | 102 | استدعاءات حديد السلم في مكان واحد: مساحة لكل متر ومسافة واحدة. |
| `design/stair/stair_deflection.dart` | 311 | مسار الترخيم المقبول للسلم، وما ليس منه. |
| `design/stair/stair_detailing.dart` | 3100 | الحديد الذي يُبنى به السلم فعلًا: علامات وقطع وفحوص، وأكبر ملف في الشجرة. |
| `design/stair/stair_engine.dart` | 766 | تصميم قلبة السلم بترتيب حساب شيت Stairs نفسه، وكل رقم بقنده. |
| `design/stair/stair_shear.dart` | 277 | قص السلم، وأن الكود لا بند له، مع تطبيق قاعدة البلاطة ٤-٢٥. |
| `design/stair/stair_space.dart` | 887 | السلم كما تسمح به المساحة قبل أي حديد: القائمة والنائمة والقواعد. |

**`design/strut_and_tie/`** — 1 ملف، 400 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/strut_and_tie/strut_and_tie_engine.dart` | 400 | الشدّادات والتيارات: باب ٦-١١ ومعادلات ٦-٧٠..٦-٧٤، لعناصر ثلاثة تسأل الأسئلة نفسها. |

**`design/torsion/`** — 2 ملف، 1,386 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/torsion/torsion_engine.dart` | 1248 | الالتواء: الإجهاد الذي يضعه على الخرسانة، والكانات المغلقة، والحديد الطولي الزائد، والحدّان. |
| `design/torsion/torsion_input.dart` | 138 | من أين يأتي التواء السطر وكيف يُخزَّن، لأن السطر لم يكن يحمل عزمًا فيبقى صفرًا. |

**`design/walls/`** — 4 ملف، 3,361 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/walls/wall_bars.dart` | 371 | حديد الحائط كأسياخ: قطر ومسافة لكل وجه، من المساحة التي يعطيها المحرك. |
| `design/walls/wall_engine.dart` | 1377 | الحوائط كما يصممها الشيت: نقل خلية بخلية من «الحوائط Walls» في build334. |
| `design/walls/wall_interaction.dart` | 73 | مخطط تفاعل الحائط على نموذج مقطع العمود الذي يحيله الكود إليه. |
| `design/walls/walls_engine.dart` | 1540 | محرك الحوائط بالبند ٦-٥ مع بنود العمود التي يستعيرها، بخطوات الدليل الخمس عشرة. |

**`design/wind/`** — 3 ملف، 2,723 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `design/wind/wind_engine.dart` | 894 | أحمال الرياح: ECP 201 باب ٧، سلسلة عوامل مستقلة ومجموع واحد. |
| `design/wind/wind_gates.dart` | 369 | الفحوص التي تقرر هل يُستخدم الجدول أصلًا، وأي عمود منه يُقرأ. |
| `design/wind/wind_special.dart` | 1460 | الحالات الخاصة ٧-٦-٥ إلى ٧-٦-١١: أسوار ومداخن، كل واحدة بمعاملها وصفحتها. |

**`input/covers/`** — 2 ملف، 785 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `input/covers/cover_inputs.dart` | 671 | الغطاء الخرساني لكل عائلة عنصر، وفحص الحريق الذي يحمله، ومسارا إغلاق الفجوة. |
| `input/covers/stair_cover.dart` | 114 | غطاء السلم من وحدة الغطاء، لا من افتراضي داخل السلم. |

**`input/loads/`** — 2 ملف، 244 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `input/loads/load_model.dart` | 152 | نموذج الحمل الواحد للمشروع، مشتق من الأحمال التي أدخلها المهندس. |
| `input/loads/loads_inputs.dart` | 92 | ما تُعطاه سلسلة الحمل المساحي، ومعاملات الكود الخاصة بها. |

**`input/materials/`** — 3 ملف، 693 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `input/materials/material_inputs.dart` | 244 | مدخلات المواد التي يحملها المشروع، مقروءة ومسمّاة عند غيابها. |
| `input/materials/material_tables.dart` | 177 | جداول المواد في المصنف: الخلطات وأنواع الطوب التي يضربها البند. |
| `input/materials/mix_inputs.dart` | 272 | مدخلات الخلطة الخرسانية كقيم، من المدخلات C108:C121. |

**`input/project/`** — 14 ملف، 2,895 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `input/project/case_contract.dart` | 155 | عقد حالة الحمل: الشكل الذي يخرج به كل محرك قبل أن يُولَّف، وما على المنتج والمستهلك. |
| `input/project/climate_project.dart` | 84 | سجل الموقع المناخي الذي يحفظه المشروع، لأن اختيارًا واحدًا يخدم ثلاث شاشات. |
| `input/project/combined_footing_input.dart` | 125 | مدخلات القاعدة المشتركة، نُقلت خارج المحرك لفك اعتماد المشروع على محرك. |
| `input/project/combined_footing_project.dart` | 38 | القاعدة المشتركة التي يحملها المشروع. |
| `input/project/element_fields.dart` | 194 | الحقول التي يضيفها عنصر لفحص لا يعمل بدونها، وموقف كل حقل. |
| `input/project/plan_topology.dart` | 208 | ما تصنعه مجموعة الخطوط المرسومة: حلقات مغلقة وأماكن لا تُغلق. |
| `input/project/project.dart` | 222 | المشروع: الأرقام المكتوبة والمصنف الذي حُرِّر عليه والتواريخ. |
| `input/project/project_inputs.dart` | 250 | ما يقرأه المحرك من المشروع، مسلَّمًا إليه لا مطلوبًا من حالة الواجهة. |
| `input/project/project_store.dart` | 336 | المشاريع على الهاتف: ما يوجد، وما اسمه، وكيف يُكتب. لا هندسة فيه. |
| `input/project/seismic_inputs.dart` | 217 | مدخلات التصميم الزلزالي: نوع التربة والطيف ومجموعة الأهمية والنظام ودرجة المطاوعة. |
| `input/project/seismic_project.dart` | 114 | المدخلات الزلزالية التي يحملها المشروع، تُكتب كاملة عند كل تغيير. |
| `input/project/site_geometry.dart` | 528 | الموقع كنموذج واحد يقرأه المبنى والتخطيط: القطعة والارتدادات والمساحة المحسوبة لا المخزَّنة. |
| `input/project/wind_inputs.dart` | 264 | مدخلات الرياح: المسار ونوع المبنى والاتجاه وفتحات الأسطح والمواد. |
| `input/project/wind_project.dart` | 160 | مدخلات الرياح التي يحملها المشروع بعد أن كانت تعيش في الشاشة وتموت معها. |

**`input/project/storage/`** — 3 ملف، 268 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `input/project/storage/project_files.dart` | 36 | واجهة ملفات المشروع: أربع عمليات واسم، وخلفيتان (هاتف ومتصفح). |
| `input/project/storage/project_files_io.dart` | 163 | خلفية الملفات على الهاتف: dart:io وpath_provider. |
| `input/project/storage/project_files_web.dart` | 69 | خلفية الملفات في المتصفح: dart:html. |

**`input/text/`** — 1 ملف، 30 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `input/text/language.dart` | 30 | اللغة المعروضة كمدخل، بدل قراءتها من كائن حالة الواجهة. |

**`input/tools/`** — 27 ملف، 6,072 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `input/tools/aggregate_iso_geometry.dart` | 149 | هندسة صورة حبيبة الركام، خارج الرسّام لتُختبر بلا شاشة. |
| `input/tools/bar_schedule.dart` | 707 | الحديد كأسياخ حقيقية: علامة وقطر وشكل وطول قطع وعدد ووزن، من المساحة المطلوبة. |
| `input/tools/bar_spacing.dart` | 51 | مساحة السيخ والمسافة التي تحمل مساحة تصميم، في مكان واحد، والتقريب لأعلى. |
| `input/tools/clear_spacing.dart` | 261 | الصافي بين سيخين في صف: بند ٧-٣-٣-١ (ب) ص.٧-٦. |
| `input/tools/column_reference.dart` | 427 | الأعمدة كما في ملفه المرجعي: ٢٤ صفًا حيًّا من build374. |
| `input/tools/column_sections.dart` | 35 | مفتاح مقطع العمود في مكان واحد، يقرأه الإطار المستوي والفراغي. |
| `input/tools/concrete_modulus.dart` | 50 | معامل مرونة الخرسانة من الكود: معادلة ٢-١ ص.٢-٢٣. |
| `input/tools/concrete_strength.dart` | 11 | مقاومة الشد للخرسانة كدالة واحدة مع بندها: f_ctr = 0.6√fcu. |
| `input/tools/crack_width.dart` | 322 | عرض الشرخ: بند ٤-٣-٢ وجدولا ٤-١١ و٤-١٢، بأربعة أقسام وحدود w_kmax. |
| `input/tools/development_length.dart` | 523 | أطوال التثبيت والتراكيب والحدود الدنيا لسطح السيخ: معادلات ٤-٦٦ و٤-٦٧ وجداول ٤-٩. |
| `input/tools/drawing_units.dart` | 24 | رقم واحد بكتابة واحدة في الرسم: المليمتر عاريًا والوحدة تُكتب مرة. |
| `input/tools/ec_modulus.dart` | 42 | معامل المرونة في مكان واحد مع بنده: معادلة ٢-١ (نسخة ثانية من الملف السابق). |
| `input/tools/eq_node.dart` | 169 | معادلة كأجزاء قبل أن يرسمها شيء: بسط ومقام ورمز ومرجعه. |
| `input/tools/eval_graph.dart` | 98 | المصنف كما يحمله التطبيق: سطر لكل خلية، متدفقًا من الملف المولَّد. |
| `input/tools/eval_value.dart` | 267 | نموذج قيم المصنف: الخلية الفارغة صفر، والنص والخطأ، وكل قاعدة يخطئ فيها المرء بهدوء. |
| `input/tools/flange_width.dart` | 212 | العرض الفعّال لشفة T أو L: بند ٦-٣-١-٨ ومعادلة ٦-٢٧. |
| `input/tools/k_limits.dart` | 142 | K_lim من درجة الحديد لا مجمَّدًا: جدولا ٤-١ و٤-٢. |
| `input/tools/ld_code.dart` | 145 | طول التثبيت الكودي من كتلة محركه في Inputs 1709..1731: معادلتا ٤-٦٦ و٤-٦٧. |
| `input/tools/ld_rule.dart` | 81 | سلّم التثبيت من شيت ثني الحديد: Ld = max(40d, 300, Kd) وفحصه. |
| `input/tools/number_input.dart` | 88 | الأرقام كما يكتبها المهندس: ٠١٢٣٤٥٦٧٨٩ والفاصلة العشرية العربية. |
| `input/tools/outcome.dart` | 163 | الشكل الذي يجيب به المحرك: تصميم أو رفض بسبب مسمّى، بدل قائمة فارغة أو null. |
| `input/tools/seismic_zones.dart` | 137 | منطقة الزلزالية لكل مدينة في جدول ٨-٢، مع تسارع كل منطقة. |
| `input/tools/slab_ribbed_two_way_tables.dart` | 144 | جدولا α/β للبلاطات المعصبة ذات الاتجاهين، منقولان من الكود. |
| `input/tools/slab_two_way_tables.dart` | 86 | جدول معاملات البلاطة ذات الاتجاهين، مولَّد من شيت Tables 179..250. |
| `input/tools/spacing_requirement.dart` | 130 | الفراغ الذي يجب أن يحفظه السيخ: بند ٧-٣-٣-١ وشكل ٧-٢، بقارئين. |
| `input/tools/stirrup_detail.dart` | 322 | كانة العمود كتفصيلة: الشكل والأبعاد الصافية والغطاء والخطاف وطول القطع. |
| `input/tools/wind_tables.dart` | 1286 | جداول باب ٧ المطبوعة كبحث فقط، وكل رقم يحمل صفحته. |

**`results/`** — 8 ملف، 1,037 سطر

| الملف | سطور | ما يحسبه |
| --- | ---: | --- |
| `results/check.dart` | 215 | الفحص في شكل واحد يقرأه كل شيء: الحالة والدليل والمصدر. |
| `results/check_text.dart` | 89 | ما يطبعه الفحص، مأخوذًا من النموذج لا معادًا بناؤه في الشاشة. |
| `results/pending_clauses.dart` | 50 | البنود المعلّقة، مولَّدة من tool/citations.txt ويحرسها CI. |
| `results/pending_clauses_mark.dart` | 21 | تعليم رقم البند المعلّق بنجمة، لا بعدّاد. |
| `results/punch_state.dart` | 87 | حالة حكم القص الثاقب كقيمة، لأن القاموس يقرأها أيضًا. |
| `results/site_test.dart` | 103 | اختبار موقعي في شكل فحص، ليجتمعا في تبويب واحد. |
| `results/slab_thickness_verdict.dart` | 85 | مكان واحد يقرر هل البلاطة سميكة بما يكفي، بعد أن أجابت ثلاثة محركات. |
| `results/source_ref.dart` | 387 | مصدر كل رقم: كود أو كود ٢٠١ أو كتاب أو خلية أو مدخل أو طريقة أو مكتب، بتسع حالات معرفة. |
### ما ليس موجودًا أصلًا في طبقة المحركات

هذه ليست نقيصة تُخفى، بل هي الفجوة بين الشجرة الحالية وشجرة البند ١٢:

| ما يطلبه البرومت | الموجود اليوم |
| --- | --- |
| Steel Design (بند ٦) | **لا شيء**. لا مجلد ولا ملف. وحدة الحديد أُزيلت من التطبيق بقرار سابق. |
| FEM (بند ٤) | **لا شيء**. لا عنصر لوح أو غلاف أو صلب، ولا شبكة. الموجود حلّالات إزاحة مباشرة لقضبان وأعضاء إطار فقط: `design/analysis/line_solver.dart`، `design/frame/frame_solver.dart`، `design/frame/frame3d.dart`، `design/frame/truss_solver.dart`. |
| Section Analysis (بند ٧) | ملف واحد 150 سطرًا لمقطع T وL فقط: `design/beam/section_properties.dart`. لا I ولا قناة ولا مركّب. ومنحنى العزم-انحناء موجود ضمنيًا في `design/misc/column_interaction.dart` لا كواجهة مستقلة. |
| Detailing (بند ٩) | موجود لكنه مبعثر: `design/stair/stair_detailing.dart` (3,101 سطرًا)، `design/schedule/schedule_engine.dart`، `design/slab/slab_schedule.dart`، `input/tools/bar_schedule.dart`، `input/tools/stirrup_detail.dart`. لا مجلد تفريد. |
| Drawing (بند ١٠) | **خارج المحرك**: `lib/dxf/dxf_document.dart` (1,847 سطرًا، Dart خالص) و`lib/dxf/slab_dxf.dart` (197). وغطاء الرسم لعنصر واحد فقط: البلاطة. |
| Reporting (بند ١٠) | **خارج المحرك**: `lib/report/` (3,538 سطرًا)، ونصفها قاموس تقارير `doc_l10n.dart` 1,369 سطرًا. |
| Visualization (بند ١١) | **خارج المحرك**: `lib/painters/` (2,157 سطرًا) وفيها Flutter. |
| Verification (بند ١٤) | لا وحدة. التحقق كله في `test/`، وشكل الحكم في `results/check.dart`. |

---

## ٢. الرسم البياني للاعتماديات

274 استيرادًا داخليًا بين ملفات المحرك، و105 ملفات لها استيراد داخلي، و55 ملفًا لا يستورد إلا `dart:` أو حزمة.

### ٢-١. المركز: النموذج هو أكبر مستورد وأكبر مستورَد

| الملف | كم ملفًا يستورده |
| --- | ---: |
| `design/model/building_model.dart` | **15** |
| `results/check.dart` | 12 |
| `results/source_ref.dart` | 11 |
| `design/seismic/seismic_engine.dart` | 8 |
| `input/tools/bar_spacing.dart` | 8 |
| `input/project/project.dart` | 8 |

`building_model.dart` يستورده 15 ملفًا، وهو نفسه يستورد خمسة محركات: `design/foundation/footing_engine.dart`، `design/layout/layout_engine.dart`، `design/loads/beam_loads.dart`، `design/slab/slab_engine.dart`، `design/walls/wall_engine.dart`. أي أن «النموذج» ليس طبقة بيانات، بل عقدة تصميم. هذا سبب الدورات الأربع أدناه.

### ٢-٢. الدورات (المكوّنات المتصلة القوية)

| الدورة | الملفات |
| --- | --- |
| ١ | `input/project/project_store.dart` ↔ `input/project/storage/project_files.dart` ↔ `project_files_io.dart` |
| ٢ | `design/seismic/seismic_engine.dart` ↔ `design/seismic/seismic_detailing.dart` |
| ٣ | `design/loads/beam_loads.dart` ↔ `design/model/building_model.dart` |
| ٤ | `design/walls/wall_engine.dart` ↔ `design/walls/wall_interaction.dart` |

دورة ٣ هي الخطيرة: النموذج يحمل أحمال الكمرات، وأحمال الكمرات تحتاج النموذج.

### ٢-٣. أهم حواف الاعتماد بين المجلدات

| من | إلى | عدد |
| --- | --- | ---: |
| `design/beam` | `input/tools` | 9 |
| `design/slab` | `input/tools` | 9 |
| `design/stair` | `input/tools` | 7 |
| `design/foundation` | `results` | 6 |
| `design/quantities` | `input/materials` | 6 |
| `design/model` | `design/*` (خمسة مجلدات) | 5 |
| `design/beam` | `results` | 4 |
| `design/slab` | `results` | 4 |
| `design/foundation` | `input/project` | 4 |
| `design/foundation` | `design/column` | 3 |
| `design/beam` | `design/slab` | 3 |
| `design/loads` | `design/beam` | 3 |
| `design/misc` | `design/loads` | 3 |
| `design/quantities` | `design/model` | 3 |
| `design/walls` | `input/tools` | 3 |
| `design/wind` | `input/tools` | 3 |

الاتجاه العام سليم: `input/` لا يستورد `design/` ولا سطرًا واحدًا. والقائمة الاستثنائية في `layer_guard_test.dart:22-29` فارغة عن قصد، وأي حافة جديدة تُفشل الاختبار.

### ٢-٤. Flutter داخل المحرك: صفر، لكن الحدود ليست نظيفة

- **صفر ملف** يستورد `package:flutter` أو `dart:ui` (العدّ على 160 ملفًا، ويحرسه `layer_guard_test.dart:55-65`). هذا أفضل ما في الشجرة الحالية، ولا يجوز المساس به عند أي نقل.
- **22 ملف محرك يستورد `package:astruct/l10n/l10n.dart`**، وهو قاموس الواجهة، والقاموس نفسه يستورد من المحرك: `l10n.dart:1-2` يستورد `engine/input/text/language.dart` و`engine/results/punch_state.dart`. أي أن هناك دورة على مستوى المجلدات: `engine → l10n → engine`. الملفات: `aggregate_engine`، `beam_crack`، `corbel_engine`، `deep_beam_engine`، `bearing_engine`، `combined_footing_rigidity`، `fence_pad_engine`، `pile_cap_engine`، `water_section_engine`، `concrete_quantities`، `project_cost`، `quantity_board`، `schedule_engine`، `stair_detailing`، `stair_shear`، `stair_space`، `strut_and_tie_engine`، `wall_engine`، `walls_engine`، `element_fields`، `concrete_modulus`، `source_ref`.
- **اعتماديات منصة داخل المحرك**: `dart:io` في أربعة ملفات (`input/project/project_store.dart`، `input/project/storage/project_files.dart`، `project_files_io.dart`، `input/tools/eval_graph.dart`)، و`dart:html` في `project_files_web.dart:1`، و`package:path_provider` في `project_files_io.dart:4`. أي أن التخزين — وهو عمل منصة لا هندسة — يعيش داخل طبقة المحرك.

---

## ٣. حصر الاختبارات

93 ملفًا تحت `test/engine/`، منها 91 ملف اختبار و2 مساعد. 14,187 سطرًا، و2,479 استدعاء `expect`، منها **1,581 تحمل رقمًا** (معامل `closeTo` أو `moreOrLessEquals` أو ثابتًا عدديًا داخل التوقّع). طريقة التصنيف: قراءة نص التوقّع لا تشغيله؛ اختبار بلا رقم في توقّعه = اختبار وجود أو شكل، لا اختبار قيمة.

| ملف | سطور | expect | برقم | أول ما يؤكده |
| --- | ---: | ---: | ---: | --- |
| `_probe_ffm_test.dart` | 23 | 0 | 0 | probe |
| `aggregate_engine_test.dart` | 476 | 102 | 56 | a 20 mm aggregate in a 250 mm beam with 45 mm clear spacing passes |
| `bar_grid_test.dart` | 93 | 21 | 18 | there are two grids, and they are the two the app uses |
| `beam_crack_test.dart` | 134 | 36 | 14 | computed |
| `beam_crack_wiring_test.dart` | 96 | 20 | 9 | a beam design carries a crack row, computed on its own section |
| `beam_deflection_test.dart` | 164 | 29 | 19 | the section, Eq 4-71 and the cracked analysis |
| `beam_doubly_test.dart` | 303 | 84 | 57 | Table 4-1 and 4-2 print the limit c/d per grade |
| `beam_section_found_test.dart` | 40 | 7 | 4 | a designed beam has a section, and the property says so |
| `beam_self_weight_test.dart` | 168 | 27 | 19 | a line with a design weighs its own section |
| `beam_supports_test.dart` | 306 | 34 | 27 | the full grid keeps its numbers |
| `bearing_engine_test.dart` | 126 | 17 | 13 | the confinement factor, item 1 of 4-2-4-1 |
| `check_optional_fields_test.dart` | 251 | 53 | 15 | the row the model took before still builds and still prints |
| `check_shape_test.dart` | 65 | 16 | 14 | a floor reads 1.0 at the limit and above 1.0 when it is short |
| `circular_column_test.dart` | 244 | 39 | 28 | a full circle is the whole area with no centroid offset |
| `clause_promise_inventory.dart` | 312 | 0 | 0 | — |
| `clause_promises_test.dart` | 83 | 5 | 3 | every clause-citing note is tracked |
| `clause_register_guard_test.dart` | 254 | 3 | 1 | every clause the code cites is registered, read, or on the drift list |
| `column_effective_length_test.dart` | 147 | 42 | 25 | table 6-1, braced buildings, nine cells |
| `column_min_eccentricity_test.dart` | 83 | 8 | 8 | 0.05 of the side, with 20 mm under it |
| `column_min_steel_test.dart` | 50 | 5 | 4 | a lightly loaded column takes the minimum, not its calculation |
| `column_settle_test.dart` | 89 | 18 | 5 | a column that needs two passes settles, and says how many it took |
| `column_slenderness_cap_test.dart` | 115 | 27 | 19 | table 6-7 draws the line: 15 braced, 10 unbraced |
| `combination_engine_closed_form_test.dart` | 267 | 50 | 45 | the twelve equations, on a complete set of cases |
| `combined_footing_rigidity_test.dart` | 175 | 22 | 22 | the relative stiffness, Eq [6-60a] |
| `combined_footing_spacing_test.dart` | 61 | 7 | 7 | the outer bars stand on the cover, on both sides |
| `corbel_engine_test.dart` | 231 | 40 | 28 | the geometry of item 1 |
| `cover_fire_test.dart` | 115 | 28 | 21 | two hours asks 30 mm of siliceous and 25 of the other two |
| `deep_beam_engine_test.dart` | 243 | 37 | 31 | whether it is deep, 4-2-2-7-1-أ |
| `element_fields_test.dart` | 238 | 65 | 17 | the field itself |
| `fence_pad_engine_test.dart` | 127 | 31 | 27 | the pressure, q = N/(B L) +/- 6 M/(B L^2) |
| `flat_slab_closed_form_test.dart` | 326 | 53 | 42 | table 6-3, the minimum thickness divisor |
| `floor_bands_test.dart` | 388 | 75 | 69 | the bands are the openings\ |
| `footing_anchorage_is_not_thickness_test.dart` | 139 | 14 | 9 | the thickness is the one 6-7-1 asks for, not the dowel length |
| `footing_band_count_test.dart` | 65 | 8 | 7 | the band count is the count its own spacing gives on its own width |
| `footing_family_test.dart` | 124 | 27 | 19 | a footing with no project entered refuses by name, not on zeros |
| `footing_from_columns_test.dart` | 153 | 31 | 7 | a designed column gives a footing on its own base load |
| `footing_skipped_test.dart` | 71 | 15 | 3 | a refused column design is recorded, not returned as an empty set |
| `frame3_share_test.dart` | 73 | 16 | 1 | a shared reduction answers exactly as its own does |
| `geotech_engine_closed_form_test.dart` | 248 | 37 | 24 | pile capacity, bored cast in situ, 600 mm, 12 m |
| `input_seam_test.dart` | 33 | 8 | 0 | an input nobody handed in carries no values and names what it lacks |
| `l10n_key_guard_test.dart` | 94 | 2 | 1 | every literal tr() key is in the dictionary |
| `layer_guard_test.dart` | 83 | 2 | 0 | nothing in the engine tree draws |
| `line_solver_closed_form_test.dart` | 265 | 39 | 38 | a simply supported beam |
| `min_steel_agreement_test.dart` | 44 | 1 | 0 | the beam and the panelled beam read the same minimum |
| `model_footings_test.dart` | 88 | 21 | 7 | a footing with a column is placed at that column |
| `outcome_test.dart` | 135 | 21 | 4 | a settled outcome carries the design |
| `panelled_beams_test.dart` | 778 | 167 | 136 | the shares are Grashoff at g = 1.143, as the lecture prints |
| `project_store_test.dart` | 86 | 13 | 7 | a project is written, listed and read back with its values |
| `punching_circular_test.dart` | 137 | 24 | 16 | the round column, which the workbook does not have |
| `quantities/mix_design_test.dart` | 95 | 22 | 17 | the mean strength and the w/c come out of the two tables |
| `quantities/quantity_board_test.dart` | 300 | 38 | 18 | the concrete measure |
| `quantities/wall_and_takeoff_test.dart` | 190 | 34 | 34 | the wall rows come out of the geometry |
| `ribbed_slab_closed_form_test.dart` | 245 | 53 | 39 | the α/β branch of 6-2-2-3, and the case the code does not print |
| `section_properties_test.dart` | 98 | 15 | 15 | the T of the reference tab |
| `seismic_engine_closed_form_test.dart` | 247 | 49 | 39 | the period, annex (8-b) |
| `seismic_pointers_test.dart` | 70 | 2 | 0 | every pointer names a symbol that exists |
| `slab_boundary_test.dart` | 105 | 24 | 13 | a panel at exactly twice its short span is two-way |
| `slab_deflection_verdict_test.dart` | 93 | 16 | 2 | an exempt panel is exempt, and it is not a pass |
| `slab_long_direction_limit_test.dart` | 75 | 12 | 8 | 140 / 20 / 10: the long direction limit is 16.6 per cent lower |
| `slab_min_steel_test.dart` | 223 | 29 | 28 | the deformed-bar floor is 0.15% at fcu 30 and 0.18% at fcu 40 |
| `slab_schedule_refusal_test.dart` | 97 | 22 | 12 | a panel that can be reinforced takes four bar rows |
| `slab_self_weight_test.dart` | 111 | 19 | 8 | a solid slab |
| `slab_top_mesh_test.dart` | 35 | 13 | 8 | بند ٩ ص.٦-٧: the 160 mm threshold, the 20 % share and the 5 φ8 floor |
| `stair_arabic_isolation_guard_test.dart` | 39 | 2 | 0 | ltrRefs isolates a Latin run, so a unit stays with its number |
| `stair_arabic_no_english_test.dart` | 70 | 2 | 0 | the space solver says it in Arabic, all of it |
| `stair_crack_section_test.dart` | 82 | 12 | 5 | no section: the row names the section, not a width |
| `stair_cut_line_test.dart` | 147 | 14 | 8 | every printed cut line adds up to the total it prints |
| `stair_deflection_calc_test.dart` | 140 | 18 | 8 | no sustained share: the calculation is refused by name |
| `stair_deflection_table_test.dart` | 152 | 23 | 13 | the ratio is span over total depth, and the table number is its limit |
| `stair_deflection_verdict_test.dart` | 89 | 16 | 8 | a waist at the minimum is EXEMPT, and the row says why |
| `stair_detailing_test.dart` | 406 | 94 | 41 | the marks a stair is built from |
| `stair_distribution_count_test.dart` | 74 | 3 | 2 | the distribution mark gives at least five bars a metre |
| `stair_engine_test.dart` | 209 | 56 | 46 | the sheet case: every cell the engine answers |
| `stair_grade_test.dart` | 33 | 7 | 1 | a stair built without a steel grade gets none, not 400 |
| `stair_kink_test.dart` | 66 | 10 | 2 | no mark is bent at the top kink |
| `stair_lap_stagger_test.dart` | 99 | 18 | 9 | the rule: centres at least 1.3 laps apart |
| `stair_ld_governs_test.dart` | 58 | 9 | 8 | at fcu 30 the floor of 40 phi governs, and the row names it |
| `stair_no_default_in_check_test.dart` | 69 | 5 | 3 | no check decides on a default number |
| `stair_project_test_support.dart` | 9 | 0 | 0 | — |
| `stair_review_fixes_test.dart` | 161 | 23 | 7 | the spacing rounds down, and the provided area is the steel placed |
| `stair_rows_language_test.dart` | 148 | 3 | 0 | no row carries an Arabic letter on the English screen |
| `stair_selfweight_test.dart` | 40 | 2 | 1 | the flight weighs t/cos + R/2, and that is heavier than t + 70 |
| `stair_shear_test.dart` | 193 | 33 | 13 | the equation is Eq [4-29] on printed 4-19 |
| `stair_space_test.dart` | 240 | 56 | 34 | the riser and going limits, at the boundary |
| `stair_storey_height_source_test.dart` | 69 | 14 | 4 | the stair prints the building project storey height |
| `strut_and_tie_engine_test.dart` | 336 | 67 | 56 | the concrete stresses, Eq [6-71] and Eq [6-74] |
| `tank_wall_min_ratio_test.dart` | 29 | 7 | 6 | the two printed ends |
| `verdict_marks_test.dart` | 59 | 12 | 8 | the seven verdicts have seven distinct marks |
| `wall_bars_test.dart` | 318 | 71 | 44 | the diameter and the spacing come from the area |
| `wall_checks_test.dart` | 133 | 23 | 2 | every row is a check with a state and a source |
| `wall_family_test.dart` | 195 | 40 | 31 | the slenderness chain is the clause arithmetic |
| `wall_steps_unique_test.dart` | 64 | 5 | 1 | no step key is printed twice |
| `water_section_engine_test.dart` | 160 | 39 | 33 | the eta table of (4-16), p.4-75 |



### ٣-١. المحركات التي لا يمسك رقمها اختبار

**73 ملفًا** من 160 لا يستورده أي اختبار مباشرة. منها **31** يُحمَّل عبر محرك آخر مُختبَر (فيُجمَّع معه، لكن لا توقّع يقيس خرجه هو)، و**42** لا يصل إليها أي اختبار فيه رقم ولو بالوراثة. وهذه الأخيرة هي القائمة التي تُقرأ كإنذار، لأن فيها أكبر الملفات وأكثرها خطورة إن أخطأت:

| الملف | سطور |
| --- | ---: |
| `design/wind/wind_special.dart` | 1,461 |
| `input/tools/wind_tables.dart` | 1,287 |
| `design/frame/portal_frame_engine.dart` | 1,075 |
| `design/wind/wind_engine.dart` | 895 |
| `design/frame/frame_joint_checks.dart` | 635 |
| `design/frame/beam_solver.dart` | 573 |
| `design/column/column_seismic_detail.dart` | 540 |
| `input/tools/column_reference.dart` | 428 |
| `design/wind/wind_gates.dart` | 370 |
| `design/frame/truss_solver.dart` | 369 |
| `design/analysis/line_envelope.dart` | 296 |
| `design/analysis/line_shapes.dart` | 295 |
| `design/analysis/closed_form.dart` | 288 |
| `input/tools/eval_value.dart` | 268 |

وباقي القائمة الثمانية والثلاثين في الملحق أ.

**ثلاث ملاحظات تُقال صريحة:**

1. **الرياح هي ما لم يُقابَل على رقم**، وهي التي تحدد `W` في التوليفات: `wind_engine` و`wind_special` و`wind_gates` و`wind_tables` لا يمسك رقمًا منها اختبار. (`combination_engine` نفسه بقى له ٢١ توقّعًا.)
2. **الزلازل والرياح بلا اختبار**، وهما الكود الثاني (ECP 201) لا الأول، فلا اختبار ٢٠٣ يحميهما.
3. **لا اختبار انحدار واحد على مستوى المشروع**: لا ملف يبني مشروعًا كاملًا ويقارن مجموع حديده أو كميته برقم مثبَّت. `test/engine/quantities/quantity_board_test.dart` يختبر أجزاءً، لا مشروعًا مرجعيًا واحدًا.

---

## ٤. الحدود: أين ينتهي المحرك وتبدأ الشاشة

الحد المعلن نظيف من جهة Flutter: صفر استيراد. لكن الحد الذي يريده البرومت (بند ١٢: Models وValidation وCalculations وResults لكل محرك) ليس حد رسم فقط، بل حد **معرفة**: هل يعرف المحرك كلمة عربية تُطبع؟ وهل يعرف صف جدول تقرير؟

### ٤-١. ملفات تعبر الحد فعليًا اليوم

| الملف | ما يفعله من الحساب | ما يفعله من العرض | الحكم |
| --- | --- | --- | --- |
| `design/stair/stair_detailing.dart` (3,101) | علامات حديد وأطوال قطع وفحوص | نصوص عربية وإنجليزية لكل صف، ويستورد `l10n` | يعبر الحد |
| `design/quantities/quantity_board.dart` (419) | تجميع كميات | يبني صفوف جدول التقرير بعناوينها | يعبر الحد |
| `design/schedule/schedule_engine.dart` (383) | جدول تسليح من التصاميم | نص كل صف | يعبر الحد |
| `design/walls/wall_engine.dart` (1,378) | تصميم كامل | يستورد `l10n` وينتج جملًا | يعبر الحد |
| `design/aggregate/aggregate_engine.dart` (1,244) | حدود الركام | `AggregateMemberText` نص لكل حالة | يعبر الحد |
| `results/check_text.dart` (90) | لا حساب | كل النص المعروض | عرض خالص داخل المحرك |
| `results/pending_clauses_mark.dart` (22) | لا حساب | تعليم رقم البند بنجمة | عرض خالص داخل المحرك |

هذه ليست عيوبًا تُدان، لكنها تعني أن **استخراج محرك كود مستقل (البند ٥) لا يمكن أن يكون ميكانيكيًا** وهو يمر بملفات تصوغ الجملة نفسها.

### ٤-٢. حساب هندسي يعيش خارج المحرك

| الملف | سطور | ما فيه |
| --- | ---: | --- |
| `lib/dxf/dxf_document.dart` | 1,847 | كاتب DXF بـDart خالص: AC1021، وحدات مم، طبقات، أبعاد حقيقية |
| `lib/dxf/slab_dxf.dart` | 197 | رسم ورشة البلاطة من تصميمها: الأرقام من المحرك والهندسة هنا |
| `lib/report/slab_report.dart` | 522 | تقرير البلاطة: أي رقم يُطبع وبأي ترتيب |
| `lib/report/report_shell.dart` | 961 | هيكل التقرير والصفحات |
| `lib/report/doc_l10n.dart` | 1,369 | قاموس نصوص التقارير |
| `lib/plan_editor/plan_geometry.dart` | 345 | هندسة المسقط: نقاط وقطاعات وتقاطعات، Dart خالص وقابل للاختبار |
| `lib/painters/*_painter.dart` | 2,157 | تحويل إحداثيات ورسم. والرسّامون لا يحسبون أرقام التصميم، وهذا مكتوب صريحًا في `lib/painters/joint_detail_painter.dart:1-8` |

الحد الحقيقي اليوم: **المحرك يحسب، و`lib/` يرسم ويطبع.** والاستثناءات هي التي ستُحرَّك في الشجرة الهدف: `dxf` و`report` و`plan_geometry` حسابٌ لا واجهة، ومكانها داخل المحرك أو في وحدات تحته.

### ٤-٣. ما لا يعبر الحد ولا يجوز أن يعبره

`lib/painters/` و`lib/widgets/` و`lib/screens/` فيها `package:flutter`، فلا يمكن أن تدخل `lib/engine/` ما دام `layer_guard_test.dart` قائمًا. وأي شجرة تضع `visualization/` تحت `engine/` يجب أن تحلّ هذه المعارضة أولًا (انظر ٥-٣).

---

## ٥. الشجرة الهدف: من أين إلى أين

شجرة البند ١٢ كما كتبها: `lib/engine/{analysis,fem,section,materials,concrete,steel,foundations,stairs,detailing,drawing,visualization,reporting,verification,codes/ecp203_2025}`.

### ٥-١. القواعد التي بُني عليها الجدول

1. **لا حذف ولا إعادة كتابة**: كل ملف موجود له مسار هدف أو يبقى. (قاعدة المستخدم: «ضعيف متمسحش».)
2. **لا نقل لملف يستورد Flutter إلى داخل `engine/`**، لأن الحارس يفشل.
3. **المجلدات التي لا مقابل لها في شجرته تُبقى وتُوثَّق**: `engine/input/` و`engine/model/`. البرومت يقول «نظّم إلى وحدات مستقلة» ولا يمنع وحدة زائدة، والحذف أسوأ من الزيادة.
4. **`codes/ecp203_2025/` لا يستقبل كود ECP 201 — وهذا محسوم.** الزلازل والرياح تُنفِّذ ECP 201 (2012)، والبرومت نفسه يمنع خلط كودين (البند ٥، قاعدة ١). فحُسم في مراجعة المرحلة ١ (٢٨ ديسمبر ٢٠٢٦) أن يأخذا `engine/codes/ecp201_2012/` **شقيقة** لـ`ecp203_2025`: الاثنان كود مصري، والقاعدة أن محرك ٢٠٣ لا يحتوي حرفًا ليس من ٢٠٣. ولا يُنقل شيء من جداول ٢٠١ إلى ٢٠٣ ولا العكس.
5. **`results/` ← `verification/`**، لأن شكل الحكم والاستشهاد هو أول ما يحتاجه بند التحقق (١٤)، ولا مكان آخر له في شجرته.

### ٥-٢. الجدول الكامل: 160 ملفًا

| المسار الحالي | المسار الهدف | الإجراء |
| --- | --- | --- |
| `design/aggregate/aggregate_engine.dart` | `engine/materials/aggregate/ + engine/codes/ecp203_2025/aggregate/` | تقسيم |
| `design/analysis/closed_form.dart` | `engine/analysis/` | نقل |
| `design/analysis/free_shape.dart` | `engine/analysis/` | نقل |
| `design/analysis/line_envelope.dart` | `engine/analysis/` | نقل |
| `design/analysis/line_shapes.dart` | `engine/analysis/` | نقل |
| `design/analysis/line_solver.dart` | `engine/analysis/` | نقل |
| `design/beam/beam_crack.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/beam_deflection.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/beam_design.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/beam_engine.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/beam_interaction.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/beam_patterns.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/continuous_beam.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/corbel_engine.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/deep_beam_engine.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/doubly_reinforced.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/moment_redistribution.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/panelled_beams.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/panelled_math.dart` | `engine/concrete/beam/` | نقل |
| `design/beam/section_properties.dart` | `engine/section/` | نقل |
| `design/column/circular_column.dart` | `engine/concrete/column/` | نقل |
| `design/column/column_biaxial_check.dart` | `engine/section/` | نقل |
| `design/column/column_engine.dart` | `engine/concrete/column/` | نقل |
| `design/column/column_seismic_detail.dart` | `engine/concrete/column/` | نقل |
| `design/column/effective_length.dart` | `engine/concrete/column/` | نقل |
| `design/foundation/bearing_engine.dart` | `engine/foundations/` | نقل |
| `design/foundation/combined_footing_engine.dart` | `engine/foundations/` | نقل |
| `design/foundation/combined_footing_rigidity.dart` | `engine/foundations/` | نقل |
| `design/foundation/fence_pad_engine.dart` | `engine/foundations/` | نقل |
| `design/foundation/footing_engine.dart` | `engine/foundations/` | نقل |
| `design/foundation/footing_from_columns.dart` | `engine/foundations/` | نقل |
| `design/foundation/pile_cap_engine.dart` | `engine/foundations/` | نقل |
| `design/frame/beam_model.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/beam_solver.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/frame3d.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/frame_envelope.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/frame_joint_checks.dart` | `engine/concrete/joints/` | نقل |
| `design/frame/frame_solver.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/influence_line.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/joint_design.dart` | `engine/concrete/joints/` | نقل |
| `design/frame/joint_shear.dart` | `engine/concrete/joints/` | نقل |
| `design/frame/load_cases.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/load_path.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/load_train.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/member_graph.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/portal_frame_engine.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/seismic_frame_geometry.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/truss_model.dart` | `engine/analysis/frame/` | نقل |
| `design/frame/truss_solver.dart` | `engine/analysis/frame/` | نقل |
| `design/geotech/geotech_engine.dart` | `engine/foundations/geotech/` | نقل |
| `design/layout/layout_engine.dart` | `engine/analysis/layout/ + engine/codes/ecp203_2025/limits/` | تقسيم |
| `design/loads/beam_loads.dart` | `engine/analysis/loads/` | نقل |
| `design/loads/combination_engine.dart` | `engine/codes/ecp203_2025/combinations/ + engine/analysis/combinations/` | تقسيم |
| `design/loads/loads_engine.dart` | `engine/analysis/loads/` | نقل |
| `design/misc/column_interaction.dart` | `engine/section/` | نقل |
| `design/misc/frame3_for_model.dart` | `engine/analysis/frame/` | نقل |
| `design/misc/frame_loads.dart` | `engine/analysis/frame/` | نقل |
| `design/misc/line_frame.dart` | `engine/analysis/frame/` | نقل |
| `design/misc/water_section_engine.dart` | `engine/concrete/water/` | نقل |
| `design/model/building_model.dart` | `engine/model/` | لا يتغير |
| `design/model/model_footings.dart` | `engine/model/` | لا يتغير |
| `design/model/model_walls.dart` | `engine/model/` | لا يتغير |
| `design/punching/punching_engine.dart` | `engine/concrete/punching/` | نقل |
| `design/quantities/concrete_quantities.dart` | `engine/reporting/quantities/` | نقل |
| `design/quantities/material_takeoff.dart` | `engine/reporting/quantities/` | نقل |
| `design/quantities/mix_design.dart` | `engine/reporting/quantities/` | نقل |
| `design/quantities/project_cost.dart` | `engine/reporting/quantities/` | نقل |
| `design/quantities/project_materials.dart` | `engine/reporting/quantities/` | نقل |
| `design/quantities/quantity_board.dart` | `engine/reporting/quantities/` | نقل |
| `design/quantities/wall_quantities.dart` | `engine/reporting/quantities/` | نقل |
| `design/schedule/schedule_engine.dart` | `engine/detailing/schedule/` | نقل |
| `design/seismic/seismic_detailing.dart` | `engine/codes/ecp203_2025/seismic/` | نقل |
| `design/seismic/seismic_engine.dart` | `engine/analysis/seismic/ + engine/codes/ecp201_2012/seismic/` | تقسيم |
| `design/slab/flat_slab.dart` | `engine/concrete/slab/` | نقل |
| `design/slab/ribbed_slab.dart` | `engine/concrete/slab/` | نقل |
| `design/slab/slab_deflection.dart` | `engine/concrete/slab/` | نقل |
| `design/slab/slab_engine.dart` | `engine/concrete/slab/` | نقل |
| `design/slab/slab_load_distribution.dart` | `engine/concrete/slab/` | نقل |
| `design/slab/slab_panel_continuity.dart` | `engine/concrete/slab/` | نقل |
| `design/slab/slab_schedule.dart` | `engine/detailing/schedule/` | نقل |
| `design/slab/slab_self_weight.dart` | `engine/concrete/slab/` | نقل |
| `design/slab/slab_thickness_path.dart` | `engine/concrete/slab/` | نقل |
| `design/slab/slab_top_mesh.dart` | `engine/concrete/slab/` | نقل |
| `design/slab/slab_two_way.dart` | `engine/concrete/slab/` | نقل |
| `design/stair/stair_bars.dart` | `engine/stairs/` | نقل |
| `design/stair/stair_deflection.dart` | `engine/stairs/` | نقل |
| `design/stair/stair_detailing.dart` | `engine/stairs/detailing/` | تقسيم |
| `design/stair/stair_engine.dart` | `engine/stairs/` | نقل |
| `design/stair/stair_shear.dart` | `engine/stairs/` | نقل |
| `design/stair/stair_space.dart` | `engine/stairs/` | نقل |
| `design/strut_and_tie/strut_and_tie_engine.dart` | `engine/concrete/strut_and_tie/` | نقل |
| `design/torsion/torsion_engine.dart` | `engine/concrete/torsion/` | نقل |
| `design/torsion/torsion_input.dart` | `engine/concrete/torsion/` | نقل |
| `design/walls/wall_bars.dart` | `engine/concrete/walls/` | نقل |
| `design/walls/wall_engine.dart` | `engine/concrete/walls/` | نقل |
| `design/walls/wall_interaction.dart` | `engine/concrete/walls/` | نقل |
| `design/walls/walls_engine.dart` | `engine/concrete/walls/` | نقل |
| `design/wind/wind_engine.dart` | `engine/analysis/wind/ + engine/codes/ecp201_2012/wind/` | تقسيم |
| `design/wind/wind_gates.dart` | `engine/analysis/wind/` | نقل |
| `design/wind/wind_special.dart` | `engine/codes/ecp201_2012/wind/` | نقل |
| `input/covers/cover_inputs.dart` | `engine/input/covers/ + engine/codes/ecp203_2025/covers/` | تقسيم |
| `input/covers/stair_cover.dart` | `engine/input/` | لا يتغير |
| `input/loads/load_model.dart` | `engine/input/loads` | لا يتغير |
| `input/loads/loads_inputs.dart` | `engine/input/loads` | لا يتغير |
| `input/materials/material_inputs.dart` | `engine/materials/` | نقل |
| `input/materials/material_tables.dart` | `engine/materials/` | نقل |
| `input/materials/mix_inputs.dart` | `engine/materials/` | نقل |
| `input/project/case_contract.dart` | `engine/input/project` | لا يتغير |
| `input/project/climate_project.dart` | `engine/input/project` | لا يتغير |
| `input/project/combined_footing_input.dart` | `engine/input/project` | لا يتغير |
| `input/project/combined_footing_project.dart` | `engine/input/project` | لا يتغير |
| `input/project/element_fields.dart` | `engine/input/project` | لا يتغير |
| `input/project/plan_topology.dart` | `engine/input/project` | لا يتغير |
| `input/project/project.dart` | `engine/input/project` | لا يتغير |
| `input/project/project_inputs.dart` | `engine/input/project` | لا يتغير |
| `input/project/project_store.dart` | `engine/input/project` | لا يتغير |
| `input/project/seismic_inputs.dart` | `engine/input/project` | لا يتغير |
| `input/project/seismic_project.dart` | `engine/input/project` | لا يتغير |
| `input/project/site_geometry.dart` | `engine/input/project` | لا يتغير |
| `input/project/storage/project_files.dart` | `engine/input/project/storage` | لا يتغير |
| `input/project/storage/project_files_io.dart` | `engine/input/project/storage` | لا يتغير |
| `input/project/storage/project_files_web.dart` | `engine/input/project/storage` | لا يتغير |
| `input/project/wind_inputs.dart` | `engine/input/project` | لا يتغير |
| `input/project/wind_project.dart` | `engine/input/project` | لا يتغير |
| `input/text/language.dart` | `engine/input/text` | لا يتغير |
| `input/tools/aggregate_iso_geometry.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/bar_schedule.dart` | `engine/detailing/` | نقل |
| `input/tools/bar_spacing.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/clear_spacing.dart` | `engine/codes/ecp203_2025/detailing/` | نقل |
| `input/tools/column_reference.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/column_sections.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/concrete_modulus.dart` | `engine/codes/ecp203_2025/materials/` | نقل |
| `input/tools/concrete_strength.dart` | `engine/codes/ecp203_2025/materials/` | نقل |
| `input/tools/crack_width.dart` | `engine/codes/ecp203_2025/crack/` | نقل |
| `input/tools/development_length.dart` | `engine/codes/ecp203_2025/development/` | نقل |
| `input/tools/drawing_units.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/ec_modulus.dart` | `engine/codes/ecp203_2025/materials/` | نقل |
| `input/tools/eq_node.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/eval_graph.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/eval_value.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/flange_width.dart` | `engine/codes/ecp203_2025/flange/` | نقل |
| `input/tools/k_limits.dart` | `engine/codes/ecp203_2025/flexure/` | نقل |
| `input/tools/ld_code.dart` | `engine/codes/ecp203_2025/development/` | نقل |
| `input/tools/ld_rule.dart` | `engine/codes/ecp203_2025/development/` | نقل |
| `input/tools/number_input.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/outcome.dart` | `engine/input/tools/` | لا يتغير |
| `input/tools/seismic_zones.dart` | `engine/codes/ecp201_2012/seismic/` | نقل |
| `input/tools/slab_ribbed_two_way_tables.dart` | `engine/codes/ecp203_2025/slabs/` | نقل |
| `input/tools/slab_two_way_tables.dart` | `engine/codes/ecp203_2025/slabs/` | نقل |
| `input/tools/spacing_requirement.dart` | `engine/codes/ecp203_2025/detailing/` | نقل |
| `input/tools/stirrup_detail.dart` | `engine/detailing/` | نقل |
| `input/tools/wind_tables.dart` | `engine/codes/ecp201_2012/wind/` | نقل |
| `results/check.dart` | `engine/verification/` | نقل |
| `results/check_text.dart` | `engine/verification/` | نقل |
| `results/pending_clauses.dart` | `engine/verification/` | نقل |
| `results/pending_clauses_mark.dart` | `engine/verification/` | نقل |
| `results/punch_state.dart` | `engine/verification/` | نقل |
| `results/site_test.dart` | `engine/verification/` | نقل |
| `results/slab_thickness_verdict.dart` | `engine/verification/` | نقل |
| `results/source_ref.dart` | `engine/verification/` | نقل |

### ٥-٣. المجلدات الجديدة، وما يُملأ منها

| المجلد | اليوم | أول ما يدخله |
| --- | --- | --- |
| `engine/fem/` | غير موجود | لا شيء قبل كتابة عنصر لوح أو غلاف بصياغته الرياضية واختباره، والبرومت نفسه يشترط ألا يُدَّعى عنصر قبل تحققه (بند ٤) |
| `engine/section/` | غير موجود | `section_properties.dart` و`column_biaxial_check.dart` و`column_interaction.dart` (نقل)، ثم مقاطع I وقناة ودائرية ومركّبة جديدة |
| `engine/steel/` | غير موجود | لا شيء: وحدة الحديد أُزيلت بقرار، والبرومت يطلب كودًا مرجعيًا قبل أي فحص (بند ٦) |
| `engine/drawing/` | غير موجود | `lib/dxf/dxf_document.dart` و`slab_dxf.dart` (نقل من `lib/`، وكلاهما بلا Flutter)، ثم رسّامو العناصر |
| `engine/visualization/` | غير موجود | **معارضة**: الرسّامون فيها Flutter. الحل: `visualization/` تحمل هندسة العرض كبيانات Dart خالصة، و`lib/painters/` ترسمها |
| `engine/reporting/` | غير موجود | `design/quantities/*` (نقل) و`lib/report/*` (نقل ما هو Dart خالص) |
| `engine/verification/` | غير موجود | `results/*` (نقل) وحاضنة الاختبارات المرجعية |
| `engine/codes/ecp203_2025/` | غير موجود | قواعد البند ٦ أدناه، ملفًا ملفًا |
| `engine/codes/ecp201_2012/` | غير موجود في البرومت، ومحسوم في المراجعة | الزلازل والرياح وجداولهما: `seismic_engine`، `wind_engine`، `wind_special`، `wind_tables`، `seismic_zones` |

---

## ٦. حدّ ECP 203/2025: ما هو قاعدة كود وما هو رياضيات

هذا هو الجزء الذي سيتبعه أي استخراج لاحق، فالتفصيل مقصود.

### ٦-١. التصنيف موجود في نوع، لكنه غير مستعمل

`results/source_ref.dart:21-62` يعرّف تسع حالات معرفة لكل رقم: `code`، `code201`، `codeUnverified`، `book`، `workbook`، `entered`، `method`، `office`، `unaccounted`. هذه بالضبط الفئات التي يحتاجها فصل الكود عن الرياضيات: كل رقم `code` أو `code201` هو قاعدة كود مكانها `codes/`، و`method` رياضيات تبقى، و`workbook` و`office` و`entered` ليست كودًا ولا تُنسب إليه.

**لكن الاستعمال 44 مرة فقط في 68 ألف سطر**، ومركّز في ثمانية ملفات:

| الملف | مرات `SourceRef.code` أو `code201` |
| --- | ---: |
| `design/walls/wall_engine.dart` | 17 |
| `design/strut_and_tie/strut_and_tie_engine.dart` | 6 |
| `design/misc/water_section_engine.dart` | 5 |
| `design/beam/corbel_engine.dart` | 5 |
| `design/beam/deep_beam_engine.dart` | 4 |
| `design/foundation/combined_footing_rigidity.dart` | 3 |
| `design/slab/flat_slab.dart` | 1 |
| `design/foundation/bearing_engine.dart` | 1 |

أي أن **البنود في الأغلب تعليقات لا أنواع**. الخطوة صفر في أي استخراج: تمرير كل رقم كودي عبر `SourceRef` أولًا، لأن الاستخراج بلا تعليم بنيوي هو نقل نصوص وتعليقات.

### ٦-٢. القواعد الكودية المرصودة، ملفًا ورمزًا

العمود الأخير هو الحكم: **قاعدة كود** (تنتقل إلى `codes/`)، **رياضيات** (تبقى)، **خلية مصنف** (تبقى في المحرك أو تُعلَّم `workbook`، ولا تُنسب للكود).

**الكمرات**

| الملف | الرمز أو السطر | ما هو | الحكم |
| --- | --- | --- | --- |
| `beam_engine.dart` | `qUmax` س.1104 | `min(0.70√(fcu/1.5), 4.4)` — معادلة ٤-٢٧ | قاعدة كود |
| `beam_engine.dart` | س.917 | `q > 0.16√(fcu/γc)` فـ`0.12√` وإلا `0.16√` — معادلتا ٤-٢٩ و٤-٣٠ | قاعدة كود |
| `beam_engine.dart` | `limitFirst` س.66 | `MIN(40b, 200b²/d)` و`MIN(20b, 80b²/d)` — بند ٦-٣-١-٧ | قاعدة كود |
| `beam_engine.dart` | س.962 | 0.003 من شفة البلاطة — بند ٦-٣-١-٩ (٢) | قاعدة كود |
| `beam_engine.dart` | س.1028-1029 | كانات جانبية كل 300 مم للعمق فوق 600 — بند ٦-٣-١-٩ (٥)(٦) | قاعدة كود |
| `beam_engine.dart` | `fyd` س.866، `fyds` س.1211 | `fy / 1.15` — γs من معادلة ٣-١٥-ب | قاعدة كود |
| `beam_design.dart` | س.495 | أربعة أفرع للكانة عند عرض 400 مم — بند ٤-٢-٢-١-٦-ب | قاعدة كود |
| `doubly_reinforced.dart` | جدول c/d لكل درجة | جدولا ٤-١ و٤-٢ | قاعدة كود |
| `deep_beam_engine.dart` | `kDeepBeamRatioSimplySupported` س.25، `kDeepBeamRatioContinuous` س.26 | 1.25 و2.5 — ٤-٢-٢-٧-١-أ | قاعدة كود |
| `deep_beam_engine.dart` | `kDeepBeamMinRatioMild` س.30، `kDeepBeamMinRatioHigh` س.31، `kDeepBeamMaxSpacingMm` س.32 | 0.0030 و0.0025 و200 — ٤-٢-٢-٧-١-ك | قاعدة كود |
| `deep_beam_engine.dart` | س.36 و55 و56 | معاملات δ — معادلة ٤-٥٦-ب و٤-٥٦-ي | قاعدة كود |
| `deep_beam_engine.dart` | س.153 و158 | `0.30√` و`0.23√` — معادلتا ٤-٥٦-د و٤-٥٦-هـ | قاعدة كود |
| `corbel_engine.dart` | `FrictionSurface` س.52-54 | 1.20 و0.80 و0.50 — ٤-٢-٢-٤ ص.٤-٣٣ | قاعدة كود |
| `corbel_engine.dart` | س.172، س.199، س.203 | `0.20 Q_u` و`A_h = 0.50(A_s−A_n)` و`0.03 f_cu/f_y` — ٤-٢-٢-٤ ومعادلة ٤-٥٣ | قاعدة كود |
| `panelled_beams.dart` | س.355-357 | `16t_s+b` و`b+L/5` — معادلة ٦-٢٧-أ | قاعدة كود |
| `panelled_beams.dart` | س.676-677 | `0.225√f_cu/f_y` و`1.1/f_y` — معادلة ٤-٩ | قاعدة كود |
| `moment_redistribution.dart` | الملف كله | جدول ٤-٢ | قاعدة كود |
| `section_properties.dart` | الملف كله | مساحة ومركز وعزم قصور | **رياضيات** |
| `panelled_math.dart` | الملف كله | حساب حد أدنى | **رياضيات** |
| `continuous_beam.dart` | الملف كله | معادلة الثلاث عزوم | **رياضيات** |
| `beam_patterns.dart` | الملف كله | تحميل البحور لأقصى عزم | **رياضيات** |

**الأعمدة**

| الملف | الرمز أو السطر | ما هو | الحكم |
| --- | --- | --- | --- |
| `column_engine.dart` | س.187-188 | `momentInterior=1.10` و`momentEdge=1.25` — بند ٦-٨-٢-٢-٣ | قاعدة كود |
| `column_engine.dart` | س.589 | `min(2 s0, 200)` — بند ٦-٨-٢-٢-٣ | قاعدة كود |
| `column_engine.dart` | س.1523 | 500 مم للمنطقة الحرجة في العمود الزلزالي — بند ٦-٨-٢ ص.٦-٨٠ | قاعدة كود |
| `column_engine.dart` | `rhoTrial` س.162 | 0.012، قريب من حد ١٫٢٪ لبند ٦-٤-٧ | قاعدة كود، يحتاج تأكيدًا |
| `effective_length.dart` | جدول ٦-١ | بند ٦-٤-٥-١ | قاعدة كود |
| `column_interaction.dart` | س.573-577 | 1.20 و1.25 و1.30 و1.40 — معادلة ٦-٤٧ | قاعدة كود |
| `column_interaction.dart` | س.716 | معامل 4.0 للعمود الداخلي — بند ٦-٤-٧-ب | قاعدة كود |
| `column_biaxial_check.dart` | الملف كله | اتساق انفعالات | **رياضيات** |
| `circular_column.dart` | هندسة القطاع | مساحة ومركز | **رياضيات** |

**القواعد**

| الملف | الرمز أو السطر | ما هو | الحكم |
| --- | --- | --- | --- |
| `footing_engine.dart` | س.86-87 | `dowelCompressionFactor=40` و`dowelTensionFactor=50` — بند ٤-٢-٥-١-ج | قاعدة كود |
| `footing_engine.dart` | س.88-90 | `slabK=0.6` و`muMinPlain=0.25` و`muMinDeformed=0.15` | قاعدة كود |
| `footing_engine.dart` | س.703 | `max(40φ, 300)` — جدول ٤-٧ ومعادلة ٤-٦٦ | قاعدة كود |
| `footing_engine.dart` | س.1121-1122 | عرض شريط التسليح — بند ٦-٧-٢-٢-٥ | قاعدة كود |
| `pile_cap_engine.dart` | س.197 | `max(400, min(cx,cy))` — بند ٦-٧-١ (٥) | قاعدة كود |
| `pile_cap_engine.dart` | س.393-397 | نسب الحد الأدنى 0.0015 إلى 0.0025 — بند ٦-٧-١ | قاعدة كود |
| `pile_cap_engine.dart` | س.484 | 0.0010 شبكة انكماش — بند ٦-٧-٢-٢-٦ | قاعدة كود |
| `bearing_engine.dart` | س.21 و25 و29 | 0.67 و2.0 و2.0 — ٤-٢-٤-١ | قاعدة كود |
| `combined_footing_rigidity.dart` | س.37 | `K_r ≥ 0.50` — ٦-٧-٣-٢-أ | قاعدة كود |
| `combined_footing_engine.dart` | س.369 | 0.0015 — بند ٦-٧-١ | قاعدة كود |
| `fence_pad_engine.dart` | `q = N/(BL) ± 6M/(BL²)` | ميكانيكا | **رياضيات** |
| `geotech_engine.dart` | س.651-658 | يصرّح بأن الكود ٢٠٣ لا بنود جيوتقنية، وأن التوصية أصل هندسي لا بند | لا كود |

**البلاطات**

| الملف | الرمز أو السطر | ما هو | الحكم |
| --- | --- | --- | --- |
| `slab_engine.dart` | `kOcPos` س.26، `kOcNeg` س.27، `kOcNe` س.28 | معاملات خلايا المصنف | **خلية مصنف** |
| `slab_engine.dart` | س.433 و437-438 | فترة حريق 2.0 ونوع بلاطة وركام افتراضيان | مدخل أو مكتب |
| `slab_engine.dart` | س.475-476 و499 و509 | جداول الحريق و0.0015 و0.6 | قاعدة كود |
| `slab_thickness_path.dart` | `kOneWaySpanDepthDivisor` س.178 | 30 و35 و40 — بند ٦-٢-١-٢-١ | قاعدة كود |
| `slab_thickness_path.dart` | س.182-183 | 80 و120 — البند نفسه، الفقرة ٣ | قاعدة كود |
| `slab_thickness_path.dart` | س.246 | 100 مم — الشرط الخامس لمعادلة ٤-٨٢ | قاعدة كود |
| `slab_two_way.dart` | `kSlabMaxSpacingMm` س.312 | 200 — بند ٦-٢-١-٢-٣ | قاعدة كود |
| `slab_two_way.dart` | س.590 | `ratio <= 2.0` — بند ٤-٣-١-٣ | قاعدة كود |
| `slab_top_mesh.dart` | `kSlabTopMeshFraction` س.25 | 0.20 — بند ٩ ص.٦-٧ | قاعدة كود |
| `slab_deflection.dart` | س.46 و51 و59 و67 و75 | 250 و450 و360 و480 و240 — معادلات ٤-٧٤ إلى ٤-٧٩ | قاعدة كود |
| `slab_deflection.dart` | س.134 | `ζ/(1+50μ′)` — معادلة ٤-٧٣ | قاعدة كود |
| `slab_load_distribution.dart` | الملف كله | تحويل حمل بلاطة إلى كمرة | **رياضيات** |
| `slab_panel_continuity.dart` | الملف كله | اشتراك الحواف | **رياضيات** |
| `ribbed_slab.dart` | س.217 و618 | 5.0 kN/m² و200 مم — ٦-٢-٢ وحدود الاستناد | قاعدة كود |
| `flat_slab.dart` | س.285 و294 و485-499 | جداول توزيع العزوم ونسب الحواف — بند ٦-٢-٥ | قاعدة كود |
| `layout_engine.dart` | س.60 و271 و280 و284 | 6.0 م و35/40/45 و80 مم و2.0 م — معادلة ٤-٨٢ وجداولها | قاعدة كود |
| `layout_engine.dart` | س.357 | `ratio/(0.40+f_y/700)` — معادلة ٤-٨١ | قاعدة كود |

**الالتواء والقص الثاقب والشدّادات**

| الملف | الرمز أو السطر | ما هو | الحكم |
| --- | --- | --- | --- |
| `torsion_engine.dart` | س.534 | `min(q_cu/2, 0.12√(fcu/γc))` | قاعدة كود |
| `torsion_engine.dart` | س.548-549 | نص الحدّين 0.16 و0.12 | قاعدة كود |
| `torsion_engine.dart` | س.592 | `0.06√(fcu/γc)` — حد التشقق | قاعدة كود |
| `punching_engine.dart` | س.184 | `0.316 λ (0.5+a/b) √(fcu/γc)` — معادلة ٤-٤٦ | قاعدة كود |
| `punching_engine.dart` | س.197-199 | `q = Qβ/(b0 d)` و`Q_max` — معادلة ٦-٢٥ | قاعدة كود |
| `strut_and_tie_engine.dart` | س.32 و35 و39 و47 و54 | 1.6 و1.15 و1.3 و420 و26° — ٦-١١ ومعادلات ٦-٧٠ إلى ٦-٧٤ | قاعدة كود |
| `strut_and_tie_engine.dart` | س.98-99 | `ccc=1.0` و`cct=0.8` — جدول معاملات العقد ص.٦-١١٠ | قاعدة كود |
| `strut_and_tie_engine.dart` | س.126 | `0.67 βs f_cu/γc` — معادلة ٦-٧١ | قاعدة كود |

**الحوائط**

| الملف | الرمز أو السطر | ما هو | الحكم |
| --- | --- | --- | --- |
| `walls_engine.dart` | س.814-817 | 0.25٪ رأسي وأفقي، و10 مم، و200 مم — ٦-٨-٣-٣ | قاعدة كود |
| `walls_engine.dart` | س.1383 | `N < 0.05 f_cu A_c` — ٦-٨-٣-٥ | قاعدة كود |
| `walls_engine.dart` | س.1406-1407 | `lowGrade` و`highGrade` — جدول ٤-١٣ ص.٤-٧٢ | قاعدة كود |
| `wall_engine.dart` | س.570 | `1−(kH/32t)²` — معادلة ٦-٥٦ | قاعدة كود |
| `wall_engine.dart` | س.496 | حد الحائط القصير 15 و10 | قاعدة كود |
| `wall_interaction.dart` | الملف كله | مخطط تفاعل على نموذج العمود | **رياضيات** |
| `wall_bars.dart` | الملف كله | مساحة إلى أسياخ | **رياضيات** |

**الأدوات المشتركة والمواد**

| الملف | الرمز أو السطر | ما هو | الحكم |
| --- | --- | --- | --- |
| `development_length.dart` | س.88 و97 و101 | 1.15 و1.50 و`0.30√(fcu/γc)` — معادلتا ٣-١٥-ب و٤-٦٧ | قاعدة كود |
| `development_length.dart` | س.416-432 | جدول ٤-٩ | قاعدة كود |
| `ld_code.dart` | س.60 و64-65 | `0.30√` وشرائح fcu | قاعدة كود |
| `ld_rule.dart` | الملف كله | `max(40d, 300, Kd)` من الشيت | **خلية مصنف** |
| `k_limits.dart` | `kTable41` س.36، `kTable42` س.48 | جدولا ٤-١ و٤-٢ | قاعدة كود |
| `clear_spacing.dart` و`spacing_requirement.dart` | الملفان | بند ٧-٣-٣-١ (ب) وشكل ٧-٢ | قاعدة كود |
| `flange_width.dart` | س.189-190 | `L/10` و`6t_s` مقابل `L/5` و`16t_s` — بند ٦-٣-١-٨ و٦-٣-١-٩ | قاعدة كود |
| `concrete_modulus.dart` س.32 و`ec_modulus.dart` س.25 | `4400√f_cu` | معادلة ٢-١، **مكرّرة في ملفين** | قاعدة كود، تُوحَّد |
| `concrete_strength.dart` | `0.6√f_cu` | معادلة ٤-٧١-ب | قاعدة كود |
| `cover_inputs.dart` | س.245 و345-406 | فترة حريق 2.0 وجداول ٢-١ إلى ٢-٣ | قاعدة كود |
| `crack_width.dart` | س.156 وما حولها | بند ٤-٣-٢ وجدولا ٤-١١ و٤-١٢ | قاعدة كود |
| `combination_engine.dart` | س.175-244 | المعادلات ٣-١ إلى ٣-١٤ — بند ٣-٢-١-١ | قاعدة كود |
| `aggregate_engine.dart` | س.547-548 و1067-1070 | جدولا ٢-٢٨ و٢-٢٩ | قاعدة كود |
| `water_section_engine.dart` | س.26 و30-33 و37-40 | n=10، 0.15/0.30، 200/600، جدول η — ٤-٣-٢-٧ وجدول ٤-١٦ | قاعدة كود |
| `seismic_engine.dart` | س.358 و368 و379-382 و571-573 | `kType1` و`kType2` ومعاملات رأسية وأهمية | **كود ٢٠١** |
| `wind_engine.dart` | س.30 و37 | 1.25 و`0.5e-3 ρ v² c_t c_s` | **كود ٢٠١** |
| `wind_tables.dart` | 1,287 سطرًا | جداول باب ٧ | **كود ٢٠١** |
| `seismic_zones.dart` | الملف كله | جدول ٨-٢ | **كود ٢٠١** |
| `bar_spacing.dart` و`number_input.dart` و`drawing_units.dart` و`outcome.dart` و`eq_node.dart` و`eval_value.dart` و`eval_graph.dart` و`column_sections.dart` و`column_reference.dart` و`aggregate_iso_geometry.dart` | الملفات | تقريب، إدخال، شكل جواب، قيمة مصنف، هندسة صورة | **رياضيات أو بنية** |

### ٦-٣. الأرقام المتنازعة اليوم، وهي أول ما يجب أن يستقر

| الموضوع | الوضع | الدليل |
| --- | --- | --- |
| معامل مرونة الخرسانة | معادلة ٢-١ مكرّرة في ملفين | `input/tools/concrete_modulus.dart:32` و`input/tools/ec_modulus.dart:25` |
| سقف القص `qUmax` | 4.4 مكتوبة صريحة داخل محرك الكمرة | `design/beam/beam_engine.dart:1104` |
| معامل ٠٫٦٧ للارتكاز | ثابت في محرك مستقل، ومكرّر حرفيًا في محرك الكمرة | `design/foundation/bearing_engine.dart:21` مقابل `design/beam/beam_engine.dart:127` |
| حد الالتواء | 0.16 و0.12 مكتوبان في محرك الالتواء ومصدرهما محرك الكمرة | `design/torsion/torsion_engine.dart:534` و`design/beam/beam_engine.dart:917` |
| مقاومة الشد للخرسانة | ملف مستقل 12 سطرًا، وتُعاد الحسبة في محركات | `input/tools/concrete_strength.dart:1-12` |

هذه الخمسة هي التي تُحرَّك أولًا: كل واحدة رقم كودي واحد في أكثر من مكان، وأي اختلاف بينها لاحقًا سيكون اختلافًا صامتًا.

---

## ٧. المخاطر: ما ينكسر، وبأي ترتيب يُعتمد

### ٧-١. الترتيب الآمن

1. **تعليم قبل نقل.** تمرير كل رقم كودي عبر `SourceRef` (43 استعمالًا اليوم ← كل رقم بند). لا سلوك يتغير، والاختبارات القائمة تبقى مرجعًا. بلا هذه الخطوة، الاستخراج نقلُ نصوص لا فصلُ مسؤوليات.
2. **اختبارات انحدار للمحركات التي لا اختبار لها.** قبل تحريك سطر في `wind_special` أو `wind_engine` أو `portal_frame_engine` أو `beam_solver` أو `column_reference`، يجب أن يوجد اختبار يمسك رقمًا. تحريك ملف بلا اختبار هو إعادة كتابة متخفية.
3. **`verification/` أولًا** (نقل `results/*`): لا يغيّر حسابًا، ويجعل شكل الحكم واحدًا قبل أن تتفرع المسارات.
4. **فك الدورات**: `building_model ↔ beam_loads`، ثم `seismic_engine ↔ seismic_detailing`، ثم `wall_engine ↔ wall_interaction`. كل فك دورة يسبق أي نقل بين المجلدات، لأن النقل فوق دورة ينقل الدورة معه.
5. **استخراج `codes/ecp203_2025/`** ملفًا ملفًا، كل ملف عبر واجهة واحدة، مع اختبار يقارن ناتج المحرك قبل الاستخراج وبعده على حالات مرجعية.
6. **نقل المجلدات** (`git mv` مع إعادة كتابة الاستيرادات): عمل ميكانيكي، لكنه آخر ما يُفعل لا أوله، لأنه يلوّث `git log` ويفقد `git blame` إن سبق الاستخراج.
7. **المجلدات الجديدة** (`fem`، `steel`، `section` الجديد، `drawing`، `visualization`): بعد أن تستقر القاعدة.

### ٧-٢. ما لا يجوز قبل ما

| لا تفعل | قبل | السبب |
| --- | --- | --- |
| استخراج ثوابت البند ٦ إلى `codes/` | أن يوجد اختبار رقمي للمحرك الذي يملكها | بلا اختبار لا سبيل لإثبات أن الرقم لم يتغير |
| نقل `lib/dxf/` إلى `engine/drawing/` | أن تبقى `test/dxf/slab_dxf_test.dart` (16 توقّعًا، 12 برقم) خضراء بعد النقل | الرسم مُختبَر، والنقل قد يكسر الاستيرادات ولا يُكتشف إلا بالتشغيل |
| وضع `visualization/` داخل `engine/` | حل معارضة `layer_guard_test.dart:55-65` | الرسّامون يستوردون Flutter، والحارس يفشل، فيسقط الاختبار كله |
| تقسيم `stair_detailing.dart` (3,101 سطرًا) | تثبيت توقّعاته الـ41 على حالات مرجعية | أكبر ملف وأكثرها اختبارًا، وتقسيمه بلا تثبيت يضيّع أثر الأخطاء |
| نقل `input/tools/wind_tables.dart` إلى `codes/ecp203_2025/` | لا شيء: المسار محسوم إلى `codes/ecp201_2012/wind/` | جداول باب ٧ من ECP 201 لا 203، والخلط يخالف قاعدته الأولى |
| تغيير أي نص فحص | إعادة توليد `results/pending_clauses.dart` | الملف مولَّد من `tool/citations.txt` وCI يفشل عند اختلافه (`results/pending_clauses.dart:1-3`) |

### ٧-٣. أخطر ثلاث حركات

1. **استخراج ثوابت التصميم من `beam_engine.dart` و`column_engine.dart` و`footing_engine.dart`.** هذه الثلاثة تحمل أكثر أرقام التصميم، وكل رقم فيها يظهر مرتين: في الحساب، وفي النص المطبوع بجانبه (`beam_engine.dart:373` يطبع «area factor … from A2/A1»، و`:385` يطبع `f_cu/gamma_c`). أي استخراج يغيّر النص أيضًا، واختباراتها العائلية (27 و25 و19 توقّعًا برقم) لا تُثبت أن النص لم يتغير.
2. **فك دورة `building_model ↔ beam_loads`.** `building_model.dart` يستورده 15 ملفًا، فأي تغيير في واجهته ينتشر في الشجرة كلها، وهو نفسه يستورد خمسة محركات. الخطأ هنا لا يظهر في اختبار واحد بل في عشرة.
3. **اعتماد شجرة تضم `visualization/` و`drawing/` تحت `engine/` كما هي في البرومت.** `lib/painters/` (2,157 سطرًا) فيها Flutter، و`lib/dxf/` بلا Flutter. الخلط بينهما في مجلد واحد يعني إما كسر الحارس أو ترك الرسم خارج المحرك إلى الأبد. القرار الصحيح: `engine/drawing/` بيانات وهندسة بـDart خالص، و`lib/painters/` عرض.

---

## الملحق أ — الملفات التي لا يصل إليها أي اختبار فيه رقم (42)

```
lib/engine/design/analysis/closed_form.dart
lib/engine/design/analysis/free_shape.dart
lib/engine/design/analysis/line_envelope.dart
lib/engine/design/analysis/line_shapes.dart
lib/engine/design/beam/beam_interaction.dart
lib/engine/design/column/column_seismic_detail.dart
lib/engine/design/frame/beam_model.dart
lib/engine/design/frame/beam_solver.dart
lib/engine/design/frame/frame_joint_checks.dart
lib/engine/design/frame/influence_line.dart
lib/engine/design/frame/load_cases.dart
lib/engine/design/frame/load_path.dart
lib/engine/design/frame/load_train.dart
lib/engine/design/frame/member_graph.dart
lib/engine/design/frame/portal_frame_engine.dart
lib/engine/design/frame/seismic_frame_geometry.dart
lib/engine/design/frame/truss_model.dart
lib/engine/design/frame/truss_solver.dart
lib/engine/design/loads/loads_engine.dart
lib/engine/design/model/model_walls.dart
lib/engine/design/slab/slab_panel_continuity.dart
lib/engine/design/stair/stair_bars.dart
lib/engine/design/torsion/torsion_input.dart
lib/engine/design/wind/wind_engine.dart
lib/engine/design/wind/wind_gates.dart
lib/engine/design/wind/wind_special.dart
lib/engine/input/covers/stair_cover.dart
lib/engine/input/project/climate_project.dart
lib/engine/input/project/plan_topology.dart
lib/engine/input/project/seismic_project.dart
lib/engine/input/project/storage/project_files_web.dart
lib/engine/input/project/wind_inputs.dart
lib/engine/input/project/wind_project.dart
lib/engine/input/tools/aggregate_iso_geometry.dart
lib/engine/input/tools/clear_spacing.dart
lib/engine/input/tools/column_reference.dart
lib/engine/input/tools/drawing_units.dart
lib/engine/input/tools/eq_node.dart
lib/engine/input/tools/eval_graph.dart
lib/engine/input/tools/eval_value.dart
lib/engine/input/tools/wind_tables.dart
lib/engine/results/pending_clauses_mark.dart
```

---

## الملحق ب — طريقة القياس

- أسطر الملفات: `wc -l` على 160 ملفًا.
- الاستيرادات: استخراج `^import '...'` من كل ملف، وحل المسارات النسبية إلى مسار داخل `lib/`، ثم بناء الرسم واستخراج المكوّنات المتصلة القوية.
- الاختبارات: لكل ملف تحت `test/engine`، عدد `expect(` وعدد التوقّعات التي تحوي رقمًا أو `closeTo` أو `moreOrLessEquals`. التصنيف آلي على النص، فمن الممكن أن يكون اختبار مصنَّفًا «برقم» لأنه يذكر رقمًا في رسالة الخطأ لا في المقارنة. الاتجاه العام لا يتغير بهذا، والحدّ الدقيق يتحرك بعدد قليل.
- «لا يصل إليه اختبار» = لا استيراد مباشر، ولا مسار استيراد من أي ملف اختبار فيه رقم.
- كل الأرقام على الالتزام `d743da0`.
