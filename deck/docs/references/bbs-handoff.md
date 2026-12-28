# BBS — تسليم الوكيل · ٢٨ ديسمبر ٢٠٢٦

**الفرع:** `bbs/cut-plan` في worktree `/tmp/dm` (الأساس `d7ed3c00`، الرأس `8bdb868d`).
**الدلتا:** `bbs-delta.patch` = `git diff d7ed3c00..HEAD -- deck/lib/plate_kernel/src/bbs deck/test/plate_kernel deck/docs/references/ecp203-readings.md deck/docs/references/bbs-handoff.md`.
**التحقق:** `git apply --check` نضيف على `backup/deck-main-d76b9186d` وعلى `origin/deck-main` (`7d6d37b23`)، و٧٣ تست أخضر على الاتنين.
**Flutter:** 3.50.3 (`/tmp/flutter`). أي رقم في الملف ده مقيس على النسخة دي.

## اللي خلص

| الملف | إيه فيه |
|---|---|
| `lib/plate_kernel/src/bbs/cut_plan.dart` | خطة قص first-fit-decreasing على **٦٠٠٠ و١٢٠٠٠**؛ **بيجرّب الاتنين لكل قطر ويعلّم المختار** (`StockOption.chosen`)، الحسم بأقل هدر ثم أقل أسياخ. القطعة الأطول من أطول مخزون بتتسمّى في `unusable` — الخطة مش بتخترع وصلة. |
| `lib/plate_kernel/src/bbs/bbs_csv.dart` | CSV UTF-8، **سطر لكل علامة** بأعمدتها: `MARK,DIAMETER_MM,ROLE,SHAPE,CUT_MM,COUNT,STOCK_MM,BARS,WASTE_MM,WASTE_PCT`. سطر `TOTAL` **مجموع السطور اللي فوقه** (التست بيتأكد، مش بيحسب تاني). علامة مش داخلة مخزون = أعمدة فاضية مش أصفار. `role` مجهولة = **«غير مذكور»** مش خلية فاضية. |
| `lib/plate_kernel/src/bbs/shape_sketch.dart` | **الشكل بالرسمة مش برقم.** الهندسة من محرك التفريد: الأرجل من `lengthBreakdown` (`k x v` = بدل انحناء، مش رجل)، والزاوية من `angleDeg`. كرنك = `+θ` عند الكسرة الأولى و`−θ` عند التانية. **مقياس واحد للمحورين — الزاوية ما تتغيّرش عشان تدخل.** بيانات ناقصة → السبب بنصه «the detailing data does not carry this bar's legs and turns»، **مش `no code reference`**. |
| `lib/plate_kernel/src/bbs/sketch_entities.dart` | الرسمة → **`Poly` واحدة** على layer `rebar` في إحداثيات صندوق الخلية (٠..العرض، ٠..الارتفاع). مش أربع `Seg`. |
| `lib/plate_kernel/src/bbs/bbs_from_kernel.dart` | `bbsRowsFromKernel` / `cutPlanFromKernel` / `bbsCsvFromKernel` — بيقروا `BarRow`، **مش بيرقّموا ومش بيكتبوا راجع**؛ العلامة هي `BarRow.mark`. وفيه `sketchPrimsForRow(row, index, ...)` = اللي `drawingOf:` بيرجّعه. |
| `lib/plate_kernel/src/bbs/bbs_shape_index.dart` | `BarShapeIndex` من بيانات التفريد (mark · shape · breakdown) ← `BarShape`، و`sketchPrimsFor` بيرجّع prims في صندوق الخلية. العلامة اللي البيانات مش مغطياها: `problemFor` بيقول السبب. |
| `test/plate_kernel/{cut_plan,bbs_csv,shape_sketch,sketch_entities,bbs_from_kernel}_test.dart` | ٢٤ تست، كلها بتطبع أرقامها. |

