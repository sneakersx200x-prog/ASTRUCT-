# ملاحظات مفتوحة — مكتوبة عشان تتعرف، مش عشان تتصلح دلوقتي

## ١) التطبيق لسه بيطبع أرقام محدش دخلها — وده مش عيب شاشة واحدة

**الملاحظة:** فيه قيم افتراضية بتتحط بدل قيمة مش مدخلة، والقيمة دي بتوصل ورق التنفيذ. المستخدم بيفتح مشروع جديد، بيدخل حاجة واحدة، والتطبيق بيطبع ورقة مليانة أرقام — مش أرقامه.

**اللي اتصلح:**
- `lib/engine/input/project/project.dart` — الـmigration كانت بتكتب `floors ?? 5` و`storeyHeightM ?? 3.1`. اتشالت (`839f992`).
- `lib/state/app_state.dart` — `model` كان بياخد `floors ?? 1` · `storeyHeightM ?? 3.1` · `columnSideM ?? 0.50` · `beamWidthM ?? 0.25` · `slabThicknessM ?? 0.14`. الستة اتشالوا، و`model` بقى `null`، و`modelGaps` بيسمّي كل ناقص (`b0bc57c`).

**اللي لسه:**
- `lib/engine/input/project/project_inputs.dart`: `slabPlasterMm` · `beamPlasterMm` · `columnPlasterMm` · `footingPlasterMm` · `durabilityCoverMm` — كلهم `a.number('cover', ..., 0)`، و`aggregateSizeMm` = `a.number('cover', 'aggregateSize', 20)`.
- **والرقم الكامل مش معروف.** فيه موديولات تانية (الأحمال، الزلازل، الكمرات، القواعد) غالبًا فيها نفس النوع. **اللي محتاج يتعرف: كام قيمة افتراضية بتوصل مخرَج، وفي أي موديول.**

**الإصلاح المطلوب:** الحقل يبقى `double?`، والقيمة الناقصة تروح `Check` بحالة `notComputed` مع اسم الناقص — مش صفر ومش رقم بديل. و`Project.has(module, key)` هو اللي يقرر، مش `??`.

**والتست المطلوب:** مشروع جديد بلا أي إدخال → الورقة تطلع فاضية **بسبب مكتوب**، مش مليانة أرقام.

## ٢) `not computed` مقابل `FAIL`
شاشات لسه بتعرض `FAIL` على حقل مش مدخل. الحقل الناقص مش فشل: هو «مش محسوب». يتصلح في كل شاشة، مش في البلاطة بس.

## ٣) `beams` لسه مش منقولة
القالب (`lib/widgets/design_screen.dart`) والرسمة (`beam_section_drawing.dart`) جاهزين. الشاشة نفسها لسه.

## ٤) `98deb384` مش في الريبو
مذكور في نقاش، ومش موجود كـobject. ماتدفعش.

## ٥) `PlanPainter` مكتوب ومحدش وصّله

**الملاحظة:** `lib/painters/plan_painter.dart` (٢٠٣ سطر) بيرسم مسقط إنشائي كامل — شبكة بمحاور وفقاعات، بلاطات، كمرات على كل خط، أعمدة على كل تقاطع، وأبعاد. و**مفيش ولا موضع في `lib` بينشئ `PlanPainter(`**. الرسّام موجود ومحدش بيستخدمه، زي شاشة موجودة ومش في القائمة.

**المدخل:** `PlanPainter({required AppTokens t, required Set<PlanLayer> layers, required TextStyle label, required List<double> xs, required List<double> ys})` — محاور الشبكة بالمتر ومفاتيح الطبقات، ومفيش موديل مستند وراه. `PlanLayer` في `lib/data/models.dart`: `grid, slabs, beams, columns, dims`.

**واللي مش في المدخل:** حيط بسمكه، ولا فتحة، ولا مقاس عمود لكل عمود (المربع بيتولد على كل تقاطع بمقاس واحد `cs`)، ولا عرض/عمق كمرة لكل خط.

**الإصلاح المطلوب:** إما الشاشة توصّله، وإما يتشال. رسّام بيتكتب ومحدش بيوصّله بيدّي إحساس إن المسقط موجود وهو مش موجود.

