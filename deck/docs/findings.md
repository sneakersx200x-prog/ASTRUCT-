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

## Clause promises: the debt number

الدين الحالي: **320** — المصدر `deck/test/engine/clause_promises_test.dart:62`.
الرقم ده مقتبس من التست مش محسوب هنا: 332 وعد مسجّل − 12 موعود باختبار = 320 مفتوح.
آخر تغيير: 2026-12-28، أضيف 21 وعد من شغل الحوائط وشيل مفتاح ميت واحد (300 ← 320).

### Clause numbers still pending a page read

العدد الحالي: **47** — المصدر `deck/lib/engine/results/pending_clauses.dart`
(`kPendingClauses`)، واللي بيتحقق منه `deck/test/engine/clause_register_guard_test.dart`.
كان 31 قبل 2026-12-28، واتضاف 16 بند كانوا في الملف ومش في `tool/citations.txt`
فالمولّد كان بيشيلهم. العدد ده **مش** عدّاد الدين فوق: الدين بيعدّ الملاحظات اللي
بتستشهد ببند (332−12=320)، وده بيعدّ أرقام بنود محدش قراها على الصفحة.
رقمين، كل واحد ليه مصدره، ومحدش بيقتبس التاني.