**أرقام مقيسة:** 16 مم × ٩٥٠٠ × ٨ = ٨ أسياخ ١٢٠٠٠، هدر ٢٠٠٠٠ مم (٢٠٫٨٪) · 8 مم × ١٨٤٨ × ٦٤ = ١١ سيخ، هدر ١٣٧٢٨ مم (١٠٫٤٪) · إجمالي ٣٣٧٢٨ مم (١٤٫٨٪) · 10 مم × ٢٩٠٠ × ١٢: ٦ م = ٦ أسياخ بهدر ١٢٠٠، ١٢ م = ٣ أسياخ بنفس الهدر ← المختار ١٢ م (أقل أسياخ) · كرنك 639/2722/639 عند ٣٠° → `(0.00,0.25) (2.11,0.25) (9.89,4.75) (12.00,4.75)` في ١٢×٥ مم، مقياس ٠٫٠٠٣٣.

## الواقف — الاتنين نزلوا عند صاحب الكيرنل، **بس مش موجودين في الـremote اللي بوصله** (٢٨ ديسمبر ٣:١٧ م)

`origin/deck-main` = `08263aa46`: مفيش `role` في `BarRow`، ومفيش `BarScheduleTable`، ومفيش `drawingColumnMm`/`drawingOf`. و`git log --all -S 'BarScheduleTable'` و`-S 'this.role'` على `deck/lib/plate_kernel` **مبيرجّعوش ولا كوميت**. فالـAPI اللي في الرسالة مش موجود في الشجرة اللي عندي — محتاج اسم الفرع أو الـremote.

**اللي جاهز ومستني الـAPI:** `sketchPrimsForRow(row, index, widthMm: 24, heightMm: 8)` بيرجّع `List<Ent>` في صندوق الخلية، ومقيس: كرنك 639/2722/639 عند ٣٠° → `(1.32,0.00) (5.07,0.00) (18.93,8.00) (22.68,8.00)` في ٢٤×٨.

### نص الـAPI المطلوب (زي ما جاله)

1. **`BarRow.role` من نوع `String?`** — `null` لما محدش يعرفها. أول ما تنزل: سطر واحد في `bbsRowsFromKernel` (`role: r.role`) وخلاص.
2. **خلية جدول عامة بتحمل prims** (مش خلية «شكل سيخ»): الجدول يعرف خلية بتحمل prims ومش يعرف حاجة عن الحديد، **والخلية تتحرك مع الصف لما الجدول يتقسم على ورقتين**. أنا هبعت `List<Ent>` في إحداثيات نسبية لصندوق الخلية.

**على الهيد الحالي (`7d6d37b23`): مفيش `role`، والخلايا لسه `String Function(BarRow)`.** عمود الشكل بيطبع `_clean(row.shape)` نص — الرسمة تروح في خلية جانب العمود، ومحدش بيلمس عمود حد.

## اللي لسه في النطاق بعد الحاجتين

- توصيل `role` في `bbsRowsFromKernel`، و`sketch_entities` بخلية الـprims.
- **`shapeFromDetailing` بيغطي `crank` و`straight` بس.** أسماء تانية في بيانات التصميم (`two cranks`, `nosing`, `hanger`, `distribution`) **مش أشكال** — دول أدوار مختلطة مع الشكل في حقل واحد في محركات التصميم. **الفصل هناك شغل صاحب المحرك، مش شغل الكيرنل** — ودي ملاحظة مفتوحة، مش قرار.
- **معامل α مش هنا ومش لازم يكون هنا:** مكانه `lib/engine/input/tools/development_length.dart` (`BarEnd`، `alphaFor`). الـBBS مش محتاجه أصلاً.

## محرّمات باقية

مفيش rebase · مفيش تغيير في محركات التصميم أو أقطار/أعداد/أطوال تسليح · مفيش ترقيم موازي للوحات · مفيش حديد أو تفاصيل مش في بيانات التصميم · مفيش كود شكل من الدماغ · متصغّرش الرسم عشان يدخل · وكل تست على **3.50.3** والنسخة تتقال مع كل رقم.