## ٦) كثافة الطوب الطيني أعلى من مدى الكود
`lib/engine/input/materials/material_tables.dart:88-95` — `red25x12x6` (الطوب الطيني ٢٥×١٢×٦، صف ١٤٦ في شيت المواد) كثافته **18 kN/m³**.
مدى ECP 201 للطوب الطيني الفخاري **١٢–١٥ kN/m³**. فالوزن المحسوب للحوائط أعلى من الكود، والحمل بيتبع الكثافة.
**لما توصل للحوائط:** الرقم يتقرر من الكود (والصف في الشيت بيتسجل كملاحظة)، مش يتوارث من ملف الإكسل.

## Clause promises: the debt number

الدين الحالي: **320** — المصدر `deck/test/engine/clause_promises_test.dart:62`.
الرقم ده مقتبس من التست مش محسوب هنا: 332 وعد مسجّل − 12 موعود باختبار = 320 مفتوح.
آخر تغيير: 2026-12-28، أضيف 21 وعد من شغل الحوائط وشيل مفتاح ميت واحد (300 ← 320).

### Clause numbers still pending a page read

العدد الحالي: **42** — المصدر `deck/lib/engine/results/pending_clauses.dart`
(`kPendingClauses`)، واللي بيتحقق منه `deck/test/engine/clause_register_guard_test.dart`.
كان 31 قبل 2026-12-28، واتضاف 16 بند كانوا في الملف ومش في `tool/citations.txt`
فالمولّد كان بيشيلهم. العدد ده **مش** عدّاد الدين فوق: الدين بيعدّ الملاحظات اللي
بتستشهد ببند (332−12=320)، وده بيعدّ أرقام بنود محدش قراها على الصفحة.
رقمين، كل واحد ليه مصدره، ومحدش بيقتبس التاني.
العدد نزل ٤٥←٤٢ في 2026-12-28: `2-4-4-3-2-3` و`3-2-1-1-3` بقوا `not-printed`
بالصفحات اللي اتقرأت، و`3-2-2-6` بقى `printed-other` (رقمه المطبوع 3-2-2-6 وأصله
6-2-2-3). الحالة الواحدة لكل عنوان بقت في `docs/references/clause-state.tsv`،
والقوايم في Dart بقت إسقاط ليها: `kPendingClauses` = unread، `kCitedNotPrinted` =
not-printed، `kPrintedOther` = printed-other، والاختبار بيقارنهم بالملف.

### Clause addresses whose page nobody read

`page unread`: **1** — المصدر `deck/test/engine/clause_register_guard_test.dart`
(`unreadPages()`)، بيعدّ الصفوف اللي عمود صفحتها `؟`. البند الوحيد `6-6-3`.
العدّاد بيطبع في كل تشغيل مع باقي عدّادات الحارس، عشان العنوان اللي محدش قرا
صفحته يفضل ظاهر بدل ما يبقى حالة عادية.

**مفتوح (التالي بعد الدفعة):** العدّاد بيفرّق بين `؟` ورقم صفحة، والاتنين مش مقروءين:
`؟` = مفيش صفحة خالص، ورقم زي `6-78` جاي **من قائمة المحتويات** = عنوان لصفحة
محدش فتحها. المطلوب عدّادين: `page unread` و`page from index`. التاني هيطلع فيه
`6-8-1` وكل الصفوف المولّدة من الـtsv بحالة «من قائمة المحتويات».

### Rows written by hand in the register

الصفوف المكتوبة بإيد في `docs/clause-readings.md` (تحت `<!-- hand-written -->`)
**محمية من المسح** — المولّد بيقراها من الملف ويعيد كتابتها زي ما هي، فالتوليد مش
بيمسحها. وهي **مش محمية من الغلط**: مفيش حاجة بتقيسها على الورق، وحارس التوليد
بيقارنها بنفسها فمش بيشوف تعديلها (التعديل بيعدّي أخضر).
يعني الحارس بيغطي الصفوف المولّدة، ومش بيغطي المكتوبة بإيد. الفرق ده مكتوب هنا
عشان محدش يفتكر إن الحارس بيغطيهم.

### What a number is, is read, not counted

`kind` في `docs/references/contents-ch6.tsv`: `clause` · `table` · `figure` · `equation`،
ويتكتب **وقت القراءة بس**. الصف اللي محدش قراه `kind=؟` (٢٠٢ صف دلوقتي).
ممنوع يتخمّن من عدد المجموعات: عدد المجموعات بيقول شكل الرقم مش نوعه، و`6-6-3`
مثال — رقم بمجموعات قليلة لكنه مش بند.

## ٣) البلاطة مش بتحسب عرض الشرخ — نقص، مش اختيار

**الملاحظة:** عرض الشرخ محسوب في التطبيق، لكن مش لكل عنصر. الأداة واحدة:
`lib/engine/input/tools/crack_width.dart` — `crackWidth(CrackWidthInput)` (سطر ١٥٤)
بيرجّع `CrackWidthResult`، و`crackLine(r)` (سطر ٢٢٦) بيطلّع سطر العرض، والحد من
`ExposureSection(number, wMaxMm)`.

**مين بينتجه:** `beam/beam_crack.dart` · `beam/beam_design.dart` ·
`stair/stair_detailing.dart` · `stair/stair_engine.dart` · و`pile_cap_engine.dart`
عنده `wMax` بتاعه.

**ومين مش بينتجه:** `lib/engine/design/slab/` — مفيش `crack_width` فيه خالص.
`slab_deflection.dart` بيحسب **عزم التشقق** (4-71-أ) للترخيم، وده مش عرض شرخ.

**ليه ده فجوة مش قرار:** الكود بيطلب فحص عرض الشرخ للبلاطة زي الكمرة. فغيابه
**نقص في التطبيق**، واللي بيتعرض على شاشة البلاطة لازم يقول «البلاطة مش بتحسب عرض
الشرخ» بالنص — **مش «مش متاح» ولا شرطة**، ومش رقم محسوب بتقدير.

**المطلوب:** توصيل `crackWidth` لمسار البلاطة (نفس مدخلات الكمرة: `b`, `h`,
الغطا، القطر، العدد، عزم الخدمة، `I_g`, `y_t`)، وبعده صف في كارت الشروخ زي باقي
العناصر.

## ٧) أربع تستات شاشات حمرا على `tie/axial-from-reactions` — مش من شغل التوصيل

مسجّلة بالاسم عشان تتقفل في الجرد. كلها في شاشة الأعمدة، وحمرا قبل شغل
التركيبة الحاكمة وبعده، واتأكد إنها موجودة قبل الشغل بـ`git stash`:

1. `test/screens/columns_screen_test.dart` — «the section the engine designs is the section on the page»
2. `test/screens/columns_screen_test.dart` — «a stated factor under the table is designed on and marked»
3. `test/screens/columns_screen_shot_test.dart` — «a 300 square the engineer drew fails, on the page»
4. `test/screens/columns_screen_shot_test.dart` — «the design passes every row, and the rows say the order they are printed in»

`test/screens` كله (٣٥ ملف) بيكسر `flutter_tools` لو اتشغّل مرة واحدة، فلازم
يتشغّل دُفعات.

## ٨) `StairMemo` مكتوب ومحدش بيطبعه — زي `PlanPainter` في ٥

`lib/report/stair_memo.dart` فيه `StairMemo` كامل (جدول الحساب بالسطور
والمصادر)، ومالوش ولا نداء واحد في `lib/` ولا في `test/`:

```
grep -rn "StairMemo" lib/ test/ | grep -v lib/report/stair_memo.dart   → فاضي
```

اللي بيطبع السلم فعلًا هو `lib/dxf/stair_dxf.dart`. يعني أي سطر يتعدّل في المذكرة
مش بيوصل لحد. لو المذكرة هي الورقة المطلوبة، تتوصّل بـ`ReportSet` زي باقي
الأوراق؛ ولو مش مطلوبة، تتشال.

اتسجّل هنا وقت شغل التركيبة الحاكمة (٢٩/١٢): كنت هحط سطر «3-2 · 1.50(D+L)» في
المذكرة، ولقيته مش موصول، فحطيته في الـDXF.
